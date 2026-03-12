import SwiftUI

struct PromptManagementView: View {

    var body: some View {
        List {
            ForEach(PromptIdentifier.allCases) { identifier in
                NavigationLink {
                    PromptEditorView(identifier: identifier)
                } label: {
                    HStack {
                        Image(systemName: identifier.icon)
                            .foregroundColor(.accentColor)
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(identifier.displayName)
                                if PromptManager.shared.hasCustom(for: identifier) {
                                    Text("已自訂")
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(.orange.opacity(0.15))
                                        .foregroundStyle(.orange)
                                        .clipShape(Capsule())
                                }
                            }
                            Text(identifier.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
        .navigationTitle("提示詞管理")
    }
}

#Preview {
    NavigationStack {
        PromptManagementView()
    }
}
