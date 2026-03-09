import Foundation

// MARK: - Protocol

protocol LLMServiceProtocol: Sendable {
    var providerType: LLMProviderType { get }
    func sendRequest(_ request: LLMRequest) async throws -> LLMResponse
    func sendVisionRequest(_ request: LLMRequest) async throws -> LLMResponse
    func listModels() async throws -> [String]
}

// MARK: - Error

enum LLMError: LocalizedError {
    case invalidAPIKey
    case networkError(Error)
    case rateLimited(retryAfter: Int?)
    case invalidResponse(String)
    case modelNotAvailable(String)
    case unknown(String)

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:
            "API 金鑰無效或未設定。"
        case .networkError(let error):
            "網路錯誤：\(error.localizedDescription)"
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                "已達到速率限制，請在 \(seconds) 秒後重試。"
            } else {
                "已達到速率限制，請稍後重試。"
            }
        case .invalidResponse(let detail):
            "無效的回應：\(detail)"
        case .modelNotAvailable(let model):
            "模型不可用：\(model)"
        case .unknown(let message):
            "未知錯誤：\(message)"
        }
    }
}
