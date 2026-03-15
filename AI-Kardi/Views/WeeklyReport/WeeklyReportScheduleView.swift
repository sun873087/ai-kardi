import SwiftUI
import UserNotifications

// MARK: - Schedule Model

struct WeeklyReportSchedule {
    var enabled: Bool
    var dayOfWeek: Int      // 1=日 2=一 ... 7=六
    var hour: Int
    var minute: Int

    private static let enabledKey = "weekly_report_enabled"
    private static let dayKey = "weekly_report_day"
    private static let hourKey = "weekly_report_hour"
    private static let minuteKey = "weekly_report_minute"

    static var current: WeeklyReportSchedule {
        let defaults = SyncedSettings.shared
        return WeeklyReportSchedule(
            enabled: defaults.bool(forKey: enabledKey),
            dayOfWeek: defaults.object(forKey: dayKey) as? Int ?? 1, // 預設週日
            hour: defaults.object(forKey: hourKey) as? Int ?? 20,    // 預設 20:00
            minute: defaults.object(forKey: minuteKey) as? Int ?? 0
        )
    }

    func save() {
        let defaults = SyncedSettings.shared
        defaults.set(enabled, forKey: Self.enabledKey)
        defaults.set(dayOfWeek, forKey: Self.dayKey)
        defaults.set(hour, forKey: Self.hourKey)
        defaults.set(minute, forKey: Self.minuteKey)

        if enabled {
            scheduleNotification()
        } else {
            cancelNotification()
        }
    }

    var dayName: String {
        let weekdays = Calendar.current.shortWeekdaySymbols
        guard dayOfWeek >= 1 && dayOfWeek <= 7 else { return "" }
        return weekdays[dayOfWeek - 1]
    }

    var timeString: String {
        String(format: "%02d:%02d", hour, minute)
    }

    // MARK: - Notification

    private func scheduleNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["weekly_report_reminder"])

        let content = UNMutableNotificationContent()
        content.title = "AI-Kardi 週報"
        content.body = "本週的健康週報已可以生成，點擊查看。"
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.weekday = dayOfWeek
        dateComponents.hour = hour
        dateComponents.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(identifier: "weekly_report_reminder", content: content, trigger: trigger)

        center.add(request)
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["weekly_report_reminder"])
    }
}

// MARK: - Schedule View

struct WeeklyReportScheduleView: View {

    @Environment(\.dismiss) private var dismiss

    @State private var enabled: Bool
    @State private var selectedDay: Int
    @State private var selectedTime: Date
    @State private var notificationAuthorized = false

    init() {
        let schedule = WeeklyReportSchedule.current
        _enabled = State(initialValue: schedule.enabled)
        _selectedDay = State(initialValue: schedule.dayOfWeek)

        var components = DateComponents()
        components.hour = schedule.hour
        components.minute = schedule.minute
        let date = Calendar.current.date(from: components) ?? Date()
        _selectedTime = State(initialValue: date)
    }

    private let dayOptions: [(name: String, value: Int)] = [
        ("週日", 1), ("週一", 2), ("週二", 3), ("週三", 4),
        ("週四", 5), ("週五", 6), ("週六", 7)
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("自動提醒生成週報", isOn: $enabled)
                }

                if enabled {
                    Section("排程設定") {
                        Picker("每週", selection: $selectedDay) {
                            ForEach(dayOptions, id: \.value) { option in
                                Text(LocalizedStringKey(option.name)).tag(option.value)
                            }
                        }

                        DatePicker("時間", selection: $selectedTime, displayedComponents: .hourAndMinute)
                    }

                    Section {
                        if !notificationAuthorized {
                            Button {
                                requestNotificationPermission()
                            } label: {
                                Label("允許通知", systemImage: "bell.badge")
                            }
                            Text("需要通知權限才能在排程時間提醒你生成週報")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text("通知權限已開啟")
                                    .font(.subheadline)
                            }
                        }
                    }
                }

                Section {
                    Text("到了排程時間會收到通知提醒，點擊通知即可進入 APP 生成週報。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("週報排程")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存") {
                        saveSchedule()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                checkNotificationStatus()
            }
        }
    }

    private func saveSchedule() {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.hour, .minute], from: selectedTime)

        let schedule = WeeklyReportSchedule(
            enabled: enabled,
            dayOfWeek: selectedDay,
            hour: components.hour ?? 20,
            minute: components.minute ?? 0
        )
        schedule.save()
    }

    private func checkNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notificationAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                notificationAuthorized = granted
            }
        }
    }
}
