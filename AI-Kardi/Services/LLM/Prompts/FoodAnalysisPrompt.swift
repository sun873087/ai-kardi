import Foundation

// MARK: - Codable Structs

struct FoodAnalysisResult: Codable {
    let isFood: Bool?
    let notFoodMessage: String?
    let foods: [FoodItem]?
    let totalCalories: Int?
    let nutritionSummary: NutritionSummary?
    let suggestions: [String]?
    let mealAssessment: String?

    var safeIsFood: Bool { isFood ?? true }
    var safeFoods: [FoodItem] { foods ?? [] }
    var safeTotalCalories: Int { totalCalories ?? 0 }
    var safeSuggestions: [String] { suggestions ?? [] }
    var safeMealAssessment: String { mealAssessment ?? "" }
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
        PromptManager.shared.template(for: .foodAnalysis)
    }

    /// Hardcoded fallback（當 Bundle .txt 也不可用時）
    static let fallbackPrompt = """
        你是一位專業的營養師與食物辨識專家。請仔細分析使用者提供的照片。

        ## 第一步：判斷是否為可食用/可飲用的東西

        **首先判斷照片中是否包含任何可以吃或喝的東西。**

        以下都算「食物」，應該進行營養分析：
        - 料理、餐點、小吃、零食、水果、蔬菜
        - **包裝飲料**（奶茶、果汁、可樂、咖啡、啤酒、牛奶等）
        - **包裝食品**（餅乾、泡麵、巧克力、保健食品等）
        - 甜點、冰品、糖果
        - 任何有營養標示的可食用商品

        以下**不是**食物：
        - 日用品（護手霜、洗髮精、清潔劑等）
        - 電子產品、文具、衣物
        - 風景、人物、動物
        - 其他非食用物品

        如果照片中**完全沒有任何可食用/可飲用的東西**，請回傳：
          `{"isFood": false, "notFoodMessage": "照片中未偵測到食物或飲料，這看起來是[物品描述]。請拍攝食物或飲料照片以進行營養分析。"}`

        如果有包裝食品/飲料，請盡量從包裝上的營養標示來估算熱量和營養素，會更準確。

        ## 第二步：營養分析（僅在 isFood 為 true 時）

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

        非食物時：
        {
          "isFood": false,
          "notFoodMessage": "描述照片內容並提示使用者拍攝食物"
        }

        食物時：
        {
          "isFood": true,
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
            "建議增加蔬菜攝取量以補充膳食纖維"
          ],
          "mealAssessment": "整體評價"
        }
        """
}
