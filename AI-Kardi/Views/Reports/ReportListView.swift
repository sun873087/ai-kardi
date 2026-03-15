import SwiftUI
import SwiftData

enum ReportViewMode: String, CaseIterable {
    case list = "報告列表"
    case comparison = "年度比較"
}

struct ReportListView: View {

    @Query(sort: \HealthReport.reportDate, order: .reverse)
    private var reports: [HealthReport]

    @Environment(\.modelContext) private var modelContext

    @State private var viewModel = ReportListViewModel()
    @State private var showingUploadSheet = false
    @State private var viewMode: ReportViewMode = .list

    private var availableYears: [Int] {
        Array(Set(reports.map(\.year))).sorted(by: >)
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("檢視模式", selection: $viewMode) {
                ForEach(ReportViewMode.allCases, id: \.self) { mode in
                    Text(LocalizedStringKey(mode.rawValue)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            switch viewMode {
            case .list:
                reportListContent
            case .comparison:
                YearlyComparisonView()
            }
        }
        .navigationTitle("健檢報告")
        .navigationDestination(for: HealthReport.self) { report in
            ReportDetailView(report: report)
        }
        .toolbar {
            if viewMode == .list {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingUploadSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(ReportSortOrder.allCases, id: \.self) { order in
                            Button {
                                viewModel.sortOrder = order
                            } label: {
                                if viewModel.sortOrder == order {
                                    Label(order.displayName, systemImage: "checkmark")
                                } else {
                                    Text(order.displayName)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down.circle")
                    }
                }
            }
        }
        .sheet(isPresented: $showingUploadSheet) {
            ReportUploadView()
        }
    }

    private var reportListContent: some View {
        List {
            if !availableYears.isEmpty {
                yearFilterSection
            }

            let filtered = viewModel.filteredReports(from: reports)
            if filtered.isEmpty {
                ContentUnavailableView(
                    "尚無報告",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("點擊右上角的「+」來上傳健檢報告。")
                )
            } else {
                ForEach(filtered) { report in
                    NavigationLink(value: report) {
                        reportRow(report)
                    }
                }
                .onDelete { indexSet in
                    let filtered = viewModel.filteredReports(from: reports)
                    for index in indexSet {
                        viewModel.deleteReport(filtered[index], from: modelContext)
                    }
                }
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "搜尋醫院名稱")
    }

    // MARK: - Year Filter

    private var yearFilterSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    yearChip(title: "全部", year: nil)
                    ForEach(availableYears, id: \.self) { year in
                        yearChip(title: "\(year)", year: year)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func yearChip(title: String, year: Int?) -> some View {
        Button {
            viewModel.selectedYear = year
        } label: {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(viewModel.selectedYear == year ? Color.accentColor : Color(.systemGray5))
                .foregroundStyle(viewModel.selectedYear == year ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Report Row

    private func reportRow(_ report: HealthReport) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(report.hospitalName)
                    .font(.headline)
                Spacer()
                Text(report.sourceType == .pdf ? "PDF" : report.sourceType == .file ? String(localized: "檔案") : String(localized: "照片"))
                    .font(.caption2)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background((report.sourceType == .pdf ? Color.blue : report.sourceType == .file ? Color.purple : Color.green).opacity(0.15))
                    .foregroundStyle(report.sourceType == .pdf ? .blue : report.sourceType == .file ? .purple : .green)
                    .clipShape(Capsule())
            }

            HStack {
                Label("\(report.year) 年", systemImage: "calendar")
                Spacer()
                Label("\(report.items.count) 項", systemImage: "list.bullet")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(report.reportDate, style: .date)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        ReportListView()
    }
    .modelContainer(for: HealthReport.self, inMemory: true)
}
