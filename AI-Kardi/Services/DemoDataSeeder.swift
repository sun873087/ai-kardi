import SwiftData
import Foundation
import SwiftUI
import UIKit

/// 產生假資料供 App Store 截圖使用
enum DemoDataSeeder {

    private static let seededKey = "demoDataSeeded"

    static var isSeeded: Bool {
        UserDefaults.standard.bool(forKey: seededKey)
    }

    static func seed(in context: ModelContext) {
        seedHealthReports(in: context)
        seedFoodRecords(in: context)
        seedWeeklyReports(in: context)
        seedMenstrualCycleData(in: context)
        try? context.save()
        UserDefaults.standard.set(true, forKey: seededKey)
    }

    static func clearAll(in context: ModelContext) {
        try? context.delete(model: HealthItem.self)
        try? context.delete(model: HealthReport.self)
        try? context.delete(model: FoodRecord.self)
        try? context.delete(model: WeeklyReport.self)
        try? context.delete(model: PeriodDayLog.self)
        try? context.delete(model: PeriodRecord.self)
        try? context.delete(model: DailySymptomLog.self)
        try? context.delete(model: AIAnalysisRecord.self)
        try? context.save()
        UserDefaults.standard.set(false, forKey: seededKey)
    }

    // MARK: - Health Reports

    private static func seedHealthReports(in context: ModelContext) {
        let cal = Calendar.current

        // --- 2025 年報告 ---
        let date2025 = cal.date(from: DateComponents(year: 2025, month: 3, day: 5))!
        let report2025 = HealthReport(
            reportDate: date2025,
            year: 2025,
            hospitalName: "臺大醫院",
            sourceType: .photo,
            notes: "年度健檢"
        )
        context.insert(report2025)

        let items2025: [(String, String, HealthItemCategory, Double, String, String, String, HealthItemStatus, Int)] = [
            ("白血球", "WBC", .bloodRoutine, 6.8, "6.8", "10³/μL", "4.0-11.0", .normal, 1),
            ("紅血球", "RBC", .bloodRoutine, 4.85, "4.85", "10⁶/μL", "4.0-5.5", .normal, 2),
            ("血紅素", "Hemoglobin", .bloodRoutine, 14.2, "14.2", "g/dL", "12.0-16.0", .normal, 3),
            ("血小板", "Platelet", .bloodRoutine, 245, "245", "10³/μL", "150-400", .normal, 4),
            ("AST", "AST (GOT)", .liverFunction, 24, "24", "U/L", "0-40", .normal, 5),
            ("ALT", "ALT (GPT)", .liverFunction, 18, "18", "U/L", "0-41", .normal, 6),
            ("肌酐酸", "Creatinine", .kidneyFunction, 0.9, "0.9", "mg/dL", "0.6-1.2", .normal, 7),
            ("空腹血糖", "Fasting Glucose", .bloodSugar, 92, "92", "mg/dL", "70-100", .normal, 8),
            ("總膽固醇", "Total Cholesterol", .bloodLipid, 198, "198", "mg/dL", "<200", .normal, 9),
            ("三酸甘油酯", "Triglycerides", .bloodLipid, 142, "142", "mg/dL", "<150", .normal, 10),
            ("高密度膽固醇", "HDL-C", .bloodLipid, 55, "55", "mg/dL", ">40", .normal, 11),
            ("低密度膽固醇", "LDL-C", .bloodLipid, 118, "118", "mg/dL", "<130", .normal, 12),
            ("TSH", "TSH", .thyroid, 2.1, "2.1", "μIU/mL", "0.4-4.0", .normal, 13),
            ("尿酸", "Uric Acid", .metabolic, 6.8, "6.8", "mg/dL", "2.5-7.0", .normal, 14),
            ("糖化血色素", "HbA1c", .bloodSugar, 5.4, "5.4", "%", "4.0-5.6", .normal, 15),
        ]

        for item in items2025 {
            let healthItem = HealthItem(
                itemName: item.0, itemNameEN: item.1, category: item.2,
                value: item.3, valueString: item.4, unit: item.5,
                referenceRange: item.6, status: item.7, sortOrder: item.8,
                report: report2025
            )
            context.insert(healthItem)
        }

        // --- 2024 年報告 ---
        let date2024 = cal.date(from: DateComponents(year: 2024, month: 4, day: 12))!
        let report2024 = HealthReport(
            reportDate: date2024,
            year: 2024,
            hospitalName: "長庚醫院",
            sourceType: .pdf,
            notes: "員工健檢"
        )
        context.insert(report2024)

        let items2024: [(String, String, HealthItemCategory, Double, String, String, String, HealthItemStatus, Int)] = [
            ("白血球", "WBC", .bloodRoutine, 7.2, "7.2", "10³/μL", "4.0-11.0", .normal, 1),
            ("紅血球", "RBC", .bloodRoutine, 4.72, "4.72", "10⁶/μL", "4.0-5.5", .normal, 2),
            ("血紅素", "Hemoglobin", .bloodRoutine, 13.8, "13.8", "g/dL", "12.0-16.0", .normal, 3),
            ("AST", "AST (GOT)", .liverFunction, 22, "22", "U/L", "0-40", .normal, 4),
            ("ALT", "ALT (GPT)", .liverFunction, 45, "45", "U/L", "0-41", .abnormalHigh, 5),
            ("空腹血糖", "Fasting Glucose", .bloodSugar, 105, "105", "mg/dL", "70-100", .abnormalHigh, 6),
            ("總膽固醇", "Total Cholesterol", .bloodLipid, 215, "215", "mg/dL", "<200", .abnormalHigh, 7),
            ("三酸甘油酯", "Triglycerides", .bloodLipid, 168, "168", "mg/dL", "<150", .abnormalHigh, 8),
            ("高密度膽固醇", "HDL-C", .bloodLipid, 48, "48", "mg/dL", ">40", .normal, 9),
            ("低密度膽固醇", "LDL-C", .bloodLipid, 138, "138", "mg/dL", "<130", .abnormalHigh, 10),
            ("肌酐酸", "Creatinine", .kidneyFunction, 0.85, "0.85", "mg/dL", "0.6-1.2", .normal, 11),
            ("尿酸", "Uric Acid", .metabolic, 7.5, "7.5", "mg/dL", "2.5-7.0", .abnormalHigh, 12),
        ]

        for item in items2024 {
            let healthItem = HealthItem(
                itemName: item.0, itemNameEN: item.1, category: item.2,
                value: item.3, valueString: item.4, unit: item.5,
                referenceRange: item.6, status: item.7, sortOrder: item.8,
                report: report2024
            )
            context.insert(healthItem)
        }

        // --- 2023 年報告 ---
        let date2023 = cal.date(from: DateComponents(year: 2023, month: 5, day: 20))!
        let report2023 = HealthReport(
            reportDate: date2023,
            year: 2023,
            hospitalName: "馬偕醫院",
            sourceType: .photo,
            notes: "自費健檢"
        )
        context.insert(report2023)

        let items2023: [(String, String, HealthItemCategory, Double, String, String, String, HealthItemStatus, Int)] = [
            ("白血球", "WBC", .bloodRoutine, 6.5, "6.5", "10³/μL", "4.0-11.0", .normal, 1),
            ("血紅素", "Hemoglobin", .bloodRoutine, 14.0, "14.0", "g/dL", "12.0-16.0", .normal, 2),
            ("AST", "AST (GOT)", .liverFunction, 20, "20", "U/L", "0-40", .normal, 3),
            ("ALT", "ALT (GPT)", .liverFunction, 38, "38", "U/L", "0-41", .normal, 4),
            ("空腹血糖", "Fasting Glucose", .bloodSugar, 96, "96", "mg/dL", "70-100", .normal, 5),
            ("總膽固醇", "Total Cholesterol", .bloodLipid, 205, "205", "mg/dL", "<200", .abnormalHigh, 6),
            ("三酸甘油酯", "Triglycerides", .bloodLipid, 155, "155", "mg/dL", "<150", .abnormalHigh, 7),
        ]

        for item in items2023 {
            let healthItem = HealthItem(
                itemName: item.0, itemNameEN: item.1, category: item.2,
                value: item.3, valueString: item.4, unit: item.5,
                referenceRange: item.6, status: item.7, sortOrder: item.8,
                report: report2023
            )
            context.insert(healthItem)
        }
    }

    // MARK: - Food Records

    private static func seedFoodRecords(in context: ModelContext) {
        let cal = Calendar.current
        let today = Date()

        // 今日早餐
        let breakfast = makeFoodRecord(
            emojis: "🥚🥬🍞🥛",
            backgroundColor: UIColor(red: 1.0, green: 0.96, blue: 0.88, alpha: 1),
            analysisResult: "🥚 荷包蛋 × 1\n🥬 燙青菜\n🍞 全麥吐司 × 2\n🥛 豆漿 300mL",
            calories: 420,
            foods: [
                FoodItem(name: "荷包蛋", estimatedWeight: "60g", calories: 90, protein: 6.3, carbohydrates: 0.6, fat: 6.8, fiber: 0),
                FoodItem(name: "燙青菜", estimatedWeight: "100g", calories: 25, protein: 2.0, carbohydrates: 4.0, fat: 0.3, fiber: 2.5),
                FoodItem(name: "全麥吐司", estimatedWeight: "60g", calories: 160, protein: 6.0, carbohydrates: 28.0, fat: 2.5, fiber: 3.0),
                FoodItem(name: "無糖豆漿", estimatedWeight: "300mL", calories: 145, protein: 12.0, carbohydrates: 6.0, fat: 7.0, fiber: 0),
            ],
            suggestions: ["營養均衡的早餐組合", "蛋白質來源充足", "可增加水果攝取"],
            mealAssessment: "健康均衡的早餐，蛋白質與碳水比例良好。",
            createdAt: cal.date(bySettingHour: 8, minute: 15, second: 0, of: today)!
        )
        context.insert(breakfast)

        // 今日午餐
        let lunch = makeFoodRecord(
            emojis: "🍚🍗🥦🍲",
            backgroundColor: UIColor(red: 0.95, green: 0.95, blue: 0.88, alpha: 1),
            analysisResult: "🍚 白飯\n🍗 香煎雞腿排\n🥦 炒花椰菜\n🍲 味噌湯",
            calories: 680,
            foods: [
                FoodItem(name: "白飯", estimatedWeight: "200g", calories: 260, protein: 4.8, carbohydrates: 56.0, fat: 0.6, fiber: 0.6),
                FoodItem(name: "香煎雞腿排", estimatedWeight: "150g", calories: 280, protein: 26.0, carbohydrates: 2.0, fat: 18.0, fiber: 0),
                FoodItem(name: "炒花椰菜", estimatedWeight: "120g", calories: 85, protein: 3.5, carbohydrates: 8.0, fat: 4.5, fiber: 3.2),
                FoodItem(name: "味噌湯", estimatedWeight: "200mL", calories: 55, protein: 3.2, carbohydrates: 5.5, fat: 2.0, fiber: 0.8),
            ],
            suggestions: ["蛋白質攝取充足", "建議減少油炸烹調", "可增加深色蔬菜攝取"],
            mealAssessment: "熱量適中的午餐，蛋白質豐富但油脂偏高。",
            createdAt: cal.date(bySettingHour: 12, minute: 30, second: 0, of: today)!
        )
        context.insert(lunch)

        // 昨天晚餐
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        let dinner = makeFoodRecord(
            emojis: "🐟🥗🍠",
            backgroundColor: UIColor(red: 0.92, green: 0.95, blue: 0.98, alpha: 1),
            analysisResult: "🐟 烤鮭魚\n🥗 凱薩沙拉\n🍠 烤地瓜",
            calories: 520,
            foods: [
                FoodItem(name: "烤鮭魚", estimatedWeight: "130g", calories: 260, protein: 25.0, carbohydrates: 0, fat: 16.0, fiber: 0),
                FoodItem(name: "凱薩沙拉", estimatedWeight: "150g", calories: 120, protein: 4.0, carbohydrates: 8.0, fat: 8.0, fiber: 2.0),
                FoodItem(name: "烤地瓜", estimatedWeight: "150g", calories: 140, protein: 2.0, carbohydrates: 32.0, fat: 0.2, fiber: 3.8),
            ],
            suggestions: ["Omega-3 攝取優良", "整體營養均衡", "纖維攝取充足"],
            mealAssessment: "優質的晚餐選擇，富含 Omega-3 脂肪酸。",
            createdAt: cal.date(bySettingHour: 18, minute: 45, second: 0, of: yesterday)!
        )
        context.insert(dinner)
    }

    private static func makeFoodRecord(
        emojis: String = "",
        backgroundColor: UIColor = .systemGray6,
        analysisResult: String,
        calories: Int,
        foods: [FoodItem],
        suggestions: [String],
        mealAssessment: String,
        createdAt: Date
    ) -> FoodRecord {
        let nutrition = NutritionSummary(
            totalProtein: foods.reduce(0) { $0 + $1.protein },
            totalCarbohydrates: foods.reduce(0) { $0 + $1.carbohydrates },
            totalFat: foods.reduce(0) { $0 + $1.fat },
            totalFiber: foods.reduce(0) { $0 + $1.fiber },
            proteinPercentage: 30,
            carbohydratesPercentage: 50,
            fatPercentage: 20
        )

        let result = FoodAnalysisResult(
            isFood: true,
            notFoodMessage: nil,
            foods: foods,
            totalCalories: calories,
            nutritionSummary: nutrition,
            suggestions: suggestions,
            mealAssessment: mealAssessment
        )

        let jsonData = try? JSONEncoder().encode(result)
        let imageData = generateFoodImage(emojis: emojis, background: backgroundColor)

        return FoodRecord(
            imageData: imageData,
            analysisResult: analysisResult,
            estimatedCalories: Double(calories),
            suggestions: suggestions.joined(separator: "\n"),
            analysisJSON: jsonData,
            createdAt: createdAt
        )
    }

    // MARK: - Weekly Reports

    private static func seedWeeklyReports(in context: ModelContext) {
        let cal = Calendar.current
        let today = Date()

        // 本週週報
        let thisWeekStart = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: today))!
        let thisWeekEnd = cal.date(byAdding: .day, value: 6, to: thisWeekStart)!

        let report1 = WeeklyReport(
            weekStartDate: thisWeekStart,
            weekEndDate: thisWeekEnd,
            content: """
            ## 📊 本週健康摘要

            ### 🏃 活動與運動
            - 平均每日步數：**8,456 步**（較上週 +12%）
            - 活動能量消耗：平均 **385 大卡/天**
            - 運動時間：平均 **42 分鐘/天**
            - 站立時數：平均 **10 小時/天** ✅

            ### 😴 睡眠品質
            - 平均睡眠時長：**7.2 小時**
            - 睡眠品質整體良好，週三有一次較晚入睡（00:30）

            ### 🍽️ 飲食紀錄
            - 本週記錄 **12 餐**
            - 平均每日攝取：**1,820 大卡**（目標 2,000）
            - 蛋白質攝取充足，纖維略低

            ### ❤️ 心血管
            - 靜息心率：**62 bpm**（健康範圍）
            - 血氧：平均 **98%**
            - 心率變異性：**45 ms**

            ### 📋 健檢追蹤
            根據最近一次健檢（2025/3/5 臺大醫院），所有指標均在正常範圍內。與 2024 年相比，ALT 和血糖已恢復正常，膽固醇改善明顯。

            ### 💡 建議
            1. 持續目前的運動習慣，步數表現良好
            2. 建議增加每日纖維攝取（目標 25g）
            3. 週三晚睡影響隔日精神，建議維持固定就寢時間
            """,
            provider: "Claude",
            createdAt: today
        )
        context.insert(report1)

        // 上週週報
        let lastWeekStart = cal.date(byAdding: .day, value: -7, to: thisWeekStart)!
        let lastWeekEnd = cal.date(byAdding: .day, value: -1, to: thisWeekStart)!

        let report2 = WeeklyReport(
            weekStartDate: lastWeekStart,
            weekEndDate: lastWeekEnd,
            content: """
            ## 📊 上週健康摘要

            ### 🏃 活動與運動
            - 平均每日步數：**7,543 步**
            - 活動能量消耗：平均 **342 大卡/天**
            - 運動時間：平均 **35 分鐘/天**

            ### 😴 睡眠品質
            - 平均睡眠時長：**6.8 小時**（略低於建議值）

            ### 🍽️ 飲食紀錄
            - 本週記錄 **10 餐**
            - 平均每日攝取：**1,950 大卡**

            ### 💡 建議
            1. 睡眠時長偏低，建議提早 30 分鐘就寢
            2. 步數可再提升，目標 8,000 步以上
            """,
            provider: "Claude",
            createdAt: lastWeekEnd
        )
        context.insert(report2)
    }

    // MARK: - Menstrual Cycle

    private static func seedMenstrualCycleData(in context: ModelContext) {
        let cal = Calendar.current
        let today = Date()

        // 上上次經期（2 個月前）
        let period2Start = cal.date(byAdding: .day, value: -56, to: today)!
        let period2 = PeriodRecord(
            startDate: period2Start,
            endDate: cal.date(byAdding: .day, value: 5, to: period2Start)!
        )
        context.insert(period2)

        let flows2: [FlowIntensity] = [.light, .medium, .heavy, .medium, .light, .spotting]
        for (i, flow) in flows2.enumerated() {
            let log = PeriodDayLog(
                date: cal.date(byAdding: .day, value: i, to: period2Start)!,
                flowIntensity: flow,
                periodRecord: period2
            )
            context.insert(log)
        }

        // 上次經期（1 個月前）
        let period1Start = cal.date(byAdding: .day, value: -28, to: today)!
        let period1 = PeriodRecord(
            startDate: period1Start,
            endDate: cal.date(byAdding: .day, value: 4, to: period1Start)!
        )
        context.insert(period1)

        let flows1: [FlowIntensity] = [.light, .heavy, .heavy, .medium, .spotting]
        for (i, flow) in flows1.enumerated() {
            let log = PeriodDayLog(
                date: cal.date(byAdding: .day, value: i, to: period1Start)!,
                flowIntensity: flow,
                periodRecord: period1
            )
            context.insert(log)
        }

        // 症狀記錄
        let symptomDates: [(Int, [CycleSymptom], CervicalMucusType?)] = [
            (-28, [.cramps, .fatigue], .dry),
            (-27, [.cramps, .moodSwings, .backPain], .dry),
            (-26, [.fatigue], .sticky),
            (-14, [.bloating], .eggWhite),
            (-13, [], .eggWhite),
            (-3, [.breastTenderness, .moodSwings], .creamy),
            (-2, [.bloating, .fatigue], .sticky),
            (-1, [.cramps], .dry),
        ]

        for (dayOffset, symptoms, mucus) in symptomDates {
            let symptomLog = DailySymptomLog(
                date: cal.date(byAdding: .day, value: dayOffset, to: today)!,
                symptoms: symptoms,
                cervicalMucus: mucus,
                basalBodyTemperature: 36.2 + Double.random(in: 0...0.8)
            )
            context.insert(symptomLog)
        }

        // 啟用經期追蹤
        UserDefaults.standard.set(true, forKey: "menstrualCycle_isEnabled")
        UserDefaults.standard.set(28, forKey: "menstrualCycle_cycleLength")
        UserDefaults.standard.set(5, forKey: "menstrualCycle_periodLength")
        UserDefaults.standard.set(14, forKey: "menstrualCycle_lutealPhaseLength")
    }

    // MARK: - Image Generation

    private static func generateFoodImage(emojis: String, background: UIColor) -> Data? {
        let size = CGSize(width: 400, height: 400)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            // 背景
            background.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            // 把 emoji 排成 2x2 格子
            let emojiArray = Array(emojis)
            let fontSize: CGFloat = 80
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize)
            ]

            for (i, emoji) in emojiArray.prefix(4).enumerated() {
                let col = CGFloat(i % 2)
                let row = CGFloat(i / 2)
                let x = 60 + col * 150
                let y = 80 + row * 150
                String(emoji).draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
            }
        }
        return image.jpegData(compressionQuality: 0.8)
    }
}
