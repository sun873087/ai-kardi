import SwiftUI

struct MedicationReminderSection: View {

    @State private var reminders: [MedicationReminder] = MedicationReminderManager.loadReminders()
    @State private var expandedID: UUID?

    private let maxReminders = 5

    var body: some View {
        Section("服藥提醒") {
            ForEach($reminders) { $reminder in
                VStack(spacing: 0) {
                    // Main row
                    HStack {
                        Button {
                            withAnimation {
                                expandedID = expandedID == reminder.id ? nil : reminder.id
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: expandedID == reminder.id ? "chevron.down" : "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 14)
                                Text(reminder.name.isEmpty ? String(localized: "未命名藥物") : reminder.name)
                                    .foregroundStyle(.primary)
                                Text(reminder.times.map(\.displayString).joined(separator: "、"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Toggle("", isOn: $reminder.isActive)
                            .labelsHidden()
                            .onChange(of: reminder.isActive) { _, _ in save() }
                    }

                    // Expanded
                    if expandedID == reminder.id {
                        VStack(spacing: 8) {
                            TextField("藥物名稱", text: $reminder.name)
                                .textFieldStyle(.roundedBorder)
                                .onChange(of: reminder.name) { _, _ in save() }

                            ForEach($reminder.times) { $time in
                                HStack {
                                    DatePicker(
                                        "",
                                        selection: Binding(
                                            get: {
                                                var comps = DateComponents()
                                                comps.hour = time.hour
                                                comps.minute = time.minute
                                                return Calendar.current.date(from: comps) ?? Date()
                                            },
                                            set: { newDate in
                                                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                                                time.hour = comps.hour ?? 8
                                                time.minute = comps.minute ?? 0
                                                save()
                                            }
                                        ),
                                        displayedComponents: .hourAndMinute
                                    )
                                    .labelsHidden()

                                    Spacer()

                                    if reminder.times.count > 1 {
                                        Button {
                                            reminder.times.removeAll { $0.id == time.id }
                                            save()
                                        } label: {
                                            Image(systemName: "minus.circle.fill")
                                                .foregroundStyle(.red)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            if reminder.times.count < MedicationReminder.maxTimes {
                                Button {
                                    reminder.times.append(ReminderTime())
                                    save()
                                } label: {
                                    Label("新增時間", systemImage: "plus.circle")
                                        .font(.subheadline)
                                }
                            }
                        }
                        .padding(.leading, 20)
                        .padding(.top, 8)
                    }
                }
            }
            .onDelete(perform: deleteReminders)

            if reminders.count < maxReminders {
                Button {
                    let newReminder = MedicationReminder()
                    reminders.append(newReminder)
                    expandedID = newReminder.id
                    save()
                } label: {
                    Label("新增藥物", systemImage: "plus.circle")
                }
            } else {
                Text("最多可設定 \(maxReminders) 個藥物提醒")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !reminders.isEmpty {
                HStack(alignment: .top) {
                    Image(systemName: "bell.badge.fill")
                        .foregroundStyle(.blue)
                    Text("提醒會在設定的時間每日重複推播。請確認已允許 App 傳送通知。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear {
            reminders = MedicationReminderManager.loadReminders()
        }
    }

    private func save() {
        MedicationReminderManager.saveReminders(reminders)
    }

    private func deleteReminders(at offsets: IndexSet) {
        reminders.remove(atOffsets: offsets)
        save()
    }
}
