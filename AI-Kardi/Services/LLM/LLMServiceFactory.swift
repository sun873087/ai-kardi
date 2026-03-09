import Foundation

struct LLMServiceFactory {

    static func createService(
        for provider: LLMProviderType,
        apiKey: String
    ) -> LLMServiceProtocol {
        switch provider {
        case .openAI:
            OpenAIService(apiKey: apiKey)
        case .claude:
            ClaudeService(apiKey: apiKey)
        case .gemini:
            GeminiService(apiKey: apiKey)
        case .groq:
            GroqService(apiKey: apiKey)
        }
    }
}
