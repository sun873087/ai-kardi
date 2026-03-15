import Foundation

// MARK: - Provider Type

enum LLMProviderType: String, Codable, CaseIterable, Identifiable {
    case openAI
    case claude
    case gemini
    case groq

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .openAI: "OpenAI"
        case .claude: "Claude"
        case .gemini: "Gemini"
        case .groq: "Groq"
        }
    }

    var defaultModel: String {
        switch self {
        case .openAI: "gpt-4.1"
        case .claude: "claude-sonnet-4-6"
        case .gemini: "gemini-2.5-flash"
        case .groq: "llama-3.3-70b-versatile"
        }
    }

    var apiKeyURL: URL? {
        switch self {
        case .openAI: URL(string: "https://platform.openai.com/api-keys")
        case .claude: URL(string: "https://console.anthropic.com/settings/keys")
        case .gemini: URL(string: "https://aistudio.google.com/apikey")
        case .groq:   URL(string: "https://console.groq.com/keys")
        }
    }

    /// 該 provider 是否支援圖片輸入（Vision）— 不再寫死，一律嘗試發送，失敗再報錯
    var supportsVision: Bool { true }
}

// MARK: - Request

struct LLMRequest {
    let messages: [LLMChatMessage]
    let model: String?
    let temperature: Double
    let maxTokens: Int?
    let responseFormat: LLMResponseFormat?

    init(
        messages: [LLMChatMessage],
        model: String? = nil,
        temperature: Double = 0.7,
        maxTokens: Int? = nil,
        responseFormat: LLMResponseFormat? = nil
    ) {
        self.messages = messages
        self.model = model
        self.temperature = temperature
        self.maxTokens = maxTokens
        self.responseFormat = responseFormat
    }
}

// MARK: - Chat Message

struct LLMChatMessage {
    let role: LLMRole
    let content: [LLMContent]

    init(role: LLMRole, content: [LLMContent]) {
        self.role = role
        self.content = content
    }

    init(role: LLMRole, text: String) {
        self.role = role
        self.content = [.text(text)]
    }
}

// MARK: - Content

enum LLMContent {
    case text(String)
    case imageData(Data, mimeType: String)

    var textValue: String? {
        if case .text(let string) = self { return string }
        return nil
    }
}

// MARK: - Role

enum LLMRole: String, Codable {
    case system
    case user
    case assistant
}

// MARK: - Response Format

enum LLMResponseFormat {
    case json
    case text
}

// MARK: - Response

struct LLMResponse {
    let content: String
    let model: String
    let usage: LLMUsage?
}

// MARK: - Usage

struct LLMUsage {
    let promptTokens: Int
    let completionTokens: Int

    var totalTokens: Int { promptTokens + completionTokens }
}

// MARK: - Timeout Setting

enum LLMTimeoutSetting {
    private static let key = "llm_timeout_interval"

    /// 取得使用者設定的 timeout（秒），預設 300
    static var interval: TimeInterval {
        let saved = SyncedSettings.shared.double(forKey: key)
        return saved > 0 ? saved : 300
    }

    static func set(_ seconds: TimeInterval) {
        SyncedSettings.shared.set(seconds, forKey: key)
    }
}

// MARK: - Daily Calorie Target Setting

enum DailyCalorieTargetSetting {
    private static let key = "daily_calorie_target"

    /// 取得使用者設定的每日熱量目標（大卡），預設 2000
    static var target: Int {
        let saved = SyncedSettings.shared.integer(forKey: key)
        return saved > 0 ? saved : 2000
    }

    static func set(_ value: Int) {
        SyncedSettings.shared.set(value, forKey: key)
    }
}

// MARK: - Chat History Retention Setting

enum ChatHistoryRetentionSetting {
    private static let key = "chat_history_retention_days"

    /// 對話歷史保留天數，預設 7，範圍 1-30
    static var days: Int {
        let saved = SyncedSettings.shared.integer(forKey: key)
        return saved > 0 ? min(saved, 30) : 7
    }

    static func set(_ value: Int) {
        SyncedSettings.shared.set(max(1, min(value, 30)), forKey: key)
    }
}

// MARK: - Chat History Count Setting

enum ChatHistoryCountSetting {
    private static let key = "chat_history_count"

    /// 每次帶入的歷史訊息數量，預設 20，範圍 2-50
    static var count: Int {
        let saved = SyncedSettings.shared.integer(forKey: key)
        return saved > 0 ? min(saved, 50) : 20
    }

    static func set(_ value: Int) {
        SyncedSettings.shared.set(max(2, min(value, 50)), forKey: key)
    }
}


// MARK: - Daily Water Target Setting

enum DailyWaterTargetSetting {
    private static let key = "daily_water_target"

    /// 取得使用者設定的每日水分目標（mL），預設 2000
    static var target: Int {
        let saved = SyncedSettings.shared.integer(forKey: key)
        return saved > 0 ? saved : 2000
    }

    static func set(_ value: Int) {
        SyncedSettings.shared.set(value, forKey: key)
    }
}

