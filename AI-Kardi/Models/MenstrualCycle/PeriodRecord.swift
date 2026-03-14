import SwiftData
import Foundation

@Model
class PeriodRecord {
    var id: UUID = UUID()
    var startDate: Date = Date()
    var endDate: Date?
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \PeriodDayLog.periodRecord)
    var _dayLogs: [PeriodDayLog]?

    /// 安全存取 dayLogs（CloudKit 要求 relationship 為 optional）
    var dayLogs: [PeriodDayLog] {
        get { _dayLogs ?? [] }
        set { _dayLogs = newValue }
    }

    init(
        id: UUID = UUID(),
        startDate: Date = Date(),
        endDate: Date? = nil,
        createdAt: Date = Date(),
        dayLogs: [PeriodDayLog] = []
    ) {
        self.id = id
        self.startDate = startDate
        self.endDate = endDate
        self.createdAt = createdAt
        self._dayLogs = dayLogs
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
