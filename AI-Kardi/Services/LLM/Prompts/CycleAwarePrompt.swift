import Foundation

enum CycleAwarePrompt {

    /// 建構嵌入 AI prompt 的經期段落（供其他 prompt 引用）
    static func buildCycleDataSection(
        phase: CyclePhase?,
        fertilityMode: FertilityMode,
        recentSymptoms: [CycleSymptom],
        bbt: Double?,
        predictedOvulation: DateInterval?,
        anomalies: [CycleAnomaly]
    ) -> String {
        var section = "\n## 經期追蹤資料\n"

        if let phase {
            section += "- 目前週期階段：\(phase.displayName)\n"
        }

        section += "- 模式：\(fertilityMode.displayName)\n"

        if !recentSymptoms.isEmpty {
            let names = recentSymptoms.map(\.displayName).joined(separator: "、")
            section += "- 近期症狀：\(names)\n"
        }

        if let bbt {
            section += "- 基礎體溫：\(String(format: "%.2f", bbt))°C\n"
        }

        if let window = predictedOvulation {
            let formatter = DateFormatter()
            formatter.dateFormat = "M/d"
            formatter.locale = Locale(identifier: "zh_TW")
            section += "- 預測排卵窗口：\(formatter.string(from: window.start)) ~ \(formatter.string(from: window.end))\n"
        }

        if !anomalies.isEmpty {
            section += "- 異常警示：\n"
            for anomaly in anomalies {
                section += "  - \(anomaly.description)\n"
            }
        }

        if fertilityMode == .tryingToConceive {
            section += "\n**備孕模式已啟用**：請特別關注排卵窗口、受孕時機、營養補充（如葉酸）等建議。\n"
        }

        return section
    }

    // MARK: - Full AI Cycle Analysis

    /// 完整的經期 AI 分析 prompt
    static func buildFullAnalysisPrompt(
        age: Int?,
        fertilityMode: FertilityMode,
        cycleHistory: [CycleHistoryEntry],
        avgCycleLength: Double?,
        avgPeriodLength: Double?,
        lutealDays: Int?,
        regularity: Double?,
        currentPhase: CyclePhase?,
        dayInCycle: Int?,
        nextPeriodDate: Date?,
        ovulationWindow: DateInterval?,
        peakDate: Date?,
        recentSymptoms: [(date: Date, symptoms: [CycleSymptom], bbt: Double?, mucus: CervicalMucusType?)],
        anomalies: [CycleAnomaly],
        sleepAvgHours: Double?,
        exerciseAvgMinutes: Double?
    ) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy/M/d"
        df.locale = Locale(identifier: "zh_TW")

        let shortDf = DateFormatter()
        shortDf.dateFormat = "M/d"
        shortDf.locale = Locale(identifier: "zh_TW")

        // 組裝資料段（contextData）
        var contextData = """
        ## 使用者基本資料
        - 年齡：\(age.map { "\($0)歲" } ?? "未提供")
        - 模式：\(fertilityMode.displayName)

        ## 經期歷史數據
        """

        if cycleHistory.isEmpty {
            contextData += "\n尚無足夠的經期記錄。\n"
        } else {
            for entry in cycleHistory {
                let startStr = df.string(from: entry.startDate)
                let endStr = entry.endDate.map { df.string(from: $0) } ?? "進行中"
                let daysStr = entry.periodDays.map { "\($0)天" } ?? "--"
                let cycleStr = entry.cycleLength.map { "\($0)天" } ?? "--"
                contextData += "\n- \(startStr) ~ \(endStr)（經期 \(daysStr)，週期 \(cycleStr)）"
            }
            contextData += "\n"
        }

        contextData += """

        ## 演算法預測結果
        - 平均週期長度：\(avgCycleLength.map { "\(String(format: "%.1f", $0))天" } ?? "--")
        - 平均經期天數：\(avgPeriodLength.map { "\(String(format: "%.1f", $0))天" } ?? "--")
        - 黃體期估算：\(lutealDays.map { "\($0)天" } ?? "--")
        - 週期規律性（標準差）：\(regularity.map { "\(String(format: "%.1f", $0))天" } ?? "資料不足")
        - 目前週期階段：\(currentPhase?.displayName ?? "--")
        - 目前週期第：\(dayInCycle.map { "\($0)天" } ?? "--")
        - 預測下次經期：\(nextPeriodDate.map { df.string(from: $0) } ?? "--")
        - 預測排卵窗口：\(ovulationWindow.map { "\(shortDf.string(from: $0.start)) ~ \(shortDf.string(from: $0.end))" } ?? "--")
        - 排卵高峰日：\(peakDate.map { shortDf.string(from: $0) } ?? "--")
        """

        contextData += "\n\n## 近期症狀記錄\n"
        if recentSymptoms.isEmpty {
            contextData += "無近期症狀記錄。\n"
        } else {
            for entry in recentSymptoms {
                let dateStr = shortDf.string(from: entry.date)
                let symptomsStr = entry.symptoms.map(\.displayName).joined(separator: "、")
                var line = "- \(dateStr)：\(symptomsStr.isEmpty ? "無症狀" : symptomsStr)"
                if let bbt = entry.bbt {
                    line += "（BBT: \(String(format: "%.2f", bbt))°C）"
                }
                if let mucus = entry.mucus {
                    line += "（黏液: \(mucus.displayName)）"
                }
                contextData += line + "\n"
            }
        }

        contextData += "\n## 相關健康數據\n"
        contextData += "- 近7天平均睡眠：\(sleepAvgHours.map { "\(String(format: "%.1f", $0))小時" } ?? "無資料")\n"
        contextData += "- 近7天平均運動：\(exerciseAvgMinutes.map { "\(String(format: "%.0f", $0))分鐘" } ?? "無資料")\n"

        contextData += "\n## 異常偵測\n"
        if anomalies.isEmpty {
            contextData += "未偵測到異常。\n"
        } else {
            for anomaly in anomalies {
                contextData += "- ⚠️ \(anomaly.description)\n"
            }
        }

        let template = PromptManager.shared.template(for: .cycleAnalysis)
        return PromptManager.shared.render(template, with: ["contextData": contextData])
    }

    // MARK: - LLM Prediction Prompt

    /// 產出要求 LLM 回傳週期預測 JSON 的 prompt
    static func buildPredictionPrompt(
        age: Int?,
        cycleHistory: [CycleHistoryEntry],
        recentSymptoms: [(date: Date, symptoms: [CycleSymptom], bbt: Double?, mucus: CervicalMucusType?)]
    ) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy/M/d"
        df.locale = Locale(identifier: "zh_TW")

        let shortDf = DateFormatter()
        shortDf.dateFormat = "M/d"
        shortDf.locale = Locale(identifier: "zh_TW")

        var contextData = """
        ## 使用者資料
        - 年齡：\(age.map { "\($0)歲" } ?? "未提供")

        ## 經期歷史
        """

        if cycleHistory.isEmpty {
            contextData += "\n尚無經期記錄。\n"
        } else {
            for entry in cycleHistory {
                let startStr = df.string(from: entry.startDate)
                let endStr = entry.endDate.map { df.string(from: $0) } ?? "進行中"
                let daysStr = entry.periodDays.map { "\($0)天" } ?? "--"
                let cycleStr = entry.cycleLength.map { "\($0)天" } ?? "--"
                contextData += "\n- \(startStr) ~ \(endStr)（經期 \(daysStr)，週期 \(cycleStr)）"
            }
            contextData += "\n"
        }

        if !recentSymptoms.isEmpty {
            contextData += "\n## 近期症狀\n"
            for entry in recentSymptoms {
                let dateStr = shortDf.string(from: entry.date)
                let symptomsStr = entry.symptoms.map(\.displayName).joined(separator: "、")
                var line = "- \(dateStr)：\(symptomsStr.isEmpty ? "無症狀" : symptomsStr)"
                if let bbt = entry.bbt {
                    line += "（BBT: \(String(format: "%.2f", bbt))°C）"
                }
                if let mucus = entry.mucus {
                    line += "（黏液: \(mucus.displayName)）"
                }
                contextData += line + "\n"
            }
        }

        let template = PromptManager.shared.template(for: .cyclePrediction)
        return PromptManager.shared.render(template, with: ["contextData": contextData])
    }

    // MARK: - Shared Cycle Data Section for Other Prompts

    /// 產出經期追蹤摘要字串，供健康建議、餐點推薦、週報等 prompt 嵌入
    static func buildCycleDataSummary(cycleService: MenstrualCycleService) -> String? {
        guard MenstrualCycleSettings.isEnabled else { return nil }

        let df = DateFormatter()
        df.dateFormat = "M/d"
        df.locale = Locale(identifier: "zh_TW")

        var section = "## 經期追蹤資料\n"

        if let phase = cycleService.currentPhase {
            section += "- 目前週期階段：\(phase.displayName)\n"
        }
        if let day = cycleService.dayInCycle {
            section += "- 週期第 \(day) 天\n"
        }
        if let avgCycle = cycleService.averageCycleLength {
            section += "- 平均週期長度：\(Int(avgCycle.rounded())) 天\n"
        }
        if let avgPeriod = cycleService.averagePeriodLength {
            section += "- 平均經期天數：\(Int(avgPeriod.rounded())) 天\n"
        }
        if let nextPeriod = cycleService.predictedNextPeriod {
            section += "- 預測下次經期：\(df.string(from: nextPeriod))\n"
        }
        if let window = cycleService.ovulationWindow {
            section += "- 預測排卵窗口：\(df.string(from: window.start)) ~ \(df.string(from: window.end))\n"
        }
        if let age = cycleService.userAge {
            section += "- 年齡：\(age) 歲\n"
        }

        section += "- 模式：\(MenstrualCycleSettings.fertilityMode.displayName)\n"
        section += "- 預測來源：\(cycleService.predictionSource)\n"

        if !cycleService.anomalies.isEmpty {
            section += "- 異常警示：\n"
            for anomaly in cycleService.anomalies {
                section += "  - \(anomaly.description)\n"
            }
        }

        return section
    }

    // MARK: - Hardcoded Fallbacks

    /// Hardcoded fallback for cycleAnalysis
    static let fallbackAnalysisPrompt = """
        你是一位專業的婦科健康 AI 顧問，擅長分析經期數據並提供個人化建議。請根據以下完整數據進行深度分析。

        {{contextData}}

        ## 請進行以下分析

        ### 1. 預測校正
        根據以上所有數據，你認為演算法的預測是否合理？如果有調整建議，請說明：
        - 下次經期可能提前/延後幾天？原因？
        - 排卵窗口是否需要調整？
        - 週期長度趨勢是變長還是變短？

        ### 2. 週期健康評估
        - 週期規律性評分（1-10）
        - 目前週期階段的身體變化解讀
        - 與同齡女性的比較參考

        ### 3. 當前階段個人化建議
        根據目前所處的階段：
        - 飲食建議（該吃什麼、避免什麼）
        - 運動建議（適合的運動強度和類型）
        - 睡眠與壓力管理
        - 營養補充建議

        ### 4. 症狀分析
        - 症狀是否與週期階段一致？
        - 緩解方法
        - 需要注意的警訊

        ### 5. 備孕指導（若為備孕模式）
        - 最佳受孕時機與建議行房頻率
        - 營養準備（葉酸、鐵質、維他命D等）
        - 生活習慣調整建議

        ### 6. 下個月展望
        - 預計的重要日期提醒
        - 提前準備建議

        ## 輸出要求
        - 必須以**繁體中文**回覆
        - 使用 Markdown 格式，分段清晰
        - 語氣溫暖、專業、不造成恐慌
        - 建議要具體可執行
        - 末尾加上免責聲明：此分析僅供參考，如有健康疑慮請諮詢專業醫師
        """

    /// Hardcoded fallback for cyclePrediction
    static let fallbackPredictionPrompt = """
        你是經期週期預測專家。根據以下歷史數據，預測使用者的週期參數。

        {{contextData}}

        ## 回傳要求
        只回傳以下 JSON 格式，不要包含其他文字：
        {
          "predictedCycleLength": <預測平均週期長度，數字，單位天>,
          "predictedPeriodDays": <預測平均經期天數，數字，單位天>,
          "predictedLutealPhase": <預測黃體期天數，整數，單位天>,
          "confidence": <信心度 0.0-1.0>,
          "reasoning": "<簡短說明預測依據>"
        }

        注意：
        - predictedCycleLength 通常在 21-35 天之間
        - predictedPeriodDays 通常在 3-7 天之間
        - predictedLutealPhase 通常在 12-16 天之間
        - 根據歷史趨勢、年齡、症狀綜合判斷
        - 如果數據不足，使用合理的預設值並降低 confidence
        """

    /// 經期歷史條目
    struct CycleHistoryEntry {
        let startDate: Date
        let endDate: Date?
        let periodDays: Int?
        let cycleLength: Int?  // 與下一次經期的間距
    }
}
