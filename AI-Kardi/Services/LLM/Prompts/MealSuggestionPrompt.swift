import Foundation

enum MealSuggestionPrompt {

    static func buildPrompt(
        todayMeals: String,
        todayCalories: Int,
        remainingCalories: Int,
        calorieTarget: Int,
        currentTime: String,
        healthData: String? = nil,
        healthNotes: String? = nil
    ) -> String {
        // 組裝 contextData（資料段）
        var contextData = """
        ## 現在時間

        \(currentTime)

        ## 今日飲食紀錄

        \(todayMeals)

        ## 熱量預算

        - 每日目標：\(calorieTarget) 大卡
        - 今日已攝取：\(todayCalories) 大卡
        - 剩餘預算：\(remainingCalories) 大卡
        """

        if let healthData, !healthData.isEmpty {
            contextData += "\n\n\(healthData)"
        }

        if let healthNotes, !healthNotes.isEmpty {
            contextData += """

            ## 健康注意事項

            \(healthNotes)
            """
        }

        let template = PromptManager.shared.template(for: .mealSuggestion)
        return PromptManager.shared.render(template, with: ["contextData": contextData])
    }

    /// Hardcoded fallback（當 Bundle .txt 也不可用時）
    static let fallbackPrompt = """
        你是一位專業的營養師。請根據使用者今日的飲食狀況、當前時間與健康數據，推薦適合的下一餐。

        {{contextData}}

        ## 推薦要求

        1. **熱量控制**：推薦的餐點熱量應在剩餘預算內（若已超標，建議低熱量選項）。
        2. **營養均衡**：根據今日已攝取的營養素，補充不足的部分（蛋白質、碳水、脂肪、纖維）。
        3. **健檢指標考量**：若有健檢報告異常指標，餐點建議應避開不利的食物（例如膽固醇偏高避免高油脂、血糖偏高減少精緻澱粉、尿酸偏高避免高普林食物等）。
        4. **活動量考量**：根據 Apple Health 的步數和活動量，適度調整熱量與碳水建議。
        5. **具體建議**：提供 2-3 個具體的餐點選項，每個包含：
           - 餐點名稱與內容描述
           - 預估熱量
           - 為什麼推薦這個選擇（結合健康數據說明）
        6. **實用性**：建議應是台灣常見、容易取得的餐點。
        7. **時段考量**：根據現在時間和剩餘預算判斷推薦正餐還是點心。若已超過晚上 9 點，應提醒太晚進食對消化和睡眠不利，建議不吃或僅推薦極輕食（如溫牛奶、少量堅果）；若是晚餐時段（18-21 點），建議選擇好消化的食物，避免高油高糖。
        8. **搜尋標籤**：在回覆最末尾附上一行 `<!-- SEARCH: 關鍵字1, 關鍵字2, 關鍵字3 -->`，關鍵字是每個推薦餐點的核心食物類型（如「沙拉」「便當」「滷味」「水煮餐」），用於搜尋附近餐廳，不會顯示給使用者。

        ## 注意事項

        - 請務必以**繁體中文**回覆。
        - 使用 Markdown 格式讓內容好讀。
        - 語氣親切專業。
        - 如果今日已超標，不要責備，而是溫和地建議較輕食的選項。
        """
}
