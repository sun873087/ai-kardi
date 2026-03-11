import SwiftUI

// MARK: - Flow Intensity

enum FlowIntensity: String, Codable, CaseIterable {
    case spotting
    case light
    case medium
    case heavy

    var displayName: String {
        switch self {
        case .spotting: "點滴"
        case .light: "輕"
        case .medium: "中"
        case .heavy: "重"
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
        case .cramps: "經痛"
        case .moodSwings: "情緒波動"
        case .fatigue: "疲倦"
        case .headache: "頭痛"
        case .bloating: "腹脹"
        case .breastTenderness: "乳房脹痛"
        case .acne: "痘痘"
        case .backPain: "腰痠"
        case .nausea: "噁心"
        case .insomnia: "失眠"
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
        case .dry: "乾燥"
        case .sticky: "黏稠"
        case .creamy: "乳狀"
        case .eggWhite: "蛋清狀"
        case .watery: "水狀"
        }
    }
}

// MARK: - Ovulation Test Result

enum OvulationTestResult: String, Codable, CaseIterable {
    case positive
    case negative

    var displayName: String {
        switch self {
        case .positive: "陽性"
        case .negative: "陰性"
        }
    }
}

// MARK: - Fertility Mode

enum FertilityMode: String, Codable, CaseIterable {
    case tryingToConceive
    case notTrying

    var displayName: String {
        switch self {
        case .tryingToConceive: "備孕中"
        case .notTrying: "非備孕"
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
        case .menstrual: "經期"
        case .follicular: "濾泡期"
        case .ovulation: "排卵期"
        case .luteal: "黃體期"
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
        case .tooShort: "週期過短（少於 21 天），建議諮詢婦產科醫師。"
        case .tooLong: "週期過長（超過 35 天），建議諮詢婦產科醫師。"
        case .late: "經期逾期超過 7 天，可能需要留意。"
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
