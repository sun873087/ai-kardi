import SwiftUI

struct StatusBadge: View {

    let status: HealthItemStatus

    private var text: LocalizedStringKey {
        switch status {
        case .normal:
            "正常"
        case .abnormalHigh:
            "偏高"
        case .abnormalLow:
            "偏低"
        case .critical:
            "危險"
        }
    }

    var body: some View {
        Text(text)
            .font(.caption2)
            .fontWeight(.semibold)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(status.color.opacity(0.2))
            .foregroundStyle(status.color)
            .clipShape(Capsule())
    }
}

#Preview {
    VStack(spacing: 12) {
        StatusBadge(status: .normal)
        StatusBadge(status: .abnormalHigh)
        StatusBadge(status: .abnormalLow)
        StatusBadge(status: .critical)
    }
    .padding()
}
