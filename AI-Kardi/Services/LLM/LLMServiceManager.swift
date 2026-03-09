import Foundation
import Observation
import Security

// MARK: - Keychain Helper

struct KeychainHelper {

    private static let serviceName = "com.ai-kardi.llm"

    static func save(_ data: Data, for key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key,
        ]

        // Delete existing item first
        SecItemDelete(query as CFDictionary)

        var addQuery = query
        addQuery[kSecValueData as String] = data

        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw LLMError.unknown("Keychain 儲存失敗，狀態碼：\(status)")
        }
    }

    static func read(for key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    static func delete(for key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Service Manager

@Observable
final class LLMServiceManager {

    private static let providerKey = "llm_current_provider"

    var currentProvider: LLMProviderType {
        didSet {
            UserDefaults.standard.set(currentProvider.rawValue, forKey: Self.providerKey)
            refreshService()
        }
    }

    private(set) var currentService: LLMServiceProtocol?

    /// 用戶在設定中選擇的模型名稱
    var currentModel: String {
        let key = "llm_model_\(currentProvider.rawValue)"
        return UserDefaults.standard.string(forKey: key) ?? currentProvider.defaultModel
    }

    init() {
        if let raw = UserDefaults.standard.string(forKey: Self.providerKey),
           let provider = LLMProviderType(rawValue: raw)
        {
            self.currentProvider = provider
        } else {
            self.currentProvider = .openAI
        }
        refreshService()
    }

    // MARK: - Provider Management

    func setProvider(_ provider: LLMProviderType) {
        currentProvider = provider
    }

    // MARK: - API Key Management

    func getAPIKey(for provider: LLMProviderType) -> String? {
        guard let data = KeychainHelper.read(for: keychainKey(for: provider)) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func setAPIKey(_ apiKey: String, for provider: LLMProviderType) throws {
        guard let data = apiKey.data(using: .utf8) else {
            throw LLMError.unknown("無法編碼 API 金鑰。")
        }
        try KeychainHelper.save(data, for: keychainKey(for: provider))

        if provider == currentProvider {
            refreshService()
        }
    }

    func removeAPIKey(for provider: LLMProviderType) {
        KeychainHelper.delete(for: keychainKey(for: provider))

        if provider == currentProvider {
            currentService = nil
        }
    }

    // MARK: - Private

    private func keychainKey(for provider: LLMProviderType) -> String {
        "llm_api_key_\(provider.rawValue)"
    }

    private func refreshService() {
        guard let apiKey = getAPIKey(for: currentProvider), !apiKey.isEmpty else {
            currentService = nil
            return
        }
        currentService = LLMServiceFactory.createService(for: currentProvider, apiKey: apiKey)
    }
}
