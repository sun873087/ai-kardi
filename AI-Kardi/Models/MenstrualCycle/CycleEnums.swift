import SwiftUI

// MARK: - Flow Intensity

enum FlowIntensity: String, Codable, CaseIterable {
    case spotting
    case light
    case medium
    case heavy

    var displayName: String {
        switch self {
        case .spotting: String(localized: "點滴")
        case .light: String(localized: "輕")
        case .medium: String(localized: "中")
        case .heavy: String(localized: "重")
        }
    }

    var icon: String {
        switch self {
        case .spotting: "drop"
        case .light: "drop.fill"
        case .medium: "drop.circle"
        case .heavy: "drop.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .spotting: .pink.opacity(0.4)
        case .light: .pink.opacity(0.6)
        case .medium: .pink.opacity(0.8)
        case .heavy: .pink
        }
    }
}

// MARK: - Cycle Symptom

enum CycleSymptom: String, Codable, CaseIterable, Identifiable {
    case cramps
    case moodSwings
    case fatigue
    case headache
    case bloating
    case breastTenderness
    case acne
    case backPain
    case nausea
    case insomnia

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .cramps: String(localized: "經痛")
        case .moodSwings: String(localized: "情緒波動")
        case .fatigue: String(localized: "疲倦")
        case .headache: String(localized: "頭痛")
        case .bloating: String(localized: "腹脹")
        case .breastTenderness: String(localized: "乳房脹痛")
        case .acne: String(localized: "痘痘")
        case .backPain: String(localized: "腰痠")
        case .nausea: String(localized: "噁心")
        case .insomnia: String(localized: "失眠")
        }
    }

    var icon: String {
        switch self {
        case .cramps: "bolt.fill"
        case .moodSwings: "brain.head.profile"
        case .fatigue: "battery.25percent"
        case .headache: "brain"
        case .bloating: "circle.fill"
        case .breastTenderness: "heart.circle"
        case .acne: "circle.dotted"
        case .backPain: "figure.walk"
        case .nausea: "face.smiling.inverse"
        case .insomnia: "moon.zzz"
        }
    }
}

// MARK: - Cervical Mucus Type

enum CervicalMucusType: String, Codable, CaseIterable {
    case dry
    case sticky
    case creamy
    case eggWhite
    case watery

    var displayName: String {
        switch self {
        case .dry: String(localized: "乾燥")
        case .sticky: String(localized: "黏稠")
        case .creamy: String(localized: "乳狀")
        case .eggWhite: String(localized: "蛋清狀")
        case .watery: String(localized: "水狀")
        }
    }
}

// MARK: - Ovulation Test Result

enum OvulationTestResult: String, Codable, CaseIterable {
    case positive
    case negative

    var displayName: String {
        switch self {
        case .positive: String(localized: "陽性")
        case .negative: String(localized: "陰性")
        }
    }
}

// MARK: - Fertility Mode

enum FertilityMode: String, Codable, CaseIterable {
    case tryingToConceive
    case notTrying

    var displayName: String {
        switch self {
        case .tryingToConceive: String(localized: "備孕中")
        case .notTrying: String(localized: "非備孕")
        }
    }
}

// MARK: - Cycle Phase

enum CyclePhase: String, Codable, CaseIterable {
    case menstrual
    case follicular
    case ovulation
    case luteal

    var displayName: String {
        switch self {
        case .menstrual: String(localized: "經期")
        case .follicular: String(localized: "濾泡期")
        case .ovulation: String(localized: "排卵期")
        case .luteal: String(localized: "黃體期")
        }
    }

    var color: Color {
        switch self {
        case .menstrual: .red
        case .follicular: .orange
        case .ovulation: .purple
        case .luteal: .blue
        }
    }

    var icon: String {
        switch self {
        case .menstrual: "drop.fill"
        case .follicular: "leaf.fill"
        case .ovulation: "sparkle"
        case .luteal: "moon.fill"
        }
    }
}

// MARK: - Cycle Anomaly

enum CycleAnomaly: String, Codable, Identifiable {
    case tooShort
    case tooLong
    case late

    var id: String { rawValue }

    var description: String {
        switch self {
        case .tooShort: String(localized: "週期過短（少於 21 天），建議諮詢婦產科醫師。")
        case .tooLong: String(localized: "週期過長（超過 35 天），建議諮詢婦產科醫師。")
        case .late: String(localized: "經期逾期超過 7 天，可能需要留意。")
        }
    }

    var icon: String {
        switch self {
        case .tooShort: "exclamationmark.triangle.fill"
        case .tooLong: "exclamationmark.triangle.fill"
        case .late: "clock.badge.exclamationmark.fill"
        }
    }
}
