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
        // Build contextData
        var contextData = """
        ## Current Time

        \(currentTime)

        ## Today's Diet Records

        \(todayMeals)

        ## Calorie Budget

        - Daily target: \(calorieTarget) kcal
        - Today's intake: \(todayCalories) kcal
        - Remaining budget: \(remainingCalories) kcal
        """

        if let healthData, !healthData.isEmpty {
            contextData += "\n\n\(healthData)"
        }

        if let healthNotes, !healthNotes.isEmpty {
            contextData += """

            ## Health Notes

            \(healthNotes)
            """
        }

        let template = PromptManager.shared.template(for: .mealSuggestion)
        return PromptManager.shared.render(template, with: ["contextData": contextData])
    }

    /// Hardcoded fallback
    static var fallbackPrompt: String {
        let lang = PromptManager.responseLanguage
        return """
        You are a professional nutritionist. Based on the user's dietary intake today, current time, and health data, recommend a suitable next meal.

        {{contextData}}

        ## Recommendation Requirements

        1. **Calorie Control**: Recommended meals should fit within the remaining calorie budget. If already exceeded, suggest low-calorie options.
        2. **Nutritional Balance**: Based on nutrients already consumed today, supplement deficiencies (protein, carbohydrates, fat, fiber).
        3. **Health Check-up Considerations**: If there are abnormal indicators from health reports, avoid detrimental foods (e.g., high-fat for high cholesterol, refined starches for high blood sugar, high-purine for high uric acid).
        4. **Activity Level**: Based on Apple Health step count and activity data, moderately adjust calorie and carbohydrate recommendations.
        5. **Specific Suggestions**: Provide 2-3 specific meal options, each including:
           - Meal name and content description
           - Estimated calories
           - Why this option is recommended (with reference to health data)
        6. **Practicality**: Suggestions should be common and easily accessible meals.
        7. **Time-of-Day Consideration**: Based on current time and remaining budget, determine whether to recommend a full meal or a snack. If past 9 PM, remind that late eating is detrimental — suggest not eating or only very light options. If dinner time (6-9 PM), suggest easily digestible foods.
        8. **Search Tags**: At the very end, append `<!-- SEARCH: keyword1, keyword2, keyword3 -->` with core food type keywords for searching nearby restaurants.

        ## Important Notes

        - You MUST respond in **\(lang)**.
        - Use Markdown formatting for readability.
        - Maintain a friendly and professional tone.
        - If the daily calorie target has been exceeded, do not scold — gently suggest lighter options.
        """
    }
}
