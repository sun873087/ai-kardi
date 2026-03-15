import SwiftUI

struct AIInsightView: View {

    @State private var selectedTab: InsightTab = .weeklyReport

    private enum InsightTab: String, CaseIterable {
        case weeklyReport
        case aiChat

        var label: String {
            switch self {
            case .weeklyReport: String(localized: "週報")
            case .aiChat: String(localized: "AI 問答")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
                ForEach(InsightTab.allCases, id: \.self) { tab in
                    Text(tab.label).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 8)

            switch selectedTab {
            case .weeklyReport:
                WeeklyReportView()
            case .aiChat:
                AIChatView()
            }
        }
        .navigationTitle("AI 洞察")
    }
}

#Preview {
    NavigationStack {
        AIInsightView()
    }
    .modelContainer(for: [WeeklyReport.self, HealthReport.self, FoodRecord.self, ChatMessage.self], inMemory: true)
    .environment(LLMServiceManager())
    .environment(HealthKitService())
    .environment(MenstrualCycleService())
}
