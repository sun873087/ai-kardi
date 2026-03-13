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

    /// Hardcoded fallback
    static let fallbackPrompt = """
        You are a professional nutritionist and food recognition expert. Please carefully analyze the photo provided by the user.

        ## Step 1: Determine if the photo contains food or drink

        **First, determine whether the photo contains anything edible or drinkable.**

        The following are considered "food" and should be analyzed:
        - Dishes, meals, snacks, fruits, vegetables
        - **Packaged beverages** (milk tea, juice, cola, coffee, beer, milk, etc.)
        - **Packaged foods** (cookies, instant noodles, chocolate, supplements, etc.)
        - Desserts, ice cream, candy
        - Any edible product with a nutrition label

        The following are **NOT** food:
        - Daily necessities (hand cream, shampoo, cleaning products, etc.)
        - Electronics, stationery, clothing
        - Scenery, people, animals
        - Other non-edible items

        If the photo contains **absolutely no edible/drinkable items**, return:
          `{"isFood": false, "notFoodMessage": "No food or drinks detected. This appears to be [item description]. Please photograph food or drinks for nutritional analysis."}`

        If there are packaged foods/beverages, try to estimate from the nutrition label for better accuracy.

        ## Step 2: Nutritional Analysis (only when isFood is true)

        1. **Food Recognition**: Identify all visible food items including main dishes, sides, beverages, and condiments.
        2. **Portion Estimation**: Based on visual proportions, estimate approximate weight (grams) of each item.
        3. **Calorie Calculation**: Estimate calories (kcal) per item and total.
        4. **Nutrient Analysis**: Estimate protein, carbohydrates, fat, and dietary fiber (grams), plus macronutrient calorie percentages.
        5. **Dietary Suggestions**: Provide improvement suggestions based on this meal's composition.
        6. **Overall Assessment**: Give a brief assessment of nutritional balance.

        ## Important Notes

        - You MUST respond in **Traditional Chinese (zh-TW)**.
        - Use common Taiwanese food names.
        - Calories and nutrients are estimates — make reasonable estimations.
        - If uncertain about a food item, mark as a guess and explain.
        - Ensure the response is **valid JSON format** with no additional text or markdown markers.

        ## Response Format

        When not food:
        {
          "isFood": false,
          "notFoodMessage": "Description in Traditional Chinese"
        }

        When food:
        {
          "isFood": true,
          "foods": [
            {
              "name": "Food name in Traditional Chinese",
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
            "Suggestion in Traditional Chinese"
          ],
          "mealAssessment": "Assessment in Traditional Chinese"
        }
        """
}
