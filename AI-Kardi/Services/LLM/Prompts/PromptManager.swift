import Foundation

// MARK: - Prompt Identifier

enum PromptIdentifier: String, CaseIterable, Identifiable {
    case foodAnalysis
    case healthReportParsing
    case healthSuggestion
    case mealSuggestion
    case weeklyReport
    case yearlyComparison
    case cycleAnalysis
    case cyclePrediction
    case chatQA

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .foodAnalysis: String(localized: "食物照片分析")
        case .healthReportParsing: String(localized: "健檢報告解析")
        case .healthSuggestion: String(localized: "每日健康建議")
        case .mealSuggestion: String(localized: "AI 推薦下一餐")
        case .weeklyReport: String(localized: "每週健康週報")
        case .yearlyComparison: String(localized: "年度健檢比較")
        case .cycleAnalysis: String(localized: "經期深度分析")
        case .cyclePrediction: String(localized: "經期週期預測")
        case .chatQA: String(localized: "AI 健康問答")
        }
    }

    var description: String {
        switch self {
        case .foodAnalysis:
            String(localized: "拍照後 AI 辨識食物種類、估算熱量與營養素")
        case .healthReportParsing:
            String(localized: "上傳健檢報告照片後，AI 擷取檢驗項目與數值")
        case .healthSuggestion:
            String(localized: "首頁的 AI 健康建議，綜合 Apple Health、飲食、天氣、健檢數據")
        case .mealSuggestion:
            String(localized: "根據今日已吃的食物和剩餘熱量，推薦適合的下一餐")
        case .weeklyReport:
            String(localized: "每週一份的健康總結，從營養師、健身教練、健康管理師三個角度分析")
        case .yearlyComparison:
            String(localized: "比較多年度健檢報告的數值變化趨勢")
        case .cycleAnalysis:
            String(localized: "AI 分析經期歷史、預測校正、個人化飲食運動建議")
        case .cyclePrediction:
            String(localized: "AI 根據歷史數據預測週期長度、經期天數、排卵時機")
        case .chatQA:
            String(localized: "根據健康數據進行多輪 AI 問答，提供個人化健康建議")
        }
    }

    var icon: String {
        switch self {
        case .foodAnalysis: "fork.knife"
        case .healthReportParsing: "doc.text.magnifyingglass"
        case .healthSuggestion: "heart.text.square"
        case .mealSuggestion: "takeoutbag.and.cup.and.straw"
        case .weeklyReport: "chart.bar.doc.horizontal"
        case .yearlyComparison: "chart.line.uptrend.xyaxis"
        case .cycleAnalysis: "waveform.path.ecg"
        case .cyclePrediction: "calendar.badge.clock"
        case .chatQA: "bubble.left.and.bubble.right"
        }
    }

    /// 此 prompt 使用的佔位符，無佔位符則為空陣列
    var placeholders: [(key: String, description: String)] {
        switch self {
        case .foodAnalysis, .healthReportParsing:
            []
        case .healthSuggestion:
            [("healthData", String(localized: "系統自動組裝的健康數據（Apple Health 週間平均、健檢報告異常、經期資訊、天氣）"))]
        case .mealSuggestion:
            [("contextData", String(localized: "系統自動組裝的情境資料（今日飲食紀錄、熱量預算、當前時間、Apple Health 數據、健檢報告、經期資訊）"))]
        case .weeklyReport:
            [("weekData", String(localized: "系統自動組裝的本週數據（Apple Health 每日指標、飲食紀錄、健檢異常、經期資訊）"))]
        case .yearlyComparison:
            [("dataSection", String(localized: "系統自動組裝的歷年健檢數據（各年度檢驗項目名稱、數值、狀態）"))]
        case .cycleAnalysis:
            [("contextData", String(localized: "系統自動組裝的經期數據（年齡、歷史週期、演算法預測、症狀、睡眠運動）"))]
        case .cyclePrediction:
            [("contextData", String(localized: "系統自動組裝的經期歷史與症狀記錄"))]
        case .chatQA:
            [("healthContext", String(localized: "系統自動組裝的健康數據（Apple Health、飲食紀錄、健檢報告、經期資訊）"))]
        }
    }

    /// Bundle 中的 .txt 檔案名稱（不含副檔名）
    var bundleFileName: String {
        switch self {
        case .foodAnalysis: "prompt_food_analysis"
        case .healthReportParsing: "prompt_health_report_parsing"
        case .healthSuggestion: "prompt_health_suggestion"
        case .mealSuggestion: "prompt_meal_suggestion"
        case .weeklyReport: "prompt_weekly_report"
        case .yearlyComparison: "prompt_yearly_comparison"
        case .cycleAnalysis: "prompt_cycle_analysis"
        case .cyclePrediction: "prompt_cycle_prediction"
        case .chatQA: "prompt_chat_qa"
        }
    }

    /// UserDefaults key
    var userDefaultsKey: String {
        "custom_prompt_\(rawValue)"
    }
}

// MARK: - Prompt Manager

final class PromptManager {
    static let shared = PromptManager()
    private init() {}

    /// 當前語系的 prompt 檔名後綴（非中文時回傳 "_en" 等）
    private var localeSuffix: String? {
        let lang = Bundle.main.preferredLocalizations.first ?? "zh-Hant"
        return lang.hasPrefix("zh") ? nil : "_en"
    }

    /// 取得模板：UserDefaults 自訂 → 語系化 Bundle .txt → 預設 Bundle .txt → hardcoded fallback
    func template(for identifier: PromptIdentifier) -> String {
        // 1. UserDefaults 自訂版本
        if let custom = SyncedSettings.shared.string(forKey: identifier.userDefaultsKey),
           !custom.isEmpty {
            return custom
        }

        // 2. 語系化 Bundle .txt（如 prompt_food_analysis_en.txt）
        if let suffix = localeSuffix {
            let localizedName = identifier.bundleFileName + suffix
            if let url = Bundle.main.url(forResource: localizedName, withExtension: "txt"),
               let content = try? String(contentsOf: url, encoding: .utf8),
               !content.isEmpty {
                return content
            }
        }

        // 3. 預設 Bundle .txt（中文版）
        if let url = Bundle.main.url(forResource: identifier.bundleFileName, withExtension: "txt"),
           let content = try? String(contentsOf: url, encoding: .utf8),
           !content.isEmpty {
            return content
        }

        // 4. Hardcoded fallback
        return hardcodedFallback(for: identifier)
    }

    /// 替換模板中的 `{{key}}` 佔位符
    func render(_ template: String, with values: [String: String]) -> String {
        var result = template
        for (key, value) in values {
            result = result.replacingOccurrences(of: "{{\(key)}}", with: value)
        }
        return result
    }

    /// 儲存使用者自訂模板
    func setCustom(_ template: String, for identifier: PromptIdentifier) {
        SyncedSettings.shared.set(template, forKey: identifier.userDefaultsKey)
    }

    /// 重設為預設（移除自訂）
    func resetToDefault(for identifier: PromptIdentifier) {
        SyncedSettings.shared.removeObject(forKey: identifier.userDefaultsKey)
    }

    /// 是否有自訂模板
    func hasCustom(for identifier: PromptIdentifier) -> Bool {
        guard let custom = SyncedSettings.shared.string(forKey: identifier.userDefaultsKey) else {
            return false
        }
        return !custom.isEmpty
    }

    /// 取得預設模板（語系化 Bundle → 預設 Bundle → hardcoded fallback），用於編輯器的「重設」功能
    func defaultTemplate(for identifier: PromptIdentifier) -> String {
        if let suffix = localeSuffix {
            let localizedName = identifier.bundleFileName + suffix
            if let url = Bundle.main.url(forResource: localizedName, withExtension: "txt"),
               let content = try? String(contentsOf: url, encoding: .utf8),
               !content.isEmpty {
                return content
            }
        }
        if let url = Bundle.main.url(forResource: identifier.bundleFileName, withExtension: "txt"),
           let content = try? String(contentsOf: url, encoding: .utf8),
           !content.isEmpty {
            return content
        }
        return hardcodedFallback(for: identifier)
    }

    /// 根據語系回傳 LLM 應回覆的語言名稱
    static var responseLanguage: String {
        let lang = Bundle.main.preferredLocalizations.first ?? "zh-Hant"
        return lang.hasPrefix("zh") ? "Traditional Chinese (zh-TW)" : "English"
    }

    // MARK: - Hardcoded Fallbacks

    private func hardcodedFallback(for identifier: PromptIdentifier) -> String {
        switch identifier {
        case .foodAnalysis:
            FoodAnalysisPrompt.fallbackPrompt
        case .healthReportParsing:
            HealthReportParsingPrompt.fallbackPrompt
        case .healthSuggestion:
            HealthSuggestionPrompt.fallbackPrompt
        case .mealSuggestion:
            MealSuggestionPrompt.fallbackPrompt
        case .weeklyReport:
            WeeklyReportPrompt.fallbackPrompt
        case .yearlyComparison:
            YearlyComparisonPrompt.fallbackPrompt
        case .cycleAnalysis:
            CycleAwarePrompt.fallbackAnalysisPrompt
        case .cyclePrediction:
            CycleAwarePrompt.fallbackPredictionPrompt
        case .chatQA:
            AIChatQAPrompt.fallbackPrompt
        }
    }
}
