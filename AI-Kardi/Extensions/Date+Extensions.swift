import Foundation

extension Date {
    /// Formatted as "yyyy", e.g. "2026"
    var yearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter.string(from: self)
    }

    /// Formatted as "yyyy/MM/dd", e.g. "2026/03/09"
    var shortDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy/MM/dd"
        return formatter.string(from: self)
    }

    /// The start of the week (Monday) for this date, at midnight.
    var startOfWeek: Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: self)
        return calendar.date(from: components) ?? self
    }

    /// The end of the week (Sunday 23:59:59) for this date.
    var endOfWeek: Date {
        let calendar = Calendar.current
        guard let start = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: self)),
              let end = calendar.date(byAdding: .day, value: 6, to: start) else {
            return self
        }
        return calendar.date(bySettingHour: 23, minute: 59, second: 59, of: end) ?? end
    }

    /// Returns a `DateInterval` spanning the last N days from now.
    static func dateInterval(forLastDays days: Int) -> DateInterval {
        let now = Date()
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) ?? now
        return DateInterval(start: start, end: now)
    }
}
