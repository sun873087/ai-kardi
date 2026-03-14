import SwiftData
import Foundation

enum ReportSourceType: String, Codable, CaseIterable {
    case pdf
    case photo
    case file
}

@Model
class HealthReport {
    var id: UUID = UUID()
    var reportDate: Date = Date()
    var year: Int = 0
    var hospitalName: String = ""
    var sourceType: ReportSourceType = ReportSourceType.photo
    @Attribute(.externalStorage) var originalImageData: Data?
    var notes: String = ""
    var createdAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \HealthItem.report)
    var _items: [HealthItem]?

    /// 安全存取 items（CloudKit 要求 relationship 為 optional）
    var items: [HealthItem] {
        get { _items ?? [] }
        set { _items = newValue }
    }

    init(
        id: UUID = UUID(),
        reportDate: Date = Date(),
        year: Int = 0,
        hospitalName: String = "",
        sourceType: ReportSourceType = .photo,
        originalImageData: Data? = nil,
        notes: String = "",
        createdAt: Date = Date(),
        items: [HealthItem] = []
    ) {
        self.id = id
        self.reportDate = reportDate
        self.year = year
        self.hospitalName = hospitalName
        self.sourceType = sourceType
        self.originalImageData = originalImageData
        self.notes = notes
        self.createdAt = createdAt
        self._items = items
    }
}
