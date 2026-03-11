import Foundation

struct CyclePredictionEngine {

    // MARK: - Age-Based Defaults

    /// 根據年齡提供預設週期長度
    static func defaultCycleLength(age: Int?) -> Double {
        guard let age else { return 28.0 }
        switch age {
        case ..<18:     return 30.0   // 青少年週期較長且不規律
        case 18..<25:   return 29.0   // 年輕成人
        case 25..<35:   return 28.0   // 最穩定期
        case 35..<40:   return 27.0   // 開始縮短
        case 40..<45:   return 26.0   // 更年期前期
        case 45...:     return 25.0   // 更年期過渡
        default:        return 28.0
        }
    }

    /// 根據年齡提供預設經期天數
    static func defaultPeriodLength(age: Int?) -> Double {
        guard let age else { return 5.0 }
        switch age {
        case ..<18:     return 5.0
        case 18..<35:   return 5.0
        case 35..<45:   return 4.5
        case 45...:     return 4.0
        default:        return 5.0
        }
    }

    // MARK: - Average Cycle Length

    /// 加權平均週期長度（近期權重更高），排除異常值
    func averageCycleLength(from periods: [PeriodRecord]) -> Double? {
        let sorted = periods.sorted { $0.startDate < $1.startDate }
        guard sorted.count >= 2 else { return nil }

        var cycleLengths: [Double] = []
        for i in 1..<sorted.count {
            let days = Calendar.current.dateComponents([.day], from: sorted[i - 1].startDate, to: sorted[i].startDate).day ?? 0
            cycleLengths.append(Double(days))
        }

        guard !cycleLengths.isEmpty else { return nil }

        // 排除明顯異常值（<15 天或 >60 天可能是錯誤記錄）
        let filtered = cycleLengths.filter { $0 >= 15 && $0 <= 60 }
        guard !filtered.isEmpty else { return cycleLengths.last }

        // 加權：最近 → 最遠，權重遞減
        let weights: [Double] = filtered.enumerated().map { index, _ in
            let distanceFromEnd = filtered.count - 1 - index
            switch distanceFromEnd {
            case 0: return 4.0   // 最近一次
            case 1: return 3.0
            case 2: return 2.0
            default: return 1.0
            }
        }

        let weightedSum = zip(filtered, weights).reduce(0.0) { $0 + $1.0 * $1.1 }
        let totalWeight = weights.reduce(0, +)
        return weightedSum / totalWeight
    }

    // MARK: - Average Period Length

    func averagePeriodLength(from periods: [PeriodRecord]) -> Double? {
        let completed = periods.filter { $0.endDate != nil }
        guard !completed.isEmpty else { return nil }

        let totalDays = completed.reduce(0.0) { sum, record in
            let days = Calendar.current.dateComponents([.day], from: record.startDate, to: record.endDate!).day ?? 0
            return sum + Double(max(days, 1))
        }
        return totalDays / Double(completed.count)
    }

    // MARK: - Predict Next Period

    func predictNextPeriod(from periods: [PeriodRecord], age: Int? = nil) -> Date? {
        guard let lastPeriod = periods.sorted(by: { $0.startDate < $1.startDate }).last else {
            return nil
        }
        let cycleLength = Int((averageCycleLength(from: periods) ?? Self.defaultCycleLength(age: age)).rounded())
        return Calendar.current.date(byAdding: .day, value: cycleLength, to: lastPeriod.startDate)
    }

    // MARK: - Luteal Phase Length

    /// 動態黃體期長度：根據週期長度調整
    /// 黃體期通常 12-16 天，短週期黃體期較短，長週期黃體期較長
    func lutealPhaseLength(cycleLength: Double) -> Int {
        switch cycleLength {
        case ..<24:     return 12   // 短週期
        case 24..<26:   return 13
        case 26..<30:   return 14   // 標準
        case 30..<33:   return 15
        case 33...:     return 16   // 長週期
        default:        return 14
        }
    }

    // MARK: - Predict Ovulation Window

    /// 排卵預測：根據動態黃體期計算
    /// 排卵日 = 下次經期 - 黃體期天數
    /// 受孕窗口 = 排卵日前 4 天 ~ 排卵日後 1 天（共 6 天）
    /// 精子可存活 3-5 天，卵子存活 12-24 小時
    func predictOvulationWindow(nextPeriodDate: Date, cycleLength: Double = 28.0) -> DateInterval {
        let calendar = Calendar.current
        let lutealDays = lutealPhaseLength(cycleLength: cycleLength)
        let ovulationDate = calendar.date(byAdding: .day, value: -lutealDays, to: nextPeriodDate)!
        let windowStart = calendar.date(byAdding: .day, value: -4, to: ovulationDate)!
        let windowEnd = calendar.date(byAdding: .day, value: 1, to: ovulationDate)!
        return DateInterval(start: windowStart, end: windowEnd)
    }

    /// 排卵高峰日（受孕機率最高的那天）
    func ovulationPeakDate(nextPeriodDate: Date, cycleLength: Double = 28.0) -> Date {
        let lutealDays = lutealPhaseLength(cycleLength: cycleLength)
        return Calendar.current.date(byAdding: .day, value: -lutealDays, to: nextPeriodDate)!
    }

    // MARK: - Current Phase

    func currentPhase(for date: Date, lastPeriodStart: Date, avgCycleLength: Int, avgPeriodLength: Int = 5) -> CyclePhase {
        let calendar = Calendar.current
        let dayInCycle = (calendar.dateComponents([.day], from: lastPeriodStart, to: date).day ?? 0) + 1

        guard dayInCycle > 0 && dayInCycle <= avgCycleLength else {
            return .follicular
        }

        let lutealDays = lutealPhaseLength(cycleLength: Double(avgCycleLength))
        let ovulationDay = avgCycleLength - lutealDays

        if dayInCycle <= avgPeriodLength {
            return .menstrual
        } else if dayInCycle < ovulationDay - 4 {
            return .follicular
        } else if dayInCycle <= ovulationDay + 1 {
            return .ovulation
        } else {
            return .luteal
        }
    }

    // MARK: - Cycle Regularity

    /// 週期規律性評估（標準差）
    func cycleRegularity(from periods: [PeriodRecord]) -> Double? {
        let sorted = periods.sorted { $0.startDate < $1.startDate }
        guard sorted.count >= 3 else { return nil }

        var cycleLengths: [Double] = []
        for i in 1..<sorted.count {
            let days = Calendar.current.dateComponents([.day], from: sorted[i - 1].startDate, to: sorted[i].startDate).day ?? 0
            cycleLengths.append(Double(days))
        }

        guard cycleLengths.count >= 2 else { return nil }

        let mean = cycleLengths.reduce(0, +) / Double(cycleLengths.count)
        let variance = cycleLengths.reduce(0.0) { $0 + pow($1 - mean, 2) } / Double(cycleLengths.count)
        return sqrt(variance) // 標準差
    }

    // MARK: - Detect Anomalies

    func detectAnomalies(periods: [PeriodRecord], predictedNextPeriod: Date? = nil) -> [CycleAnomaly] {
        let sorted = periods.sorted { $0.startDate < $1.startDate }
        var anomalies: [CycleAnomaly] = []

        guard sorted.count >= 2 else {
            if let predicted = predictedNextPeriod {
                let daysLate = Calendar.current.dateComponents([.day], from: predicted, to: Date()).day ?? 0
                if daysLate > 7 {
                    anomalies.append(.late)
                }
            }
            return anomalies
        }

        for i in 1..<sorted.count {
            let days = Calendar.current.dateComponents([.day], from: sorted[i - 1].startDate, to: sorted[i].startDate).day ?? 0
            if days < 21 {
                anomalies.append(.tooShort)
            }
            if days > 35 {
                anomalies.append(.tooLong)
            }
        }

        if let predicted = predictedNextPeriod {
            let daysLate = Calendar.current.dateComponents([.day], from: predicted, to: Date()).day ?? 0
            if daysLate > 7 {
                anomalies.append(.late)
            }
        }

        var seen = Set<String>()
        return anomalies.filter { seen.insert($0.rawValue).inserted }
    }
}
