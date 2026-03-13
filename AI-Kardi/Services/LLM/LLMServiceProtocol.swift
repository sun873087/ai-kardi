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
            String(localized: "API 金鑰無效或未設定。")
        case .networkError(let error):
            String(localized: "網路錯誤：\(error.localizedDescription)")
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                String(localized: "已達到速率限制，請在 \(seconds) 秒後重試。")
            } else {
                String(localized: "已達到速率限制，請稍後重試。")
            }
        case .invalidResponse(let detail):
            String(localized: "無效的回應：\(detail)")
        case .modelNotAvailable(let model):
            String(localized: "模型不可用：\(model)")
        case .unknown(let message):
            String(localized: "未知錯誤：\(message)")
        }
    }
}
