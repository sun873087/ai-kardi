import SwiftUI

enum HealthItemCategory: String, Codable, CaseIterable {
    case bloodRoutine
    case liverFunction
    case kidneyFunction
    case bloodSugar
    case bloodLipid
    case thyroid
    case urinalysis
    case metabolic
    case tumor
    case other

    var displayName: String {
        switch self {
        case .bloodRoutine:
            return "血液常規"
        case .liverFunction:
            return "肝功能"
        case .kidneyFunction:
            return "腎功能"
        case .bloodSugar:
            return "血糖"
        case .bloodLipid:
            return "血脂"
        case .thyroid:
            return "甲狀腺"
        case .urinalysis:
            return "尿液檢查"
        case .metabolic:
            return "代謝"
        case .tumor:
            return "腫瘤標記"
        case .other:
            return "其他"
        }
    }

    var icon: String {
        switch self {
        case .bloodRoutine:
            return "drop.fill"
        case .liverFunction:
            return "liver.fill"
        case .kidneyFunction:
            return "kidney.fill"
        case .bloodSugar:
            return "chart.line.uptrend.xyaxis"
        case .bloodLipid:
            return "heart.circle.fill"
        case .thyroid:
            return "allergens.fill"
        case .urinalysis:
            return "flask.fill"
        case .metabolic:
            return "bolt.circle.fill"
        case .tumor:
            return "magnifyingglass.circle.fill"
        case .other:
            return "list.bullet.clipboard.fill"
        }
    }

    var color: Color {
        switch self {
        case .bloodRoutine:
            return .red
        case .liverFunction:
            return .green
        case .kidneyFunction:
            return .brown
        case .bloodSugar:
            return .orange
        case .bloodLipid:
            return .pink
        case .thyroid:
            return .purple
        case .urinalysis:
            return .yellow
        case .metabolic:
            return .cyan
        case .tumor:
            return .indigo
        case .other:
            return .gray
        }
    }
}
