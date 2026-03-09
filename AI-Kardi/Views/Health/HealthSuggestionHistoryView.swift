import SwiftUI
import SwiftData

struct HealthSuggestionHistoryView: View {

    let currentSuggestion: String
    let currentDate: Date?
    let isGenerating: Bool
    let canGenerate: Bool
    let onGenerate: () -> Void
    let onDismiss: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var records: [AIAnalysisRecord] = []
    @State private var selectedRecord: AIAnalysisRecord?

    var body: some View {
        List {
            // 最新建議
            Section {
                if isGenerating {
                    HStack {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在產生建議...")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } else if !currentSuggestion.isEmpty {
                    NavigationLink {
                        suggestionDetailView(text: currentSuggestion, date: currentDate)
                    } label: {
                        latestSuggestionRow
                    }
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "sparkles")
                            .font(.title)
                            .foregroundStyle(.purple.opacity(0.5))
                        Text("尚未產生建議")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                }
            } header: {
                Text("最新建議")
            }

            // 歷史紀錄
            if !records.isEmpty {
                Section {
                    ForEach(records) { record in
                        NavigationLink {
                            suggestionDetailView(text: record.response, date: record.createdAt)
                        } label: {
                            historyRow(record)
                        }
                    }
                    .onDelete(perform: deleteRecords)
                } header: {
                    Text("歷史紀錄")
                }
            }
        }
        .navigationTitle("AI 健康建議")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("關閉") { onDismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    onGenerate()
                } label: {
                    Label("產生建議", systemImage: "sparkles")
                }
                .disabled(isGenerating || !canGenerate)
            }
        }
        .onAppear { loadHistory() }
        .onChange(of: isGenerating) { _, newValue in
            if !newValue { loadHistory() }
        }
    }

    // MARK: - Latest Row

    private var latestSuggestionRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let date = currentDate {
                Text(date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Text(currentSuggestion
                .replacingOccurrences(of: "#", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .padding(.vertical, 4)
    }

    // MARK: - History Row

    private func historyRow(_ record: AIAnalysisRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Spacer()
                Text(record.provider)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(.systemGray5))
                    .clipShape(Capsule())
            }
            Text(record.response
                .replacingOccurrences(of: "#", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Detail

    private func suggestionDetailView(text: String, date: Date?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let date {
                    Text(date.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                SimpleMarkdownView(text: text)
            }
            .padding()
        }
        .navigationTitle("建議內容")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Data

    private func loadHistory() {
        var descriptor = FetchDescriptor<AIAnalysisRecord>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        descriptor.fetchLimit = 50

        if let all = try? modelContext.fetch(descriptor) {
            records = all.filter { $0.analysisType == .healthSuggestion }
        }
    }

    private func deleteRecords(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(records[index])
        }
        try? modelContext.save()
        records.remove(atOffsets: offsets)
    }
}
