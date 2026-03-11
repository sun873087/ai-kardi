import SwiftUI

struct ContentView: View {

    @AppStorage("menstrualCycle_isEnabled") private var isCycleEnabled = false

    var body: some View {
        TabView {
            NavigationStack {
                HealthDashboardView()
            }
            .tabItem {
                Label("健康儀表板", systemImage: "heart.text.square")
            }

            NavigationStack {
                FoodAnalysisView()
            }
            .tabItem {
                Label("食物分析", systemImage: "fork.knife")
            }

            NavigationStack {
                WeeklyReportView()
            }
            .tabItem {
                Label("週報", systemImage: "doc.text.below.ecg")
            }

            NavigationStack {
                ReportListView()
            }
            .tabItem {
                Label("健檢報告", systemImage: "doc.text.magnifyingglass")
            }

            NavigationStack {
                YearlyComparisonView()
            }
            .tabItem {
                Label("年度比較", systemImage: "chart.line.uptrend.xyaxis")
            }

            if isCycleEnabled {
                NavigationStack {
                    MenstrualCycleTabView()
                }
                .tabItem {
                    Label("經期追蹤", systemImage: "calendar.circle")
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [HealthReport.self, FoodRecord.self, WeeklyReport.self], inMemory: true)
}
