import SwiftData
import Foundation

enum ReportSourceType: String, Codable, CaseIterable {
    case pdf
    case photo
    case file
}

@Model
final class HealthReport {
    @Attribute(.unique) var id: UUID
    var reportDate: Date
    var year: Int
    var hospitalName: String
    var sourceType: ReportSourceType
    @Attribute(.externalStorage) var originalImageData: Data?
    var notes: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \HealthItem.report)
    var items: [HealthItem]

    init(
        id: UUID = UUID(),
        reportDate: Date,
        year: Int,
        hospitalName: String,
        sourceType: ReportSourceType,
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
        self.items = items
    }
}
