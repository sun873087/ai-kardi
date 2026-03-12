import SwiftUI
import HealthKit

// MARK: - Health Metric Definition

enum HealthMetric: String, CaseIterable, Identifiable {
    // 原有
    case steps
    case heartRate
    case sleep
    case weight
    case bloodPressure

    // 新增 — 活動
    case activeEnergy
    case basalEnergy
    case exerciseTime
    case standTime
    case walkingDistance

    // 新增 — 身體測量
    case bodyFatPercentage
    case bmi
    case waistCircumference
    case bodyTemperature

    // 新增 — 心肺
    case restingHeartRate
    case hrv
    case oxygenSaturation
    case respiratoryRate

    // 新增 — 血糖
    case bloodGlucose

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .steps:              return "步數"
        case .heartRate:          return "心率"
        case .sleep:              return "睡眠"
        case .weight:             return "體重"
        case .bloodPressure:      return "血壓"
        case .activeEnergy:       return "活動能量"
        case .basalEnergy:        return "基礎代謝"
        case .exerciseTime:       return "運動時間"
        case .standTime:          return "站立時數"
        case .walkingDistance:    return "步行距離"
        case .bodyFatPercentage:  return "體脂率"
        case .bmi:                return "BMI"
        case .waistCircumference: return "腰圍"
        case .bodyTemperature:    return "體溫"
        case .restingHeartRate:   return "靜息心率"
        case .hrv:                return "心率變異"
        case .oxygenSaturation:   return "血氧"
        case .respiratoryRate:    return "呼吸速率"
        case .bloodGlucose:       return "血糖"
        }
    }

    var unit: String {
        switch self {
        case .steps:              return "步"
        case .heartRate:          return "bpm"
        case .sleep:              return "小時"
        case .weight:             return "kg"
        case .bloodPressure:      return "mmHg"
        case .activeEnergy:       return "大卡"
        case .basalEnergy:        return "大卡"
        case .exerciseTime:       return "分鐘"
        case .standTime:          return "分鐘"
        case .walkingDistance:    return "公里"
        case .bodyFatPercentage:  return "%"
        case .bmi:                return ""
        case .waistCircumference: return "公分"
        case .bodyTemperature:    return "°C"
        case .restingHeartRate:   return "bpm"
        case .hrv:                return "ms"
        case .oxygenSaturation:   return "%"
        case .respiratoryRate:    return "次/分"
        case .bloodGlucose:       return "mg/dL"
        }
    }

    var icon: String {
        switch self {
        case .steps:              return "figure.walk"
        case .heartRate:          return "heart.fill"
        case .sleep:              return "moon.fill"
        case .weight:             return "scalemass.fill"
        case .bloodPressure:      return "heart.text.square.fill"
        case .activeEnergy:       return "flame.fill"
        case .basalEnergy:        return "bolt.heart.fill"
        case .exerciseTime:       return "figure.run"
        case .standTime:          return "figure.stand"
        case .walkingDistance:    return "map.fill"
        case .bodyFatPercentage:  return "percent"
        case .bmi:                return "figure.arms.open"
        case .waistCircumference: return "ruler.fill"
        case .bodyTemperature:    return "thermometer.medium"
        case .restingHeartRate:   return "heart.circle.fill"
        case .hrv:                return "waveform.path.ecg"
        case .oxygenSaturation:   return "lungs.fill"
        case .respiratoryRate:    return "wind"
        case .bloodGlucose:       return "drop.fill"
        }
    }

    var color: Color {
        switch self {
        case .steps:              return .green
        case .heartRate:          return .red
        case .sleep:              return .indigo
        case .weight:             return .orange
        case .bloodPressure:      return .pink
        case .activeEnergy:       return .orange
        case .basalEnergy:        return .yellow
        case .exerciseTime:       return .mint
        case .standTime:          return .teal
        case .walkingDistance:    return .cyan
        case .bodyFatPercentage:  return .brown
        case .bmi:                return .purple
        case .waistCircumference: return .gray
        case .bodyTemperature:    return .red
        case .restingHeartRate:   return .pink
        case .hrv:                return .purple
        case .oxygenSaturation:   return .blue
        case .respiratoryRate:    return .teal
        case .bloodGlucose:       return .red
        }
    }

    /// 是否預設啟用
    var isEnabledByDefault: Bool {
        switch self {
        case .steps, .heartRate, .sleep, .weight, .bloodPressure:
            return true
        default:
            return false
        }
    }

    /// 值的格式化（今日卡片用）
    func formatValue(_ value: Double) -> String {
        switch self {
        case .steps, .exerciseTime, .standTime:
            return String(format: "%.0f", value)
        case .heartRate, .restingHeartRate, .respiratoryRate, .activeEnergy, .basalEnergy:
            return String(format: "%.0f", value)
        case .sleep:
            return String(format: "%.1f", value)
        case .weight, .walkingDistance:
            return value > 0 ? String(format: "%.1f", value) : "--"
        case .bodyFatPercentage, .oxygenSaturation:
            return value > 0 ? String(format: "%.1f", value) : "--"
        case .bmi:
            return value > 0 ? String(format: "%.1f", value) : "--"
        case .waistCircumference:
            return value > 0 ? String(format: "%.1f", value) : "--"
        case .bodyTemperature:
            return value > 0 ? String(format: "%.1f", value) : "--"
        case .hrv:
            return value > 0 ? String(format: "%.0f", value) : "--"
        case .bloodPressure:
            return String(format: "%.0f", value)
        case .bloodGlucose:
            return value > 0 ? String(format: "%.0f", value) : "--"
        }
    }

    /// 是否為簡單 quantity type（可用通用 fetch）
    var isSimpleQuantity: Bool {
        switch self {
        case .sleep, .bloodPressure:
            return false
        default:
            return true
        }
    }

    /// HKQuantityTypeIdentifier（sleep 和 bloodPressure 特殊處理）
    var hkQuantityIdentifier: HKQuantityTypeIdentifier? {
        switch self {
        case .steps:              return .stepCount
        case .heartRate:          return .heartRate
        case .weight:             return .bodyMass
        case .activeEnergy:       return .activeEnergyBurned
        case .basalEnergy:        return .basalEnergyBurned
        case .exerciseTime:       return .appleExerciseTime
        case .standTime:          return .appleStandTime
        case .walkingDistance:    return .distanceWalkingRunning
        case .bodyFatPercentage:  return .bodyFatPercentage
        case .bmi:                return .bodyMassIndex
        case .waistCircumference: return .waistCircumference
        case .bodyTemperature:    return .bodyTemperature
        case .restingHeartRate:   return .restingHeartRate
        case .hrv:                return .heartRateVariabilitySDNN
        case .oxygenSaturation:   return .oxygenSaturation
        case .respiratoryRate:    return .respiratoryRate
        case .bloodGlucose:       return .bloodGlucose
        case .sleep, .bloodPressure:
            return nil
        }
    }

    /// HKUnit
    var hkUnit: HKUnit? {
        switch self {
        case .steps:              return .count()
        case .heartRate:          return HKUnit.count().unitDivided(by: .minute())
        case .weight:             return .gramUnit(with: .kilo)
        case .activeEnergy:       return .kilocalorie()
        case .basalEnergy:        return .kilocalorie()
        case .exerciseTime:       return .minute()
        case .standTime:          return .minute()
        case .walkingDistance:    return .meterUnit(with: .kilo)
        case .bodyFatPercentage:  return .percent()
        case .bmi:                return .count()
        case .waistCircumference: return .meterUnit(with: .centi)
        case .bodyTemperature:    return .degreeCelsius()
        case .restingHeartRate:   return HKUnit.count().unitDivided(by: .minute())
        case .hrv:                return .secondUnit(with: .milli)
        case .oxygenSaturation:   return .percent()
        case .respiratoryRate:    return HKUnit.count().unitDivided(by: .minute())
        case .bloodGlucose:       return HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
        case .sleep, .bloodPressure:
            return nil
        }
    }

    /// 聚合方式
    var aggregationOption: HKStatisticsOptions {
        switch self {
        case .steps, .activeEnergy, .basalEnergy, .exerciseTime, .standTime, .walkingDistance:
            return .cumulativeSum
        default:
            return .discreteAverage
        }
    }

    /// 分組
    static var activityMetrics: [HealthMetric] {
        [.steps, .activeEnergy, .basalEnergy, .exerciseTime, .standTime, .walkingDistance]
    }
    static var bodyMetrics: [HealthMetric] {
        [.weight, .bodyFatPercentage, .bmi, .waistCircumference, .bodyTemperature, .bloodGlucose]
    }
    static var cardioMetrics: [HealthMetric] {
        [.heartRate, .restingHeartRate, .hrv, .bloodPressure, .oxygenSaturation, .respiratoryRate]
    }
    static var otherMetrics: [HealthMetric] {
        [.sleep]
    }
}

// MARK: - Settings

enum HealthMetricSettings {
    private static let prefix = "health_metric_enabled_"

    static func isEnabled(_ metric: HealthMetric) -> Bool {
        let key = prefix + metric.rawValue
        if UserDefaults.standard.object(forKey: key) == nil {
            return metric.isEnabledByDefault
        }
        return UserDefaults.standard.bool(forKey: key)
    }

    static func setEnabled(_ metric: HealthMetric, _ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: prefix + metric.rawValue)
    }

    static var enabledMetrics: [HealthMetric] {
        HealthMetric.allCases.filter { isEnabled($0) }
    }
}
