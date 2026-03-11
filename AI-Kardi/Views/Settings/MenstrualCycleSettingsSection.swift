import SwiftUI

struct MenstrualCycleSettingsSection: View {

    @State private var isEnabled = MenstrualCycleSettings.isEnabled
    @State private var fertilityMode = MenstrualCycleSettings.fertilityMode
    @State private var writeToHealthKit = MenstrualCycleSettings.writeToHealthKit
    @State private var useLLMPrediction = MenstrualCycleSettings.useLLMPrediction
    @State private var showPrivacyAlert = false
    @State private var birthYear: String = {
        let y = MenstrualCycleSettings.userBirthYear
        return y > 0 ? "\(y)" : ""
    }()

    var body: some View {
        Section("經期追蹤") {
            Toggle("啟用經期追蹤", isOn: $isEnabled)
                .onChange(of: isEnabled) { _, newValue in
                    if newValue && !MenstrualCycleSettings.hasSeenPrivacyNotice {
                        showPrivacyAlert = true
                    } else {
                        MenstrualCycleSettings.isEnabled = newValue
                    }
                }

            if isEnabled {
                Picker("模式", selection: $fertilityMode) {
                    ForEach(FertilityMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .onChange(of: fertilityMode) { _, newValue in
                    MenstrualCycleSettings.fertilityMode = newValue
                }

                HStack {
                    Text("出生年份")
                    Spacer()
                    TextField("例：1995", text: $birthYear)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        .onChange(of: birthYear) { _, newValue in
                            if let year = Int(newValue), year > 1920 && year <= Calendar.current.component(.year, from: Date()) {
                                MenstrualCycleSettings.userBirthYear = year
                            } else if newValue.isEmpty {
                                MenstrualCycleSettings.userBirthYear = 0
                            }
                        }
                }

                if let age = MenstrualCycleSettings.userAge {
                    HStack {
                        Text("年齡")
                        Spacer()
                        Text("\(age) 歲")
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle("使用 AI 預測週期", isOn: $useLLMPrediction)
                    .onChange(of: useLLMPrediction) { _, newValue in
                        MenstrualCycleSettings.useLLMPrediction = newValue
                    }

                Toggle("寫入 Apple Health", isOn: $writeToHealthKit)
                    .onChange(of: writeToHealthKit) { _, newValue in
                        MenstrualCycleSettings.writeToHealthKit = newValue
                    }

                HStack(alignment: .top) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundStyle(.pink)
                    Text("經期資料僅存於本機。出生年份用於優化週期預測。啟用 HealthKit 寫入後，經期記錄會同步至 Apple Health。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .alert("隱私說明", isPresented: $showPrivacyAlert) {
            Button("我了解了") {
                MenstrualCycleSettings.hasSeenPrivacyNotice = true
                MenstrualCycleSettings.isEnabled = true
            }
            Button("取消", role: .cancel) {
                isEnabled = false
            }
        } message: {
            Text("經期追蹤功能會記錄您的月經週期、症狀和相關健康資料。所有資料僅儲存在您的裝置上，不會上傳至任何伺服器。您可以隨時在設定中關閉此功能。")
        }
    }
}
