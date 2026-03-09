import SwiftData
import Foundation

@Model
final class WeeklyReport {
    @Attribute(.unique) var id: UUID
    var weekStartDate: Date
    var weekEndDate: Date
    var content: String
    var provider: String
    var createdAt: Date

    init(
        id: UUID = UUID(),
        weekStartDate: Date,
        weekEndDate: Date,
        content: String = "",
        provider: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.weekStartDate = weekStartDate
        self.weekEndDate = weekEndDate
        self.content = content
        self.provider = provider
        self.createdAt = createdAt
    }

    var weekLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M/d"
        return "\(formatter.string(from: weekStartDate)) - \(formatter.string(from: weekEndDate))"
    }
}
