import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers
struct ReportDetailView: View {

    @Bindable var report: HealthReport
    @Environment(\.modelContext) private var modelContext
    @Environment(LLMServiceManager.self) private var llmManager

    @State private var selectedPhotosItems: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var cameraImageData: Data?
    @State private var pendingImages: [Data] = []
    @State private var isParsing = false
    @State private var parseStatus: String?
    @State private var showAddPhotos = false
    @State private var showAddItem = false
    @State private var newItem: HealthItem?
    @State private var pendingParsedItems: [NormalizedHealthItem] = []
    @State private var showFileImporter = false
    @State private var pdfExportURL: URL?

    private var groupedItems: [(category: HealthItemCategory, items: [HealthItem])] {
        let dict = Dictionary(grouping: report.items, by: \.category)
        return HealthItemCategory.allCases.compactMap { category in
            guard let items = dict[category], !items.isEmpty else { return nil }
            return (category: category, items: items.sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.itemName < $1.itemName
            })
        }
    }

    var body: some View {
        List {
            headerSection

            if !pendingImages.isEmpty || isParsing {
                addPhotosStatusSection
            }

            if !pendingParsedItems.isEmpty {
                pendingItemsReviewSection
            }

            itemSections
            addItemSection
            notesSection
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("報告詳情")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddItem) {
            if let newItem {
                NavigationStack {
                    HealthItemEditView(item: newItem, isNew: true, report: report)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let url = pdfExportURL {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                    }
                } else {
                    Button {
                        preparePDF()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(report.items.isEmpty)
                }
            }

            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        showAddPhotos = true
                    } label: {
                        Label("從相簿選取", systemImage: "photo.on.rectangle")
                    }

                    Button {
                        showCamera = true
                    } label: {
                        Label("拍照", systemImage: "camera.fill")
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("上傳檔案", systemImage: "doc.fill")
                    }
                } label: {
                    Label("追加資料", systemImage: "plus.circle")
                }
                .disabled(isParsing)
            }
        }
        .photosPicker(
            isPresented: $showAddPhotos,
            selection: $selectedPhotosItems,
            maxSelectionCount: 15,
            matching: .images
        )
        .onChange(of: selectedPhotosItems) { _, newItems in
            Task { await loadAndAppendImages(from: newItems) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(imageData: $cameraImageData)
                .ignoresSafeArea()
                .onChange(of: cameraImageData) { _, newValue in
                    if let data = newValue {
                        pendingImages.append(data)
                        cameraImageData = nil
                        startParsingPendingImages()
                    }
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
                LoadingOverlay(message: parseStatus ?? String(localized: "正在解析..."))
            }
        }
        .onChange(of: report.items.count) { _, _ in
            pdfExportURL = nil
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        Section {
            HStack {
                TextField("醫院名稱", text: $report.hospitalName)
                    .font(.title2)
                    .fontWeight(.bold)
                    .onChange(of: report.hospitalName) { _, _ in
                        try? modelContext.save()
                    }
                sourceTypeBadge
            }

            DatePicker(
                "報告日期",
                selection: $report.reportDate,
                displayedComponents: .date
            )
            .onChange(of: report.reportDate) { _, newDate in
                report.year = Calendar.current.component(.year, from: newDate)
                try? modelContext.save()
            }

            LabeledContent("檢查項目", value: "\(report.items.count) 項")
        }
    }

    private var sourceTypeBadge: some View {
        let label: String
        let color: Color
        switch report.sourceType {
        case .pdf: label = "PDF"; color = .blue
        case .file: label = String(localized: "檔案"); color = .purple
        case .photo: label = String(localized: "照片"); color = .green
        }
        return Text(label)
            .font(.caption)
            .fontWeight(.semibold)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    // MARK: - Item Sections

    private var itemSections: some View {
        ForEach(groupedItems, id: \.category) { group in
            Section {
                ForEach(group.items) { item in
                    NavigationLink {
                        HealthItemEditView(item: item)
                    } label: {
                        HealthItemRow(item: item)
                    }
                }
                .onDelete { indexSet in
                    deleteItems(from: group.items, at: indexSet)
                }
            } header: {
                Label(group.category.displayName, systemImage: group.category.icon)
                    .foregroundStyle(group.category.color)
            }
        }
    }

    // MARK: - Add Item

    private var addItemSection: some View {
        Section {
            Button {
                let item = HealthItem(itemName: "")
                newItem = item
                showAddItem = true
            } label: {
                Label("手動新增項目", systemImage: "plus.circle")
            }
        }
    }

    // MARK: - Add Photos Status

    private var addPhotosStatusSection: some View {
        Section {
            if !pendingImages.isEmpty && !isParsing {
                HStack {
                    Text("已選取 \(pendingImages.count) 張新照片")
                    Spacer()
                    Button("開始解析") {
                        startParsingPendingImages()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }

            if let parseStatus {
                HStack {
                    if isParsing {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(parseStatus)
                        .font(.subheadline)
                        .foregroundStyle(isParsing ? Color.secondary : Color.green)
                }
            }
        }
    }

    // MARK: - Pending Items Review

    private var pendingItemsReviewSection: some View {
        Section {
            ForEach(Array(pendingParsedItems.enumerated()), id: \.offset) { index, item in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.itemName)
                            .font(.subheadline)
                            .fontWeight(.medium)
                        if !item.itemNameEN.isEmpty {
                            Text(item.itemNameEN)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    Spacer()
                    Text(item.valueString)
                        .font(.subheadline)
                        .foregroundStyle(item.status.color)
                    if !item.unit.isEmpty {
                        Text(item.unit)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        pendingParsedItems.remove(at: index)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 16) {
                Button("全部加入") {
                    addPendingItemsToReport()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("捨棄") {
                    pendingParsedItems = []
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity)
        } header: {
            Label("待確認項目（\(pendingParsedItems.count) 項）", systemImage: "checklist")
                .foregroundStyle(.orange)
        }
    }

    private func addPendingItemsToReport() {
        for normalized in pendingParsedItems {
            let alreadyExists = report.items.contains { $0.itemName == normalized.itemName }
            if alreadyExists { continue }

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
        pendingParsedItems = []
        try? modelContext.save()
    }

    // MARK: - Notes

    private var notesSection: some View {
        Section("備註") {
            TextEditor(text: $report.notes)
                .frame(minHeight: 80)
                .onChange(of: report.notes) { _, _ in
                    try? modelContext.save()
                }
        }
    }

    // MARK: - PDF Export

    private func preparePDF() {
        let data = HealthReportPDFRenderer.render(report: report)
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd"
        let dateStr = dateFormatter.string(from: report.reportDate)
        let fileName = "\(report.hospitalName)_\(dateStr).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try? data.write(to: url)
        pdfExportURL = url
    }

    // MARK: - Delete

    private func deleteItems(from items: [HealthItem], at offsets: IndexSet) {
        for index in offsets {
            let item = items[index]
            report.items.removeAll { $0.id == item.id }
            modelContext.delete(item)
        }
        try? modelContext.save()
    }

    // MARK: - Actions

    private func loadAndAppendImages(from items: [PhotosPickerItem]) async {
        var loaded: [Data] = []
        for item in items {
            if let data = try? await item.loadTransferable(type: Data.self) {
                loaded.append(data)
            }
        }
        selectedPhotosItems = []
        pendingImages.append(contentsOf: loaded)
        startParsingPendingImages()
    }

    private func startParsingPendingImages() {
        guard let service = llmManager.currentService else {
            parseStatus = String(localized: "請先至設定頁面配置 LLM API 金鑰。")
            return
        }
        guard !pendingImages.isEmpty else { return }

        isParsing = true
        parseStatus = nil

        let imagesToParse = pendingImages
        pendingImages = []

        Task {
            do {
                var allParsedItems: [ParsedHealthItem] = []

                for (index, imageData) in imagesToParse.enumerated() {
                    parseStatus = String(localized: "正在解析第 \(index + 1)/\(imagesToParse.count) 張...")

                    let processedData = ImageProcessingService.processForLLM(imageData) ?? imageData

                    let systemMessage = LLMChatMessage(
                        role: .system,
                        text: HealthReportParsingPrompt.buildPrompt()
                    )
                    let userMessage = LLMChatMessage(
                        role: .user,
                        content: [
                            .text(String(localized: "請解析這張健康檢查報告圖片（第 \(index + 1) 頁，共 \(imagesToParse.count) 頁）。")),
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

                    // 若醫院名稱之前是「未知」，用新解析到的更新
                    if report.hospitalName == "未知", parsed.safeHospitalName != "未知" {
                        report.hospitalName = parsed.safeHospitalName
                    }

                    allParsedItems.append(contentsOf: parsed.safeItems)
                }

                // 正規化並過濾已存在的項目
                let normalizedItems = HealthItemNormalizer.normalize(allParsedItems)
                let newItems = normalizedItems.filter { normalized in
                    !report.items.contains { $0.itemName == normalized.itemName }
                }

                pendingParsedItems = newItems
                parseStatus = newItems.isEmpty ? String(localized: "沒有新項目。") : String(localized: "解析完成，請確認 \(newItems.count) 項新項目。")
            } catch {
                parseStatus = String(localized: "解析失敗：\(error.localizedDescription)")
            }

            isParsing = false
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            if url.startAccessingSecurityScopedResource() {
                defer { url.stopAccessingSecurityScopedResource() }

                let ext = url.pathExtension.lowercased()
                if ext == "pdf" {
                    if let data = try? Data(contentsOf: url) {
                        let pages = PDFImportService.renderPages(from: data)
                        let images = pages.compactMap { $0.jpegData(compressionQuality: 0.8) }
                        pendingImages.append(contentsOf: images)
                        startParsingPendingImages()
                    }
                } else {
                    if let text = try? String(contentsOf: url, encoding: .utf8) {
                        startParsingTextContent(text)
                    }
                }
            }
        case .failure(let error):
            parseStatus = String(localized: "檔案讀取失敗：\(error.localizedDescription)")
        }
    }

    private func startParsingTextContent(_ text: String) {
        guard let service = llmManager.currentService else {
            parseStatus = String(localized: "請先至設定頁面配置 LLM API 金鑰。")
            return
        }

        isParsing = true
        parseStatus = String(localized: "正在解析文字檔...")

        Task {
            do {
                let systemMessage = LLMChatMessage(
                    role: .system,
                    text: HealthReportParsingPrompt.buildPrompt()
                )
                let userMessage = LLMChatMessage(
                    role: .user,
                    text: String(localized: "請解析以下健康檢查報告內容：") + "\n\n\(text)"
                )
                let request = LLMRequest(
                    messages: [systemMessage, userMessage],
                    model: llmManager.currentModel,
                    temperature: 0.1,
                    responseFormat: .json
                )

                let response = try await service.sendRequest(request)
                let parsed = try cleanAndDecode(response.content)

                if report.hospitalName == "未知", parsed.safeHospitalName != "未知" {
                    report.hospitalName = parsed.safeHospitalName
                }

                let normalizedItems = HealthItemNormalizer.normalize(parsed.safeItems)
                let newItems = normalizedItems.filter { normalized in
                    !report.items.contains { $0.itemName == normalized.itemName }
                }

                pendingParsedItems = newItems
                parseStatus = newItems.isEmpty ? String(localized: "沒有新項目。") : String(localized: "解析完成，請確認 \(newItems.count) 項新項目。")
            } catch {
                parseStatus = String(localized: "解析失敗：\(error.localizedDescription)")
            }

            isParsing = false
        }
    }

    private func cleanAndDecode(_ raw: String) throws -> ParsedReport {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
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
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: HealthReport.self, configurations: config)

    let report = HealthReport(
        reportDate: Date(),
        year: 2025,
        hospitalName: "台大醫院",
        sourceType: .photo,
        notes: "年度健檢"
    )
    container.mainContext.insert(report)

    return NavigationStack {
        ReportDetailView(report: report)
    }
    .modelContainer(container)
    .environment(LLMServiceManager())
}
