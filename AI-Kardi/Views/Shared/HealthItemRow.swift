import SwiftUI

struct HealthItemRow: View {

    let item: HealthItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.itemName)
                    .font(.subheadline)
                    .fontWeight(.medium)

                if !item.referenceRange.isEmpty {
                    Text("參考範圍：\(item.referenceRange)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    Text(item.valueString.isEmpty ? (item.value.map { String(format: "%.2f", $0) } ?? "--") : item.valueString)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .monospacedDigit()

                    if !item.unit.isEmpty {
                        Text(item.unit)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                StatusBadge(status: item.status)
            }
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    List {
        HealthItemRow(item: HealthItem(
            itemName: "血紅素",
            unit: "g/dL",
            referenceRange: "12.0-16.0",
            status: .normal
        ))
        HealthItemRow(item: HealthItem(
            itemName: "空腹血糖",
            value: 130,
            valueString: "130",
            unit: "mg/dL",
            referenceRange: "70-100",
            status: .abnormalHigh
        ))
        HealthItemRow(item: HealthItem(
            itemName: "白血球",
            value: 2.5,
            valueString: "2.5",
            unit: "10^3/uL",
            referenceRange: "4.0-10.0",
            status: .abnormalLow
        ))
        HealthItemRow(item: HealthItem(
            itemName: "肌酐酸",
            value: 5.0,
            valueString: "5.0",
            unit: "mg/dL",
            referenceRange: "0.6-1.2",
            status: .critical
        ))
    }
}
