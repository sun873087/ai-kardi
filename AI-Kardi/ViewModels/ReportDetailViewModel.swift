import SwiftUI
import SwiftData
import Observation

@Observable
final class ReportDetailViewModel {

    // MARK: - Properties

    var report: HealthReport

    var groupedItems: [HealthItemCategory: [HealthItem]] {
        Dictionary(grouping: report.items) { $0.category }
    }

    /// Sorted categories for consistent display order.
    var sortedCategories: [HealthItemCategory] {
        groupedItems.keys.sorted { $0.rawValue < $1.rawValue }
    }

    // MARK: - Init

    init(report: HealthReport) {
        self.report = report
    }

    // MARK: - Actions

    func deleteItem(_ item: HealthItem, from modelContext: ModelContext) {
        report.items.removeAll { $0.id == item.id }
        modelContext.delete(item)
        try? modelContext.save()
    }
}
