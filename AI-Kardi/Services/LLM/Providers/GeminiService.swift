import Foundation

struct GeminiService: LLMServiceProtocol, Sendable {

    let providerType: LLMProviderType = .gemini

    private let apiKey: String
    private let baseURL: String
    private let session: URLSession

    init(
        apiKey: String,
        baseURL: String = "https://generativelanguage.googleapis.com/v1beta",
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

    // MARK: - List Models

    func listModels() async throws -> [String] {
        let url = URL(string: "\(baseURL)/models?key=\(apiKey)")!

        var urlRequest = URLRequest(url: url, timeoutInterval: LLMTimeoutSetting.interval)
        urlRequest.httpMethod = "GET"

        let (data, response) = try await executeRequest(urlRequest)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse("非 HTTP 回應。")
        }
        try mapHTTPError(statusCode: httpResponse.statusCode, data: data)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let models = json["models"] as? [[String: Any]]
        else {
            throw LLMError.invalidResponse("無法解析模型列表。")
        }

        return models
            .compactMap { model -> String? in
                guard let name = model["name"] as? String else { return nil }
                // Gemini API returns "models/gemini-2.5-flash" format, strip prefix
                return name.replacingOccurrences(of: "models/", with: "")
            }
            .filter { $0.hasPrefix("gemini") }
            .sorted()
    }

    // MARK: - Private

    private func performRequest(_ request: LLMRequest) async throws -> LLMResponse {
        let model = request.model ?? providerType.defaultModel
        let url = URL(string: "\(baseURL)/models/\(model):generateContent?key=\(apiKey)")!

        var urlRequest = URLRequest(url: url, timeoutInterval: LLMTimeoutSetting.interval)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = buildRequestBody(request)
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await executeRequest(urlRequest)
        return try parseResponse(data, response: response, model: model)
    }

    private func buildRequestBody(_ request: LLMRequest) -> [String: Any] {
        var body: [String: Any] = [:]

        // System instruction — Gemini uses a top-level "system_instruction"
        let systemMessages = request.messages.filter { $0.role == .system }
        let nonSystemMessages = request.messages.filter { $0.role != .system }

        if !systemMessages.isEmpty {
            let systemText = systemMessages
                .flatMap { $0.content.compactMap { $0.textValue } }
                .joined(separator: "\n")
            body["system_instruction"] = [
                "parts": [["text": systemText]]
            ]
        }

        // Contents — Gemini uses "user" and "model" roles
        body["contents"] = nonSystemMessages.map { message -> [String: Any] in
            let role = message.role == .assistant ? "model" : "user"

            let parts: [[String: Any]] = message.content.map { content in
                switch content {
                case .text(let text):
                    return ["text": text]
                case .imageData(let data, let mimeType):
                    return [
                        "inline_data": [
                            "mime_type": mimeType,
                            "data": data.base64EncodedString(),
                        ]
                    ]
                }
            }

            return ["role": role, "parts": parts]
        }

        // Generation config
        var generationConfig: [String: Any] = [
            "temperature": request.temperature,
        ]
        if let maxTokens = request.maxTokens {
            generationConfig["maxOutputTokens"] = maxTokens
        }
        if request.responseFormat == .json {
            generationConfig["responseMimeType"] = "application/json"
        }
        body["generationConfig"] = generationConfig

        return body
    }

    private func executeRequest(_ urlRequest: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: urlRequest)
        } catch {
            throw LLMError.networkError(error)
        }
    }

    private func parseResponse(
        _ data: Data, response: URLResponse, model: String
    ) throws -> LLMResponse {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LLMError.invalidResponse("非 HTTP 回應。")
        }

        try mapHTTPError(statusCode: httpResponse.statusCode, data: data)

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LLMError.invalidResponse("無法解析 JSON 回應。")
        }

        guard let candidates = json["candidates"] as? [[String: Any]],
              let firstCandidate = candidates.first
        else {
            // 檢查是否被安全過濾 (promptFeedback)
            if let feedback = json["promptFeedback"] as? [String: Any],
               let blockReason = feedback["blockReason"] as? String {
                throw LLMError.invalidResponse("被安全過濾：\(blockReason)")
            }
            throw LLMError.invalidResponse("回應格式不正確。")
        }

        // candidate 可能沒有 content（被安全過濾時 finishReason=SAFETY）
        let textContent: String
        if let content = firstCandidate["content"] as? [String: Any],
           let parts = content["parts"] as? [[String: Any]] {
            textContent = parts.compactMap { $0["text"] as? String }.joined()
        } else if let finishReason = firstCandidate["finishReason"] as? String,
                  finishReason == "STOP" || finishReason == "MAX_TOKENS" {
            // 有 candidate 但無 content，視為空回應（測試連線仍算成功）
            textContent = ""
        } else {
            let reason = firstCandidate["finishReason"] as? String ?? "unknown"
            throw LLMError.invalidResponse("回應被過濾：\(reason)")
        }

        var usage: LLMUsage?
        if let usageDict = json["usageMetadata"] as? [String: Any],
           let promptTokens = usageDict["promptTokenCount"] as? Int,
           let completionTokens = usageDict["candidatesTokenCount"] as? Int
        {
            usage = LLMUsage(promptTokens: promptTokens, completionTokens: completionTokens)
        }

        return LLMResponse(content: textContent, model: model, usage: usage)
    }

    private func mapHTTPError(statusCode: Int, data: Data) throws {
        switch statusCode {
        case 200...299:
            return
        case 400:
            let message = extractErrorMessage(from: data) ?? "請求無效"
            if message.lowercased().contains("api key") {
                throw LLMError.invalidAPIKey
            }
            throw LLMError.unknown(message)
        case 403:
            throw LLMError.invalidAPIKey
        case 429:
            throw LLMError.rateLimited(retryAfter: nil)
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
