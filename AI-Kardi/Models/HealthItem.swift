import SwiftData
import SwiftUI

enum HealthItemStatus: String, Codable, CaseIterable {
    case normal
    case abnormalHigh
    case abnormalLow
    case critical

    var color: Color {
        switch self {
        case .normal:
            return .green
        case .abnormalHigh:
            return .orange
        case .abnormalLow:
            return .yellow
        case .critical:
            return .red
        }
    }

    var icon: String {
        switch self {
        case .normal:
            return "checkmark.circle.fill"
        case .abnormalHigh:
            return "arrow.up.circle.fill"
        case .abnormalLow:
            return "arrow.down.circle.fill"
        case .critical:
            return "exclamationmark.triangle.fill"
        }
    }
}

@Model
class HealthItem {
    var id: UUID = UUID()
    var itemName: String = ""
    var itemNameEN: String = ""
    var category: HealthItemCategory = HealthItemCategory.other
    var value: Double?
    var valueString: String = ""
    var unit: String = ""
    var referenceRange: String = ""
    var status: HealthItemStatus = HealthItemStatus.normal
    var sortOrder: Int = 9999

    var report: HealthReport?

    init(
        id: UUID = UUID(),
        itemName: String,
        itemNameEN: String = "",
        category: HealthItemCategory = .other,
        value: Double? = nil,
        valueString: String = "",
        unit: String = "",
        referenceRange: String = "",
        status: HealthItemStatus = .normal,
        sortOrder: Int = 9999,
        report: HealthReport? = nil
    ) {
        self.id = id
        self.itemName = itemName
        self.itemNameEN = itemNameEN
        self.category = category
        self.value = value
        self.valueString = valueString
        self.unit = unit
        self.referenceRange = referenceRange
        self.status = status
        self.sortOrder = sortOrder
        self.report = report
    }
}
