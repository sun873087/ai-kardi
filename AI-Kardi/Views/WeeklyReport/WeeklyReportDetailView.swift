import SwiftUI

struct WeeklyReportDetailView: View {

    let report: WeeklyReport

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // 標題
                VStack(alignment: .leading, spacing: 4) {
                    Text(report.weekLabel)
                        .font(.title2)
                        .fontWeight(.bold)

                    HStack {
                        Label(report.createdAt.formatted(date: .abbreviated, time: .shortened), systemImage: "clock")
                        Spacer()
                        Text(report.provider)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color(.systemGray5))
                            .clipShape(Capsule())
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Divider()

                // 內容
                SimpleMarkdownView(text: report.content)
            }
            .padding()
        }
        .navigationTitle("週報詳情")
        .navigationBarTitleDisplayMode(.inline)
    }
}
