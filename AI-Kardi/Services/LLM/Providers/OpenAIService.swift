import Foundation

struct OpenAIService: LLMServiceProtocol, Sendable {

    let providerType: LLMProviderType = .openAI

    private let apiKey: String
    private let baseURL: String
    private let session: URLSession

    init(
        apiKey: String,
        baseURL: String = "https://api.openai.com/v1",
        session: URLSession = .shared
    ) {
        self.apiKey = apiKey
        self.baseURL = baseURL
        self.session = session
    }

    // MARK: - LLMServiceProtocol

    func sendRequest(_ request: LLMRequest) async throws -> LLMResponse {
        try await performRequest(request)
    }

    func sendVisionRequest(_ request: LLMRequest) async throws -> LLMResponse {
        try await performRequest(request)
    }

    // MARK: - Internal (for subclass-like reuse)

    func performRequest(_ request: LLMRequest) async throws -> LLMResponse {
        let model = request.model ?? resolvedDefaultModel()
        let url = URL(string: "\(baseURL)/chat/completions")!

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = LLMTimeoutSetting.interval
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = buildRequestBody(request, model: model)
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await executeRequest(urlRequest)
        return try parseResponse(data, response: response)
    }

    func resolvedDefaultModel() -> String {
        providerType.defaultModel
    }

    // MARK: - List Models

    func listModels() async throws -> [String] {
        let url = URL(string: "\(baseURL)/models")!

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "GET"
        urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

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

    // MARK: - Request Building

    private func buildRequestBody(_ request: LLMRequest, model: String) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "temperature": request.temperature,
        ]

        if let maxTokens = request.maxTokens {
            body["max_tokens"] = maxTokens
        }

        if request.responseFormat == .json {
            body["response_format"] = ["type": "json_object"]
        }

        body["messages"] = request.messages.map { message -> [String: Any] in
            var msg: [String: Any] = ["role": message.role.rawValue]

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
                        let base64 = data.base64EncodedString()
                        return [
                            "type": "image_url",
                            "image_url": [
                                "url": "data:\(mimeType);base64,\(base64)"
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

    // MARK: - Network & Parsing

    func executeRequest(_ urlRequest: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: urlRequest)
        } catch {
            throw LLMError.networkError(error)
        }
    }

    func parseResponse(_ data: Data, response: URLResponse) throws -> LLMResponse {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse("非 HTTP 回應。")
        }

        try mapHTTPError(statusCode: httpResponse.statusCode, data: data)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LLMError.invalidResponse("無法解析 JSON 回應。")
        }

        guard let choices = json["choices"] as? [[String: Any]],
              let firstChoice = choices.first,
              let message = firstChoice["message"] as? [String: Any],
              let content = message["content"] as? String
        else {
            throw LLMError.invalidResponse("回應格式不正確。")
        }

        let model = json["model"] as? String ?? ""

        var usage: LLMUsage?
        if let usageDict = json["usage"] as? [String: Any],
           let promptTokens = usageDict["prompt_tokens"] as? Int,
           let completionTokens = usageDict["completion_tokens"] as? Int
        {
            usage = LLMUsage(promptTokens: promptTokens, completionTokens: completionTokens)
        }

        return LLMResponse(content: content, model: model, usage: usage)
    }

    func mapHTTPError(statusCode: Int, data: Data) throws {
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
                // Try to extract retry-after from error message
                let numbers = message.components(separatedBy: .decimalDigits.inverted)
                    .compactMap { Int($0) }
                retryAfter = numbers.first
            }
            throw LLMError.rateLimited(retryAfter: retryAfter)
        case 404:
            let model = extractErrorMessage(from: data) ?? "unknown"
            throw LLMError.modelNotAvailable(model)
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
