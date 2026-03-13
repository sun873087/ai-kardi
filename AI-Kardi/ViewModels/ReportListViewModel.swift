import SwiftUI
import SwiftData
import Observation

enum ReportSortOrder: String, CaseIterable {
    case dateDescending
    case dateAscending
    case hospitalName

    var displayName: String {
        switch self {
        case .dateDescending: String(localized: "日期（新到舊）")
        case .dateAscending: String(localized: "日期（舊到新）")
        case .hospitalName: String(localized: "醫院名稱")
        }
    }
}

@Observable
final class ReportListViewModel {

    var searchText: String = ""
    var selectedYear: Int?
    var sortOrder: ReportSortOrder = .dateDescending

    // MARK: - Filtering

    func filteredReports(from reports: [HealthReport]) -> [HealthReport] {
        var result = reports

        // Filter by year
        if let year = selectedYear {
            result = result.filter { $0.year == year }
        }

        // Filter by search text (hospital name)
        if !searchText.isEmpty {
            result = result.filter {
                $0.hospitalName.localizedCaseInsensitiveContains(searchText)
            }
        }

        // Sort
        switch sortOrder {
        case .dateDescending:
            result.sort { $0.reportDate > $1.reportDate }
        case .dateAscending:
            result.sort { $0.reportDate < $1.reportDate }
        case .hospitalName:
            result.sort { $0.hospitalName.localizedCompare($1.hospitalName) == .orderedAscending }
        }

        return result
    }

    // MARK: - Deletion

    func deleteReport(_ report: HealthReport, from modelContext: ModelContext) {
        modelContext.delete(report)
        try? modelContext.save()
    }
}
