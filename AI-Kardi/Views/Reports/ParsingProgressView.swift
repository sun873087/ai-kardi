import SwiftUI

struct ParsingProgressView: View {

    let stage: ParsingStage
    let ocrResults: [OCRResult]

    var body: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                // 三段式進度指示
                stepsIndicator

                // 狀態文字
                statusText

                // OCR 完成時顯示預覽
                if stage == .ocrComplete || isSendingToLLM {
                    ocrPreviewSection
                }
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Steps Indicator

    private var stepsIndicator: some View {
        HStack(spacing: 0) {
            stepItem(
                icon: stepIcon(for: .enhancement),
                title: String(localized: "影像增強"),
                state: stepState(for: .enhancement)
            )

            stepConnector(completed: stepState(for: .enhancement) == .completed)

            stepItem(
                icon: stepIcon(for: .ocr),
                title: "OCR",
                state: stepState(for: .ocr)
            )

            stepConnector(completed: stepState(for: .ocr) == .completed)

            stepItem(
                icon: stepIcon(for: .llm),
                title: String(localized: "AI 分析"),
                state: stepState(for: .llm)
            )
        }
    }

    private func stepItem(icon: String, title: String, state: StepState) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(state.backgroundColor)
                    .frame(width: 32, height: 32)

                if state == .inProgress {
                    Circle()
                        .stroke(state.foregroundColor, lineWidth: 2)
                        .frame(width: 32, height: 32)
                        .opacity(0.5)
                        .modifier(PulseAnimation())
                }

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(state.foregroundColor)
            }

            Text(title)
                .font(.caption2)
                .foregroundStyle(state == .pending ? .tertiary : .secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func stepConnector(completed: Bool) -> some View {
        Rectangle()
            .fill(completed ? Color.green.opacity(0.5) : Color.secondary.opacity(0.2))
            .frame(height: 2)
            .frame(maxWidth: 30)
            .padding(.bottom, 20)
    }

    // MARK: - Status Text

    private var statusText: some View {
        Group {
            switch stage {
            case .idle:
                EmptyView()
            case .enhancingImage(let page, let total):
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在優化圖片...第 \(page)/\(total) 頁")
                        .font(.subheadline)
                }
            case .runningOCR(let page, let total):
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("正在辨識文字...第 \(page)/\(total) 頁")
                        .font(.subheadline)
                }
            case .ocrComplete:
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("文字辨識完成，準備 AI 分析...")
                        .font(.subheadline)
                }
            case .sendingToLLM(let page, let total):
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("AI 分析中...第 \(page)/\(total) 頁")
                        .font(.subheadline)
                }
            case .completed:
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("解析完成")
                        .font(.subheadline)
                }
            case .failed(let message):
                HStack(spacing: 8) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.red)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - OCR Preview

    private var ocrPreviewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let avgConfidence = combinedAverageConfidence {
                HStack {
                    Text("OCR 信心分數")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(avgConfidence * 100))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(avgConfidence < 0.3 ? .orange : .green)
                }

                if avgConfidence < 0.3 {
                    Label(
                        "文字辨識信心較低，AI 將主要依賴影像分析",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption2)
                    .foregroundStyle(.orange)
                }
            }

            if !combinedOCRText.isEmpty {
                ScrollView {
                    Text(combinedOCRText)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 120)
                .padding(8)
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    // MARK: - Computed Helpers

    private var isSendingToLLM: Bool {
        if case .sendingToLLM = stage { return true }
        return false
    }

    private var combinedOCRText: String {
        ocrResults.map(\.fullText).filter { !$0.isEmpty }.joined(separator: "\n---\n")
    }

    private var combinedAverageConfidence: Float? {
        let nonEmpty = ocrResults.filter { !$0.isEmpty }
        guard !nonEmpty.isEmpty else { return nil }
        return nonEmpty.reduce(0) { $0 + $1.averageConfidence } / Float(nonEmpty.count)
    }

    // MARK: - Step State

    private enum Step { case enhancement, ocr, llm }

    private enum StepState {
        case pending, inProgress, completed

        var backgroundColor: Color {
            switch self {
            case .pending: .secondary.opacity(0.15)
            case .inProgress: .blue.opacity(0.15)
            case .completed: .green.opacity(0.15)
            }
        }

        var foregroundColor: Color {
            switch self {
            case .pending: .secondary
            case .inProgress: .blue
            case .completed: .green
            }
        }
    }

    private func stepState(for step: Step) -> StepState {
        switch step {
        case .enhancement:
            switch stage {
            case .enhancingImage: return .inProgress
            case .idle: return .pending
            default: return .completed
            }
        case .ocr:
            switch stage {
            case .idle, .enhancingImage: return .pending
            case .runningOCR: return .inProgress
            default: return .completed
            }
        case .llm:
            switch stage {
            case .idle, .enhancingImage, .runningOCR, .ocrComplete: return .pending
            case .sendingToLLM: return .inProgress
            case .completed: return .completed
            case .failed: return .pending
            }
        }
    }

    private func stepIcon(for step: Step) -> String {
        let state = stepState(for: step)
        if state == .completed { return "checkmark" }
        switch step {
        case .enhancement: return "wand.and.rays"
        case .ocr: return "text.viewfinder"
        case .llm: return "brain"
        }
    }
}

// MARK: - Pulse Animation

private struct PulseAnimation: ViewModifier {
    @State private var isPulsing = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPulsing ? 1.3 : 1.0)
            .opacity(isPulsing ? 0 : 1)
            .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: false), value: isPulsing)
            .onAppear { isPulsing = true }
    }
}
