import Foundation

enum MenstrualCycleSettings {

    private static let defaults = UserDefaults.standard

    // MARK: - Keys

    private enum Key {
        static let isEnabled = "menstrualCycle_isEnabled"
        static let fertilityMode = "menstrualCycle_fertilityMode"
        static let writeToHealthKit = "menstrualCycle_writeToHealthKit"
        static let hasSeenPrivacyNotice = "menstrualCycle_hasSeenPrivacyNotice"
        static let userBirthYear = "menstrualCycle_userBirthYear"
        static let useLLMPrediction = "menstrualCycle_useLLMPrediction"
    }

    // MARK: - Properties

    static var isEnabled: Bool {
        get { defaults.bool(forKey: Key.isEnabled) }
        set { defaults.set(newValue, forKey: Key.isEnabled) }
    }

    static var fertilityMode: FertilityMode {
        get {
            guard let raw = defaults.string(forKey: Key.fertilityMode),
                  let mode = FertilityMode(rawValue: raw) else {
                return .notTrying
            }
            return mode
        }
        set { defaults.set(newValue.rawValue, forKey: Key.fertilityMode) }
    }

    static var writeToHealthKit: Bool {
        get {
            // 預設 true，但 UserDefaults 預設為 false
            if defaults.object(forKey: Key.writeToHealthKit) == nil {
                return true
            }
            return defaults.bool(forKey: Key.writeToHealthKit)
        }
        set { defaults.set(newValue, forKey: Key.writeToHealthKit) }
    }

    static var hasSeenPrivacyNotice: Bool {
        get { defaults.bool(forKey: Key.hasSeenPrivacyNotice) }
        set { defaults.set(newValue, forKey: Key.hasSeenPrivacyNotice) }
    }

    /// 使用者出生年份（手動輸入，0 表示未設定）
    static var userBirthYear: Int {
        get { defaults.integer(forKey: Key.userBirthYear) }
        set { defaults.set(newValue, forKey: Key.userBirthYear) }
    }

    /// 使用 AI 預測週期（預設開啟）
    static var useLLMPrediction: Bool {
        get {
            if defaults.object(forKey: Key.useLLMPrediction) == nil {
                return true
            }
            return defaults.bool(forKey: Key.useLLMPrediction)
        }
        set { defaults.set(newValue, forKey: Key.useLLMPrediction) }
    }

    /// 根據出生年份計算年齡
    static var userAge: Int? {
        let year = userBirthYear
        guard year > 0 else { return nil }
        let currentYear = Calendar.current.component(.year, from: Date())
        let age = currentYear - year
        return age > 0 && age < 100 ? age : nil
    }
}
