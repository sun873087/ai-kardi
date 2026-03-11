import SwiftData
import Foundation

@Model
final class PeriodRecord {
    @Attribute(.unique) var id: UUID
    var startDate: Date
    var endDate: Date?
    var createdAt: Date
    @Relationship(deleteRule: .cascade, inverse: \PeriodDayLog.periodRecord)
    var dayLogs: [PeriodDayLog]

    init(
        id: UUID = UUID(),
        startDate: Date,
        endDate: Date? = nil,
        createdAt: Date = Date(),
        dayLogs: [PeriodDayLog] = []
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.createdAt = createdAt
        self.dayLogs = dayLogs
    }

    /// 經期是否仍在進行中
    var isOngoing: Bool {
        endDate == nil
    }

    /// 經期天數（若進行中則計算到今天）
    var durationDays: Int {
        let end = endDate ?? Date()
        return Calendar.current.dateComponents([.day], from: startDate, to: end).day ?? 0
    }
}
