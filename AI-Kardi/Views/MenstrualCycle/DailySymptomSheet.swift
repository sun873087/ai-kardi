import SwiftUI
import SwiftData

struct DailySymptomSheet: View {

    let selectedDate: Date
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var selectedSymptoms: Set<CycleSymptom> = []
    @State private var cervicalMucus: CervicalMucusType?
    @State private var ovulationTest: OvulationTestResult?
    @State private var bbt: String = ""
    @State private var notes: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("日期")
                        Spacer()
                        Text(selectedDate.formatted(date: .abbreviated, time: .omitted))
                            .foregroundStyle(.secondary)
                    }
                }

                // 症狀多選
                Section("症狀") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))], spacing: 8) {
                        ForEach(CycleSymptom.allCases) { symptom in
                            symptomChip(symptom)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // 子宮頸黏液
                Section("子宮頸黏液") {
                    Picker("類型", selection: $cervicalMucus) {
                        Text("未記錄").tag(CervicalMucusType?.none)
                        ForEach(CervicalMucusType.allCases, id: \.self) { type in
                            Text(type.displayName).tag(Optional(type))
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // 排卵試紙
                if MenstrualCycleSettings.fertilityMode == .tryingToConceive {
                    Section("排卵試紙") {
                        Picker("結果", selection: $ovulationTest) {
                            Text("未記錄").tag(OvulationTestResult?.none)
                            ForEach(OvulationTestResult.allCases, id: \.self) { result in
                                Text(result.displayName).tag(Optional(result))
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                // 基礎體溫
                Section("基礎體溫") {
                    HStack {
                        TextField("例如 36.50", text: $bbt)
                            .keyboardType(.decimalPad)
                        Text("°C")
                            .foregroundStyle(.secondary)
                    }
                }

                // 備註
                Section("備註") {
                    TextField("其他記錄...", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Button("儲存") {
                        save()
                    }
                    .frame(maxWidth: .infinity)
                    .fontWeight(.semibold)
                }
            }
            .navigationTitle("症狀記錄")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear(perform: loadExisting)
        }
    }

    // MARK: - Symptom Chip

    private func symptomChip(_ symptom: CycleSymptom) -> some View {
        let isSelected = selectedSymptoms.contains(symptom)
        return Button {
            if isSelected {
                selectedSymptoms.remove(symptom)
            } else {
                selectedSymptoms.insert(symptom)
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: symptom.icon)
                    .font(.caption)
                Text(symptom.displayName)
                    .font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(isSelected ? Color.pink.opacity(0.2) : Color(.systemGray5))
            .foregroundStyle(isSelected ? .pink : .primary)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.pink, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Actions

    private func loadExisting() {
        let startOfDay = Calendar.current.startOfDay(for: selectedDate)
        let descriptor = FetchDescriptor<DailySymptomLog>()
        guard let logs = try? modelContext.fetch(descriptor),
              let existing = logs.first(where: { Calendar.current.isDate($0.date, inSameDayAs: startOfDay) }) else {
            return
        }

        selectedSymptoms = Set(existing.symptoms)
        cervicalMucus = existing.cervicalMucus
        ovulationTest = existing.ovulationTestResult
        if let temp = existing.basalBodyTemperature {
            bbt = String(format: "%.2f", temp)
        }
        notes = existing.notes
    }

    private func save() {
        let startOfDay = Calendar.current.startOfDay(for: selectedDate)
        let bbtValue = Double(bbt)

        let descriptor = FetchDescriptor<DailySymptomLog>()
        if let logs = try? modelContext.fetch(descriptor),
           let existing = logs.first(where: { Calendar.current.isDate($0.date, inSameDayAs: startOfDay) }) {
            existing.symptoms = Array(selectedSymptoms)
            existing.cervicalMucus = cervicalMucus
            existing.ovulationTestResult = ovulationTest
            existing.basalBodyTemperature = bbtValue
            existing.notes = notes
        } else {
            let log = DailySymptomLog(
                date: startOfDay,
                symptoms: Array(selectedSymptoms),
                cervicalMucus: cervicalMucus,
                ovulationTestResult: ovulationTest,
                basalBodyTemperature: bbtValue,
                notes: notes
            )
            modelContext.insert(log)
        }

        try? modelContext.save()
        dismiss()
    }
}
