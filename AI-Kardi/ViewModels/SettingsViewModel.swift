import SwiftUI
import Observation

@Observable
final class SettingsViewModel {

    // MARK: - Properties

    var selectedProvider: LLMProviderType = .openAI
    var apiKeys: [LLMProviderType: String] = [:]
    var selectedModels: [LLMProviderType: String] = [:]

    /// 從 API 動態取得的模型清單（per provider）
    var fetchedModels: [LLMProviderType: [String]] = [:]
    var isFetchingModels: Bool = false
    var fetchModelsError: String?

    // MARK: - Dependencies

    private let serviceManager: LLMServiceManager

    // MARK: - Init

    init(serviceManager: LLMServiceManager) {
        self.serviceManager = serviceManager
    }

    // MARK: - Load Settings

    func loadSettings() {
        selectedProvider = serviceManager.currentProvider

        for provider in LLMProviderType.allCases {
            apiKeys[provider] = serviceManager.getAPIKey(for: provider) ?? ""

            if let savedModel = UserDefaults.standard.string(forKey: "llm_model_\(provider.rawValue)") {
                selectedModels[provider] = savedModel
            } else {
                selectedModels[provider] = provider.defaultModel
            }
        }
    }

    // MARK: - Save API Key

    func saveAPIKey(for provider: LLMProviderType) {
        guard let key = apiKeys[provider], !key.isEmpty else { return }

        do {
            try serviceManager.setAPIKey(key, for: provider)
        } catch {
            // Keychain save error is handled silently
        }

        if let model = selectedModels[provider] {
            UserDefaults.standard.set(model, forKey: "llm_model_\(provider.rawValue)")
        }

        if provider == selectedProvider {
            serviceManager.setProvider(provider)
        }
    }

    // MARK: - Test Connection

    func testConnection(for provider: LLMProviderType) async -> Bool {
        guard let key = apiKeys[provider], !key.isEmpty else { return false }

        let service = LLMServiceFactory.createService(for: provider, apiKey: key)
        let testMessage = LLMChatMessage(role: .user, text: "Hi")
        let request = LLMRequest(messages: [testMessage], maxTokens: 10)

        do {
            _ = try await service.sendRequest(request)
            return true
        } catch {
            return false
        }
    }

    // MARK: - Fetch Models from API

    /// 從 Provider API 動態取得可用模型列表
    func fetchModels(for provider: LLMProviderType, apiKey: String? = nil) async {
        let key = apiKey ?? serviceManager.getAPIKey(for: provider) ?? apiKeys[provider]
        guard let key, !key.isEmpty else {
            fetchModelsError = String(localized: "請先輸入 API 金鑰。")
            return
        }

        isFetchingModels = true
        fetchModelsError = nil

        let service = LLMServiceFactory.createService(for: provider, apiKey: key)

        do {
            let models = try await service.listModels()
            fetchedModels[provider] = models
        } catch {
            fetchModelsError = String(localized: "取得模型列表失敗：\(error.localizedDescription)")
            // 失敗時使用 fallback 清單
            fetchedModels[provider] = fallbackModels(for: provider)
        }

        isFetchingModels = false
    }

    // MARK: - Available Models

    /// 回傳可用模型：優先使用 API 取得的清單，否則使用 fallback
    func availableModels(for provider: LLMProviderType) -> [String] {
        fetchedModels[provider] ?? fallbackModels(for: provider)
    }

    /// 靜態 fallback 清單（API 無法連線時使用）
    private func fallbackModels(for provider: LLMProviderType) -> [String] {
        switch provider {
        case .openAI:
            return [
                "gpt-4.1",
                "gpt-4.1-mini",
                "gpt-4.1-nano",
                "gpt-4o",
                "gpt-4o-mini",
                "o3",
                "o4-mini",
            ]
        case .claude:
            return [
                "claude-opus-4-6",
                "claude-sonnet-4-6",
                "claude-haiku-4-5-20251001",
                "claude-sonnet-4-20250514",
            ]
        case .gemini:
            return [
                "gemini-2.5-pro",
                "gemini-2.5-flash",
                "gemini-2.0-flash",
                "gemini-2.0-flash-lite",
            ]
        case .groq:
            return [
                "llama-3.3-70b-versatile",
                "llama-3.1-8b-instant",
                "deepseek-r1-distill-llama-70b",
                "mixtral-8x7b-32768",
            ]
        }
    }
}
