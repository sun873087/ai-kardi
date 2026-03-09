import Foundation

struct ClaudeService: LLMServiceProtocol, Sendable {

    let providerType: LLMProviderType = .claude

    private let apiKey: String
    private let baseURL: String
    private let anthropicVersion: String
    private let session: URLSession

    init(
        apiKey: String,
        baseURL: String = "https://api.anthropic.com/v1",
        anthropicVersion: String = "2023-06-01",
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.anthropicVersion = anthropicVersion
        self.session = session
    }

    // MARK: - LLMServiceProtocol

    func sendRequest(_ request: LLMRequest) async throws -> LLMResponse {
        try await performRequest(request)
    }

    func sendVisionRequest(_ request: LLMRequest) async throws -> LLMResponse {
        try await performRequest(request)
    }

    // MARK: - List Models

    func listModels() async throws -> [String] {
        let url = URL(string: "\(baseURL)/models")!

        var urlRequest = URLRequest(url: url, timeoutInterval: LLMTimeoutSetting.interval)
        urlRequest.httpMethod = "GET"
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(anthropicVersion, forHTTPHeaderField: "anthropic-version")

        let (data, response) = try await executeRequest(urlRequest)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse("非 HTTP 回應。")
        }
        try mapHTTPError(statusCode: httpResponse.statusCode, data: data)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = json["data"] as? [[String: Any]]
        else {
            throw LLMError.invalidResponse("無法解析模型列表。")
        }

        return models
            .compactMap { $0["id"] as? String }
            .sorted()
    }

    // MARK: - Private

    private func performRequest(_ request: LLMRequest) async throws -> LLMResponse {
        let model = request.model ?? providerType.defaultModel
        let url = URL(string: "\(baseURL)/messages")!

        var urlRequest = URLRequest(url: url, timeoutInterval: LLMTimeoutSetting.interval)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlRequest.setValue(anthropicVersion, forHTTPHeaderField: "anthropic-version")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = buildRequestBody(request, model: model)
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await executeRequest(urlRequest)
        return try parseResponse(data, response: response)
    }

    private func buildRequestBody(_ request: LLMRequest, model: String) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "temperature": request.temperature,
        ]

        body["max_tokens"] = request.maxTokens ?? 4096

        // Extract system message — Claude uses a top-level "system" parameter
        let systemMessages = request.messages.filter { $0.role == .system }
        let nonSystemMessages = request.messages.filter { $0.role != .system }

        if !systemMessages.isEmpty {
            let systemText = systemMessages
                .flatMap { $0.content.compactMap { $0.textValue } }
                .joined(separator: "\n")
            body["system"] = systemText
        }

        body["messages"] = nonSystemMessages.map { message -> [String: Any] in
            let role = message.role == .assistant ? "assistant" : "user"
            var msg: [String: Any] = ["role": role]

            let hasImage = message.content.contains { content in
                if case .imageData = content { return true }
                return false
            }

            if hasImage {
                msg["content"] = message.content.map { content -> [String: Any] in
                    switch content {
                    case .text(let text):
                        return ["type": "text", "text": text]
                    case .imageData(let data, let mimeType):
                        return [
                            "type": "image",
                            "source": [
                                "type": "base64",
                                "media_type": mimeType,
                                "data": data.base64EncodedString(),
                            ],
                        ]
                    }
                }
            } else {
                let textParts = message.content.compactMap { $0.textValue }
                msg["content"] = textParts.joined(separator: "\n")
            }

            return msg
        }

        return body
    }

    private func executeRequest(_ urlRequest: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: urlRequest)
        } catch {
            throw LLMError.networkError(error)
        }
    }

    private func parseResponse(_ data: Data, response: URLResponse) throws -> LLMResponse {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse("非 HTTP 回應。")
        }

        try mapHTTPError(statusCode: httpResponse.statusCode, data: data)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LLMError.invalidResponse("無法解析 JSON 回應。")
        }

        guard let contentArray = json["content"] as? [[String: Any]] else {
            throw LLMError.invalidResponse("回應缺少 content 欄位。")
        }

        let textContent = contentArray
            .filter { ($0["type"] as? String) == "text" }
            .compactMap { $0["text"] as? String }
            .joined()

        guard !textContent.isEmpty else {
            throw LLMError.invalidResponse("回應中無文字內容。")
        }

        let model = json["model"] as? String ?? ""

        var usage: LLMUsage?
        if let usageDict = json["usage"] as? [String: Any],
           let inputTokens = usageDict["input_tokens"] as? Int,
           let outputTokens = usageDict["output_tokens"] as? Int
        {
            usage = LLMUsage(promptTokens: inputTokens, completionTokens: outputTokens)
        }

        return LLMResponse(content: textContent, model: model, usage: usage)
    }

    private func mapHTTPError(statusCode: Int, data: Data) throws {
        switch statusCode {
        case 200...299:
            return
        case 401:
            throw LLMError.invalidAPIKey
        case 429:
            var retryAfter: Int?
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let error = json["error"] as? [String: Any],
               let message = error["message"] as? String
            {
                let numbers = message.components(separatedBy: .decimalDigits.inverted)
                    .compactMap { Int($0) }
                retryAfter = numbers.first
            }
            throw LLMError.rateLimited(retryAfter: retryAfter)
        case 404:
            let message = extractErrorMessage(from: data) ?? "unknown"
            throw LLMError.modelNotAvailable(message)
        default:
            let message = extractErrorMessage(from: data) ?? "HTTP \(statusCode)"
            throw LLMError.unknown(message)
        }
    }

    private func extractErrorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = json["error"] as? [String: Any],
              let message = error["message"] as? String
        else { return nil }
        return message
    }
}
