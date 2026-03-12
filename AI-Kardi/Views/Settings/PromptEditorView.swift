import SwiftUI

struct PromptEditorView: View {

    let identifier: PromptIdentifier

    @State private var templateText: String = ""
    @State private var showResetAlert = false
    @State private var showMissingPlaceholderAlert = false
    @State private var missingPlaceholders: [String] = []
    @State private var showSavedToast = false
    @Environment(\.dismiss) private var dismiss

    private var isCustom: Bool {
        PromptManager.shared.hasCustom(for: identifier)
    }

    var body: some View {
        VStack(spacing: 0) {
            // 說明區
            descriptionHeader
                .padding()
                .background(.ultraThinMaterial)

            Divider()

            // 編輯區
            TextEditor(text: $templateText)
                .font(.system(.body, design: .monospaced))
                .padding(4)
        }
        .navigationTitle(identifier.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("儲存", systemImage: "square.and.arrow.down") {
                        saveTemplate()
                    }
                    if isCustom {
                        Button("重設為預設", systemImage: "arrow.counterclockwise", role: .destructive) {
                            showResetAlert = true
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .alert("重設為預設", isPresented: $showResetAlert) {
            Button("取消", role: .cancel) {}
            Button("重設", role: .destructive) {
                resetToDefault()
            }
        } message: {
            Text("將此提示詞恢復為預設內容，您的自訂修改將被移除。")
        }
        .alert("缺少動態參數", isPresented: $showMissingPlaceholderAlert) {
            Button("仍然儲存") {
                performSave()
            }
            Button("取消", role: .cancel) {}
        } message: {
            let names = missingPlaceholders.map { "{{\($0)}}" }.joined(separator: "、")
            Text("模板中缺少以下動態參數：\(names)。這可能導致 AI 功能無法正常運作。確定要儲存嗎？")
        }
        .overlay {
            if showSavedToast {
                VStack {
                    Spacer()
                    Text("已儲存")
                        .font(.subheadline.bold())
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(.green.opacity(0.9))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                        .padding(.bottom, 32)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            templateText = PromptManager.shared.template(for: identifier)
        }
    }

    // MARK: - Description Header

    @ViewBuilder
    private var descriptionHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(identifier.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if identifier.placeholders.isEmpty {
                Label("此提示詞無動態參數，可自由編輯全部內容。", systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Label("動態參數（由系統自動填入，請勿刪除）：", systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(identifier.placeholders, id: \.key) { placeholder in
                        HStack(alignment: .top, spacing: 4) {
                            Text("{{\(placeholder.key)}}")
                                .font(.caption.monospaced())
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Color(.systemGray5))
                                .clipShape(RoundedRectangle(cornerRadius: 3))
                            Text("— \(placeholder.description)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Actions

    private func saveTemplate() {
        // 檢查必要佔位符
        let missing = identifier.placeholders
            .filter { !templateText.contains("{{\($0.key)}}") }
            .map(\.key)

        if !missing.isEmpty {
            missingPlaceholders = missing
            showMissingPlaceholderAlert = true
        } else {
            performSave()
        }
    }

    private func performSave() {
        PromptManager.shared.setCustom(templateText, for: identifier)
        withAnimation {
            showSavedToast = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation {
                showSavedToast = false
            }
        }
    }

    private func resetToDefault() {
        PromptManager.shared.resetToDefault(for: identifier)
        templateText = PromptManager.shared.template(for: identifier)
    }
}

#Preview {
    NavigationStack {
        PromptEditorView(identifier: .healthSuggestion)
    }
}
