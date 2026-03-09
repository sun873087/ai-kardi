import Foundation

struct GroqService: LLMServiceProtocol, Sendable {

    let providerType: LLMProviderType = .groq

    private let openAIService: OpenAIService

    init(apiKey: String, session: URLSession = .shared) {
        self.openAIService = OpenAIService(
            apiKey: apiKey,
            baseURL: "https://api.groq.com/openai/v1",
            session: session
        )
    }

    // MARK: - LLMServiceProtocol

    func sendRequest(_ request: LLMRequest) async throws -> LLMResponse {
        let groqRequest = applyDefaultModel(request)
        return try await openAIService.performRequest(groqRequest)
    }

    func sendVisionRequest(_ request: LLMRequest) async throws -> LLMResponse {
        let groqRequest = applyDefaultModel(request)
        return try await openAIService.performRequest(groqRequest)
    }

    // MARK: - List Models

    func listModels() async throws -> [String] {
        try await openAIService.listModels()
    }

    // MARK: - Private

    private func applyDefaultModel(_ request: LLMRequest) -> LLMRequest {
        if request.model != nil { return request }
        return LLMRequest(
            messages: request.messages,
            model: providerType.defaultModel,
            temperature: request.temperature,
            maxTokens: request.maxTokens,
            responseFormat: request.responseFormat
        )
    }
}
