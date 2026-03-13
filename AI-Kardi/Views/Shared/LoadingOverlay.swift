import SwiftUI

struct LoadingOverlay: View {

    var message: String = String(localized: "載入中...")

    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)

                Text(message)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
            }
            .padding(32)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}

#Preview {
    ZStack {
        Color.blue
            .ignoresSafeArea()
        LoadingOverlay(message: "正在解析報告...")
    }
}
