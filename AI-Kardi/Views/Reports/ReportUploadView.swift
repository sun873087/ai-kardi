import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

struct ReportUploadView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(LLMServiceManager.self) private var llmManager

    @State private var selectedPhotosItems: [PhotosPickerItem] = []
    @State private var selectedImages: [Data] = []
    @State private var selectedTextContent: String?
    @State private var selectedFileName: String?
    @State private var showFileImporter = false
    @State private var showCamera = false
    @State private var cameraImageData: Data?

    @State private var isParsing = false
    @State private var parseError: String?
    @State private var parsedReport: HealthReport?
    @State private var showParsedResult = false

    @State private var sourceType: ReportSourceType = .photo
    @State private var editingItem: HealthItem?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    sourceSelectionSection
                    imagePreviewSection
                    textFilePreviewSection

                    if let parseError {
                        errorSection(parseError)
                    }

                    if showParsedResult, let parsedReport {
                        parsedResultSection(parsedReport)
                    }

                    actionButtonsSection
                }
                .padding()
            }
            .navigationTitle("上傳健檢報告")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.pdf, .plainText, .utf8PlainText, .text],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
            .overlay {
                if isParsing {
                    LoadingOverlay(message: "正在解析報告...")
                }
            }
            .sheet(item: $editingItem) { item in
                NavigationStack {
                    HealthItemEditView(item: item)
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker(imageData: $cameraImageData)
                    .ignoresSafeArea()
                    .onChange(of: cameraImageData) { _, newValue in
                        if let data = newValue {
                            sourceType = .photo
                            selectedImages.append(data)
                            showParsedResult = false
                            parsedReport = nil
                            parseError = nil
                            cameraImageData = nil
                        }
                    }
            }
        }
    }

    // MARK: - Source Selection

    private var sourceSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("選擇來源")
                .font(.headline)

            HStack(spacing: 12) {
                PhotosPicker(
                    selection: $selectedPhotosItems,
                    maxSelectionCount: 15,
                    matching: .images
                ) {
                    sourceButton(title: "相簿", icon: "photo.on.rectangle")
                }
                .onChange(of: selectedPhotosItems) { _, newItems in
                    sourceType = .photo
                    Task { await loadImages(from: newItems) }
                }

                Button {
                    showCamera = true
                } label: {
                    sourceButton(title: "拍照", icon: "camera.fill")
                }

                Button {
                    showFileImporter = true
                } label: {
                    sourceButton(title: "檔案", icon: "doc.fill")
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Image Preview

    private var imagePreviewSection: some View {
        Group {
            if !selectedImages.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("已選擇 \(selectedImages.count) 張圖片")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(selectedImages.indices, id: \.self) { index in
                                if let uiImage = UIImage(data: selectedImages[index]) {
                                    Image(uiImage: uiImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 120, height: 160)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(alignment: .topTrailing) {
                                            Button {
                                                selectedImages.remove(at: index)
                                            } label: {
                                                Image(systemName: "xmark.circle.fill")
                                                    .foregroundStyle(.white, .red)
                                            }
                                            .padding(4)
                                        }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Text File Preview

    private var textFilePreviewSection: some View {
        Group {
            if let fileName = selectedFileName, selectedTextContent != nil {
                HStack {
                    Image(systemName: "doc.text.fill")
                        .foregroundStyle(.purple)
                    Text(fileName)
                        .font(.subheadline)
                    Spacer()
                    Button {
                        selectedTextContent = nil
                        selectedFileName = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    // MARK: - Error Section

    private func errorSection(_ message: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Parsed Result Section

    private func parsedResultSection(_ report: HealthReport) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("解析結果")
                .font(.headline)

            VStack(alignment: .leading, spacing: 8) {
                LabeledContent("醫院", value: report.hospitalName)
                LabeledContent("年度", value: "\(report.year)")
                LabeledContent("項目數", value: "\(report.items.count)")
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            if !report.items.isEmpty {
                ForEach(report.items) { item in
                    HStack {
                        HealthItemRow(item: item)
                        Spacer()
                        Button {
                            report.items.removeAll { $0.id == item.id }
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        editingItem = item
                    }
                }
            }

            Button {
                let item = HealthItem(itemName: "")
                report.items.append(item)
                editingItem = item
            } label: {
                Label("新增項目", systemImage: "plus.circle")
                    .font(.subheadline)
            }

            HStack(spacing: 16) {
                Button("重新解析") {
                    showParsedResult = false
                    parsedReport = nil
                    startParsing()
                }
                .buttonStyle(.bordered)

                Button("儲存報告") {
                    // 移除空名稱項目
                    report.items.removeAll { $0.itemName.isEmpty }
                    saveReport(report)
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Action Buttons

    private var actionButtonsSection: some View {
        Group {
            if (!selectedImages.isEmpty || selectedTextContent != nil) && !showParsedResult {
                if llmManager.currentService == nil {
                    Text("請先至設定頁面配置 LLM API 金鑰。")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Button {
                    startParsing()
                } label: {
                    Label("開始解析", systemImage: "wand.and.stars")
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isParsing || llmManager.currentService == nil)
            }
        }
    }

    // MARK: - Helpers

    private func sourceButton(title: LocalizedStringKey, icon: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.title3)
            Text(title)
                .font(.caption)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Actions

    private func loadImages(from items: [PhotosPickerItem]) async {
        var loadedImages: [Data] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                loadedImages.append(data)
            }
        }
        selectedImages = loadedImages
        showParsedResult = false
        parsedReport = nil
        parseError = nil
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            if url.startAccessingSecurityScopedResource() {
                defer { url.stopAccessingSecurityScopedResource() }

                let ext = url.pathExtension.lowercased()
                if ext == "pdf" {
                    sourceType = .pdf
                    if let data = try? Data(contentsOf: url) {
                        let pages = PDFImportService.renderPages(from: data)
                        selectedImages = pages.compactMap { $0.jpegData(compressionQuality: 0.8) }
                        selectedTextContent = nil
                        selectedFileName = nil
                    }
                } else {
                    // 文字檔（md, txt, csv 等）
                    sourceType = .file
                    if let text = try? String(contentsOf: url, encoding: .utf8) {
                        selectedTextContent = text
                        selectedFileName = url.lastPathComponent
                        selectedImages = []
                    }
                }
                showParsedResult = false
                parsedReport = nil
                parseError = nil
            }
        case .failure(let error):
            parseError = error.localizedDescription
        }
    }

    private func startParsing() {
        guard let service = llmManager.currentService else {
            parseError = String(localized: "請先至設定頁面配置 LLM API 金鑰。")
            return
        }
        guard !selectedImages.isEmpty || selectedTextContent != nil else { return }

        isParsing = true
        parseError = nil

        Task {
            do {
                var allItems: [ParsedHealthItem] = []
                var hospitalName = "未知"
                var reportDateStr = ""

                if let textContent = selectedTextContent {
                    // 文字檔解析：直接以純文字送出
                    parseError = String(localized: "正在解析文字檔...")

                    let systemMessage = LLMChatMessage(
                        role: .system,
                        text: HealthReportParsingPrompt.buildPrompt()
                    )
                    let userMessage = LLMChatMessage(
                        role: .user,
                        text: String(localized: "請解析以下健康檢查報告內容：") + "\n\n\(textContent)"
                    )
                    let request = LLMRequest(
                        messages: [systemMessage, userMessage],
                        model: llmManager.currentModel,
                        temperature: 0.1,
                        responseFormat: .json
                    )

                    let response = try await service.sendRequest(request)
                    let parsed = try cleanAndDecode(response.content)

                    hospitalName = parsed.safeHospitalName
                    reportDateStr = parsed.safeReportDate
                    allItems.append(contentsOf: parsed.safeItems)
                } else {
                    // 圖片解析：逐張送出
                    for (index, imageData) in selectedImages.enumerated() {
                        parseError = String(localized: "正在解析第 \(index + 1)/\(selectedImages.count) 張...")

                        let processedData = ImageProcessingService.processForLLM(imageData) ?? imageData

                        let systemMessage = LLMChatMessage(
                            role: .system,
                            text: HealthReportParsingPrompt.buildPrompt()
                        )
                        let userMessage = LLMChatMessage(
                            role: .user,
                            content: [
                                .text(String(localized: "請解析這張健康檢查報告圖片（第 \(index + 1) 頁，共 \(selectedImages.count) 頁）。")),
                                .imageData(processedData, mimeType: "image/jpeg"),
                            ]
                        )
                        let request = LLMRequest(
                            messages: [systemMessage, userMessage],
                            model: llmManager.currentModel,
                            temperature: 0.1,
                            responseFormat: .json
                        )

                        let response = try await service.sendVisionRequest(request)
                        let parsed = try cleanAndDecode(response.content)

                        if hospitalName == "未知", parsed.safeHospitalName != "未知" {
                            hospitalName = parsed.safeHospitalName
                        }
                        if reportDateStr.isEmpty, !parsed.safeReportDate.isEmpty {
                            reportDateStr = parsed.safeReportDate
                        }

                        allItems.append(contentsOf: parsed.safeItems)
                    }
                }

                parseError = nil

                // 正規化：匹配目錄 → 統一名稱 → 排序 → 去重
                let normalizedItems = HealthItemNormalizer.normalize(allItems)

                // 建立 HealthReport
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "yyyy-MM-dd"
                let reportDate = dateFormatter.date(from: reportDateStr) ?? Date()
                let year = Calendar.current.component(.year, from: reportDate)

                let report = HealthReport(
                    reportDate: reportDate,
                    year: year,
                    hospitalName: hospitalName,
                    sourceType: sourceType,
                    originalImageData: selectedImages.first
                )

                for normalized in normalizedItems {
                    let healthItem = HealthItem(
                        itemName: normalized.itemName,
                        itemNameEN: normalized.itemNameEN,
                        category: normalized.category,
                        value: normalized.value,
                        valueString: normalized.valueString,
                        unit: normalized.unit,
                        referenceRange: normalized.referenceRange,
                        status: normalized.status,
                        sortOrder: normalized.sortOrder,
                        report: report
                    )
                    report.items.append(healthItem)
                }

                parsedReport = report
                showParsedResult = true
            } catch {
                parseError = String(localized: "解析失敗：\(error.localizedDescription)")
            }

            isParsing = false
        }
    }

    private func saveReport(_ report: HealthReport) {
        modelContext.insert(report)
        try? modelContext.save()
        dismiss()
    }

    /// 清理 LLM 回傳的 JSON（去除 markdown 包裹）並解碼為 ParsedReport
    private func cleanAndDecode(_ raw: String) throws -> ParsedReport {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // 去除 ```json ... ``` 包裹
        if cleaned.hasPrefix("```") {
            cleaned = cleaned
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let data = cleaned.data(using: .utf8) else {
            throw LLMError.invalidResponse("無法解碼回應內容。")
        }
        return try JSONDecoder().decode(ParsedReport.self, from: data)
    }
}

#Preview {
    ReportUploadView()
        .modelContainer(for: HealthReport.self, inMemory: true)
        .environment(LLMServiceManager())
}
