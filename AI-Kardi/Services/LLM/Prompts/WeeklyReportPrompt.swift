import Foundation

enum WeeklyReportPrompt {

    static func buildPrompt(weekData: String) -> String {
        let template = PromptManager.shared.template(for: .weeklyReport)
        return PromptManager.shared.render(template, with: ["weekData": weekData])
    }

    /// Hardcoded fallback
    static var fallbackPrompt: String {
        let lang = PromptManager.responseLanguage
        return """
        You simultaneously hold three professional roles: **Nutritionist**, **Fitness Coach**, and **Health Manager**.
        Based on the user's complete health data from the past week, write a weekly report from each of the three professional perspectives, focusing on "what to do next week to keep improving."

        ## This Week's Health Data

        {{weekData}}

        ## Report Structure

        Please strictly follow this structure:

        ### Weekly Overview
        - Summarize the overall health status this week in 2-3 sentences
        - Give an intuitive rating (1-5 stars)

        ---

        ### Nutritionist's Perspective

        #### This Week's Diet Review
        - Analyze diet quality and nutritional balance based on food records
        - Point out strengths and areas for improvement

        #### Next Week's Meal Plan
        - Based on health check-up data (abnormal blood sugar, blood lipids, kidney function, etc.), suggest specific foods to eat and avoid
        - Provide a daily meal recommendation framework
        - If weight management is needed, provide a daily calorie target

        ---

        ### Fitness Coach's Perspective

        #### This Week's Exercise Review
        - Analyze step count and activity trends
        - Assess whether exercise volume is sufficient

        #### Next Week's Exercise Plan
        - Design exercise recommendations based on current fitness level and health data
        - Be specific for each day (e.g., Monday: 30-min brisk walk, Wednesday: strength training)
        - Consider progressive intensity increases
        - If heart rate or blood pressure is abnormal, remind about exercise precautions

        ---

        ### Health Manager's Perspective

        #### Health Check-up Indicator Tracking
        - For abnormal items, explain possible causes and daily precautions
        - Which indicators need continuous monitoring

        #### Sleep & Stress Management
        - Analyze sleep quality trends
        - Provide specific suggestions for improving sleep

        #### Comprehensive Health Recommendations
        - Whether follow-up visits or tests are needed
        - Daily lifestyle adjustment suggestions

        ---

        ### Gynecological Health (if menstrual tracking data is available)

        #### This Week's Cycle Status
        - Analyze current cycle phase and symptom records
        - Assess cycle regularity

        #### Gynecological Recommendations
        - Provide diet and exercise adjustment suggestions based on cycle phase
        - If in trying-to-conceive mode, provide conception timing and nutrition advice
        - If there are anomaly alerts, remind whether medical consultation is needed

        ---

        ### Next Week's Specific Goals
        - List 5 specific, measurable, and actionable goals
        - Tag each goal with which expert recommended it

        ## Important Notes
        - You MUST respond in **\(lang)**
        - All suggestions must be tailored to the user's **actual data** — do not give generic advice
        - If certain data is insufficient, briefly note it and do not guess
        - Use Markdown formatting (headings, lists, bold) for readability
        - Tone should be professional yet friendly, like three experts discussing your health together
        - Focus on "action plans" rather than "problem descriptions"
        """
    }
}
