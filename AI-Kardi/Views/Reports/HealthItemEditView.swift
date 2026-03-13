import SwiftUI
import SwiftData

struct HealthItemEditView: View {

    @Bindable var item: HealthItem
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    /// 是否為新建項目（尚未插入 context）
    var isNew: Bool = false
    var report: HealthReport?

    @State private var valueText: String = ""

    var body: some View {
        Form {
            Section("基本資訊") {
                TextField("項目名稱", text: $item.itemName)
                TextField("英文名稱", text: $item.itemNameEN)
                    .textInputAutocapitalization(.never)

                Picker("分類", selection: $item.category) {
                    ForEach(HealthItemCategory.allCases, id: \.self) { cat in
                        Label(cat.displayName, systemImage: cat.icon)
                            .tag(cat)
                    }
                }
            }

            Section("檢驗結果") {
                TextField("數值", text: $valueText)
                    .keyboardType(.decimalPad)
                    .onChange(of: valueText) { _, newValue in
                        item.value = Double(newValue)
                        item.valueString = newValue
                    }

                TextField("單位", text: $item.unit)
                TextField("參考範圍", text: $item.referenceRange)

                Picker("狀態", selection: $item.status) {
                    ForEach(HealthItemStatus.allCases, id: \.self) { status in
                        HStack {
                            Image(systemName: status.icon)
                                .foregroundStyle(status.color)
                            Text(statusDisplayName(status))
                        }
                        .tag(status)
                    }
                }
            }
        }
        .navigationTitle(isNew ? "新增項目" : "編輯項目")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("儲存") {
                    save()
                }
                .disabled(item.itemName.isEmpty)
            }
            if isNew {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            ToolbarItem(placement: .keyboard) {
                Button("完成") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .onAppear {
            if let v = item.value {
                valueText = v.truncatingRemainder(dividingBy: 1) == 0
                    ? String(format: "%.0f", v)
                    : String(format: "%.2f", v)
            } else {
                valueText = item.valueString
            }
        }
    }

    private func save() {
        if isNew, let report {
            item.report = report
            report.items.append(item)
            modelContext.insert(item)
        }
        try? modelContext.save()
        dismiss()
    }

    private func statusDisplayName(_ status: HealthItemStatus) -> String {
        switch status {
        case .normal: String(localized: "正常")
        case .abnormalHigh: String(localized: "偏高")
        case .abnormalLow: String(localized: "偏低")
        case .critical: String(localized: "危急")
        }
    }
}
