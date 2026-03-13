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
        var section = "\n## Menstrual Cycle Tracking Data\n"

        if let phase {
            section += "- Current cycle phase: \(phase.displayName)\n"
        }

        section += "- Mode: \(fertilityMode.displayName)\n"

        if !recentSymptoms.isEmpty {
            let names = recentSymptoms.map(\.displayName).joined(separator: ", ")
            section += "- Recent symptoms: \(names)\n"
        }

        if let bbt {
            section += "- Basal body temperature: \(String(format: "%.2f", bbt))°C\n"
        }

        if let window = predictedOvulation {
            let formatter = DateFormatter()
            formatter.dateFormat = "M/d"
            formatter.locale = Locale(identifier: "zh_TW")
            section += "- Predicted ovulation window: \(formatter.string(from: window.start)) ~ \(formatter.string(from: window.end))\n"
        }

        if !anomalies.isEmpty {
            section += "- Anomaly alerts:\n"
            for anomaly in anomalies {
                section += "  - \(anomaly.description)\n"
            }
        }

        if fertilityMode == .tryingToConceive {
            section += "\n**Trying-to-conceive mode is active**: Pay special attention to ovulation window, conception timing, and nutritional supplements (e.g., folic acid).\n"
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

        // Build contextData
        var contextData = """
        ## User Profile
        - Age: \(age.map { "\($0)" } ?? "Not provided")
        - Mode: \(fertilityMode.displayName)

        ## Menstrual History
        """

        if cycleHistory.isEmpty {
            contextData += "\nInsufficient menstrual records.\n"
        } else {
            for entry in cycleHistory {
                let startStr = df.string(from: entry.startDate)
                let endStr = entry.endDate.map { df.string(from: $0) } ?? "Ongoing"
                let daysStr = entry.periodDays.map { "\($0) days" } ?? "--"
                let cycleStr = entry.cycleLength.map { "\($0) days" } ?? "--"
                contextData += "\n- \(startStr) ~ \(endStr) (period: \(daysStr), cycle: \(cycleStr))"
            }
            contextData += "\n"
        }

        contextData += """

        ## Algorithm Prediction Results
        - Average cycle length: \(avgCycleLength.map { "\(String(format: "%.1f", $0)) days" } ?? "--")
        - Average period duration: \(avgPeriodLength.map { "\(String(format: "%.1f", $0)) days" } ?? "--")
        - Estimated luteal phase: \(lutealDays.map { "\($0) days" } ?? "--")
        - Cycle regularity (std dev): \(regularity.map { "\(String(format: "%.1f", $0)) days" } ?? "Insufficient data")
        - Current cycle phase: \(currentPhase?.displayName ?? "--")
        - Current cycle day: \(dayInCycle.map { "\($0)" } ?? "--")
        - Predicted next period: \(nextPeriodDate.map { df.string(from: $0) } ?? "--")
        - Predicted ovulation window: \(ovulationWindow.map { "\(shortDf.string(from: $0.start)) ~ \(shortDf.string(from: $0.end))" } ?? "--")
        - Ovulation peak date: \(peakDate.map { shortDf.string(from: $0) } ?? "--")
        """

        contextData += "\n\n## Recent Symptom Records\n"
        if recentSymptoms.isEmpty {
            contextData += "No recent symptom records.\n"
        } else {
            for entry in recentSymptoms {
                let dateStr = shortDf.string(from: entry.date)
                let symptomsStr = entry.symptoms.map(\.displayName).joined(separator: ", ")
                var line = "- \(dateStr): \(symptomsStr.isEmpty ? "No symptoms" : symptomsStr)"
                if let bbt = entry.bbt {
                    line += " (BBT: \(String(format: "%.2f", bbt))°C)"
                }
                if let mucus = entry.mucus {
                    line += " (Mucus: \(mucus.displayName))"
                }
                contextData += line + "\n"
            }
        }

        contextData += "\n## Related Health Data\n"
        contextData += "- 7-day avg sleep: \(sleepAvgHours.map { "\(String(format: "%.1f", $0)) hours" } ?? "No data")\n"
        contextData += "- 7-day avg exercise: \(exerciseAvgMinutes.map { "\(String(format: "%.0f", $0)) min" } ?? "No data")\n"

        contextData += "\n## Anomaly Detection\n"
        if anomalies.isEmpty {
            contextData += "No anomalies detected.\n"
        } else {
            for anomaly in anomalies {
                contextData += "- \(anomaly.description)\n"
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
        ## User Profile
        - Age: \(age.map { "\($0)" } ?? "Not provided")

        ## Menstrual History
        """

        if cycleHistory.isEmpty {
            contextData += "\nNo menstrual records.\n"
        } else {
            for entry in cycleHistory {
                let startStr = df.string(from: entry.startDate)
                let endStr = entry.endDate.map { df.string(from: $0) } ?? "Ongoing"
                let daysStr = entry.periodDays.map { "\($0) days" } ?? "--"
                let cycleStr = entry.cycleLength.map { "\($0) days" } ?? "--"
                contextData += "\n- \(startStr) ~ \(endStr) (period: \(daysStr), cycle: \(cycleStr))"
            }
            contextData += "\n"
        }

        if !recentSymptoms.isEmpty {
            contextData += "\n## Recent Symptoms\n"
            for entry in recentSymptoms {
                let dateStr = shortDf.string(from: entry.date)
                let symptomsStr = entry.symptoms.map(\.displayName).joined(separator: ", ")
                var line = "- \(dateStr): \(symptomsStr.isEmpty ? "No symptoms" : symptomsStr)"
                if let bbt = entry.bbt {
                    line += " (BBT: \(String(format: "%.2f", bbt))°C)"
                }
                if let mucus = entry.mucus {
                    line += " (Mucus: \(mucus.displayName))"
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

        var section = "## Menstrual Cycle Tracking Data\n"

        if let phase = cycleService.currentPhase {
            section += "- Current cycle phase: \(phase.displayName)\n"
        }
        if let day = cycleService.dayInCycle {
            section += "- Cycle day: \(day)\n"
        }
        if let avgCycle = cycleService.averageCycleLength {
            section += "- Average cycle length: \(Int(avgCycle.rounded())) days\n"
        }
        if let avgPeriod = cycleService.averagePeriodLength {
            section += "- Average period duration: \(Int(avgPeriod.rounded())) days\n"
        }
        if let nextPeriod = cycleService.predictedNextPeriod {
            section += "- Predicted next period: \(df.string(from: nextPeriod))\n"
        }
        if let window = cycleService.ovulationWindow {
            section += "- Predicted ovulation window: \(df.string(from: window.start)) ~ \(df.string(from: window.end))\n"
        }
        if let age = cycleService.userAge {
            section += "- Age: \(age)\n"
        }

        section += "- Mode: \(MenstrualCycleSettings.fertilityMode.displayName)\n"
        section += "- Prediction source: \(cycleService.predictionSource)\n"

        if !cycleService.anomalies.isEmpty {
            section += "- Anomaly alerts:\n"
            for anomaly in cycleService.anomalies {
                section += "  - \(anomaly.description)\n"
            }
        }

        return section
    }

    // MARK: - Hardcoded Fallbacks

    /// Hardcoded fallback for cycleAnalysis
    static var fallbackAnalysisPrompt: String { """
        You are a professional gynecological health AI consultant, specializing in analyzing menstrual cycle data and providing personalized advice. Perform an in-depth analysis based on the following data.

        {{contextData}}

        ## Please Perform the Following Analysis

        ### 1. Prediction Calibration
        Based on all the data above, evaluate whether the algorithm's predictions are reasonable. If adjustments are needed, explain:
        - Could the next period arrive earlier/later by how many days? Why?
        - Does the ovulation window need adjustment?
        - Is the cycle length trending longer or shorter?

        ### 2. Cycle Health Assessment
        - Cycle regularity score (1-10)
        - Interpretation of body changes for the current cycle phase
        - Comparison reference with women of similar age

        ### 3. Personalized Recommendations for Current Phase
        Based on the current cycle phase:
        - Diet advice (what to eat, what to avoid)
        - Exercise advice (suitable intensity and types)
        - Sleep and stress management
        - Nutritional supplement recommendations

        ### 4. Symptom Analysis
        - Are symptoms consistent with the cycle phase?
        - Relief methods
        - Warning signs to watch for

        ### 5. Fertility Guidance (if in trying-to-conceive mode)
        - Optimal conception timing and recommended frequency
        - Nutritional preparation (folic acid, iron, vitamin D, etc.)
        - Lifestyle adjustment recommendations

        ### 6. Next Month Outlook
        - Upcoming important date reminders
        - Advance preparation suggestions

        ## Output Requirements
        - You MUST respond in **\(PromptManager.responseLanguage)**
        - Use Markdown formatting with clear sections
        - Tone should be warm, professional, and non-alarming
        - Recommendations should be specific and actionable
        - End with a disclaimer: This analysis is for reference only. Please consult a medical professional if you have health concerns.
        """ }

    /// Hardcoded fallback for cyclePrediction
    static var fallbackPredictionPrompt: String { """
        You are a menstrual cycle prediction expert. Based on the following historical data, predict the user's cycle parameters.

        {{contextData}}

        ## Response Requirements
        Return ONLY the following JSON format, with no additional text:
        {
          "predictedCycleLength": <predicted average cycle length, number, in days>,
          "predictedPeriodDays": <predicted average period duration, number, in days>,
          "predictedLutealPhase": <predicted luteal phase length, integer, in days>,
          "confidence": <confidence level 0.0-1.0>,
          "reasoning": "<brief explanation of prediction basis>"
        }

        Notes:
        - predictedCycleLength is typically between 21-35 days
        - predictedPeriodDays is typically between 3-7 days
        - predictedLutealPhase is typically between 12-16 days
        - Base predictions on historical trends, age, and symptoms
        - If data is insufficient, use reasonable defaults and lower the confidence
        - The "reasoning" field MUST be written in \(PromptManager.responseLanguage)
        """ }

    /// 經期歷史條目
    struct CycleHistoryEntry {
        let startDate: Date
        let endDate: Date?
        let periodDays: Int?
        let cycleLength: Int?  // 與下一次經期的間距
    }
}
