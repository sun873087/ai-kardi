import Foundation
import UserNotifications

enum MedicationReminderManager {

    private static let storageKey = "medication_reminders_data"

    // MARK: - CRUD

    static func loadReminders() -> [MedicationReminder] {
        guard let data = SyncedSettings.shared.object(forKey: storageKey) as? Data,
              let reminders = try? JSONDecoder().decode([MedicationReminder].self, from: data)
        else { return [] }
        return reminders
    }

    static func saveReminders(_ reminders: [MedicationReminder]) {
        guard let data = try? JSONEncoder().encode(reminders) else { return }
        SyncedSettings.shared.set(data, forKey: storageKey)
        scheduleAll(reminders)
    }

    // MARK: - Notifications

    static func scheduleAll(_ reminders: [MedicationReminder]) {
        let center = UNUserNotificationCenter.current()

        center.getPendingNotificationRequests { requests in
            let medIDs = requests.map(\.identifier).filter { $0.hasPrefix("med_") }
            center.removePendingNotificationRequests(withIdentifiers: medIDs)

            for reminder in reminders where reminder.isActive {
                for time in reminder.times {
                    schedule(reminder: reminder, time: time)
                }
            }
        }
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let medIDs = requests.map(\.identifier).filter { $0.hasPrefix("med_") }
            center.removePendingNotificationRequests(withIdentifiers: medIDs)
        }
    }

    // MARK: - Private

    private static func schedule(reminder: MedicationReminder, time: ReminderTime) {
        let center = UNUserNotificationCenter.current()
        let identifier = "med_\(reminder.id.uuidString)_\(time.id.uuidString)"

        let content = UNMutableNotificationContent()
        content.title = "服藥提醒"
        content.body = "該服用「\(reminder.name.isEmpty ? "藥物" : reminder.name)」了"
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = time.hour
        dateComponents.minute = time.minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request)
    }
}
