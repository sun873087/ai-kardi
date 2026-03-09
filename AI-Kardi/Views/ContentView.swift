import SwiftUI

struct ContentView: View {

    var body: some View {
        TabView {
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
                SettingsView()
            }
            .tabItem {
                Label("設定", systemImage: "gearshape")
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [HealthReport.self, FoodRecord.self, WeeklyReport.self], inMemory: true)
}
