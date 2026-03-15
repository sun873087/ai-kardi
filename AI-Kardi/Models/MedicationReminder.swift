import Foundation

struct ReminderTime: Codable, Identifiable, Hashable {
    var id: UUID
    var hour: Int
    var minute: Int

    init(id: UUID = UUID(), hour: Int = 8, minute: Int = 0) {
        self.id = id
        self.hour = hour
        self.minute = minute
    }

    var displayString: String {
        String(format: "%02d:%02d", hour, minute)
    }
}

struct MedicationReminder: Codable, Identifiable {
    var id: UUID
    var name: String
    var times: [ReminderTime]
    var isActive: Bool

    init(
        id: UUID = UUID(),
        name: String = "",
        times: [ReminderTime] = [ReminderTime(hour: 8, minute: 0)],
        isActive: Bool = true
    ) {
        self.id = id
        self.name = name
        self.times = times
        self.isActive = isActive
    }

    static let maxTimes = 5
}
