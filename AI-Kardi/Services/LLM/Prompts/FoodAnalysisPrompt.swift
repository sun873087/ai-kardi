import Foundation

// MARK: - Codable Structs

struct FoodAnalysisResult: Codable {
    let foods: [FoodItem]
    let totalCalories: Int
    let nutritionSummary: NutritionSummary
    let suggestions: [String]
    let mealAssessment: String
}

struct FoodItem: Codable {
    let name: String
    let estimatedWeight: String
    let calories: Int
    let protein: Double
    let carbohydrates: Double
    let fat: Double
    let fiber: Double
}

struct NutritionSummary: Codable {
    let totalProtein: Double
    let totalCarbohydrates: Double
    let totalFat: Double
    let totalFiber: Double
    let proteinPercentage: Double
    let carbohydratesPercentage: Double
    let fatPercentage: Double
}

// MARK: - Prompt Template

enum FoodAnalysisPrompt {

    static func buildPrompt() -> String {
        """
        你是一位專業的營養師與食物辨識專家。請仔細分析使用者提供的食物照片，辨識其中的食物項目，並估算營養成分。

        ## 分析要求

        1. **食物辨識**：辨識照片中所有可見的食物項目，包含主食、配菜、飲料、調味料等。
        2. **份量估算**：根據照片中的視覺比例，估算每項食物的大約重量（克）。
        3. **熱量計算**：估算每項食物的熱量（大卡），以及總熱量。
        4. **營養素分析**：估算蛋白質、碳水化合物、脂肪、膳食纖維的含量（克），以及三大營養素的熱量占比（百分比）。
        5. **飲食建議**：根據這餐的營養組成，提供改善建議。
        6. **整體評價**：對這餐的營養均衡程度給予簡短評價。

        ## 注意事項

        - 請務必以**繁體中文**回覆。
        - 食物名稱請使用台灣常見的稱呼方式。
        - 熱量與營養素為估算值，請盡量合理估算。
        - 若無法確定某項食物，請標註為推測並說明。
        - 請確保回傳的是**合法的 JSON 格式**，不要包含任何額外文字或 markdown 標記。

        ## 回傳格式

        請嚴格按照以下 JSON 結構回傳：

        {
          "foods": [
            {
              "name": "食物名稱",
              "estimatedWeight": "150g",
              "calories": 250,
              "protein": 8.5,
              "carbohydrates": 40.0,
              "fat": 5.2,
              "fiber": 2.1
            }
          ],
          "totalCalories": 650,
          "nutritionSummary": {
            "totalProtein": 25.0,
            "totalCarbohydrates": 80.0,
            "totalFat": 15.0,
            "totalFiber": 5.5,
            "proteinPercentage": 20.0,
            "carbohydratesPercentage": 55.0,
            "fatPercentage": 25.0
          },
          "suggestions": [
            "建議增加蔬菜攝取量以補充膳食纖維",
            "蛋白質攝取略顯不足，建議搭配豆製品或瘦肉"
          ],
          "mealAssessment": "這餐碳水化合物比例偏高，建議適度增加蛋白質與蔬菜的比例以達到更均衡的營養攝取。"
        }
        """
    }
}
