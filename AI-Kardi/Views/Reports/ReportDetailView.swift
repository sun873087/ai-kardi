import SwiftUI
import SwiftData
import PhotosUI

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

    private var groupedItems: [(category: HealthItemCategory, items: [HealthItem])] {
        let dict = Dictionary(grouping: report.items, by: \.category)
        return HealthItemCategory.allCases.compactMap { category in
            guard let items = dict[category], !items.isEmpty else { return nil }
            return (category: category, items: items.sorted { $0.itemName < $1.itemName })
        }
    }

    var body: some View {
        List {
            headerSection

            if !pendingImages.isEmpty || isParsing {
                addPhotosStatusSection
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
                } label: {
                    Label("追加照片", systemImage: "plus.circle")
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
        .overlay {
            if isParsing {
                LoadingOverlay(message: parseStatus ?? "正在解析...")
            }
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
        Text(report.sourceType == .pdf ? "PDF" : "照片")
            .font(.caption)
            .fontWeight(.semibold)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(report.sourceType == .pdf ? Color.blue.opacity(0.15) : Color.green.opacity(0.15))
            .foregroundStyle(report.sourceType == .pdf ? .blue : .green)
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
            parseStatus = "請先至設定頁面配置 LLM API 金鑰。"
            return
        }
        guard !pendingImages.isEmpty else { return }

        isParsing = true
        parseStatus = nil

        let imagesToParse = pendingImages
        pendingImages = []

        Task {
            var newItemCount = 0
            do {
                for (index, imageData) in imagesToParse.enumerated() {
                    parseStatus = "正在解析第 \(index + 1)/\(imagesToParse.count) 張..."

                    let processedData = ImageProcessingService.processForLLM(imageData) ?? imageData

                    let systemMessage = LLMChatMessage(
                        role: .system,
                        text: HealthReportParsingPrompt.buildPrompt()
                    )
                    let userMessage = LLMChatMessage(
                        role: .user,
                        content: [
                            .text("請解析這張健康檢查報告圖片（第 \(index + 1) 頁，共 \(imagesToParse.count) 頁）。"),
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

                    for parsedItem in parsed.safeItems {
                        // 避免重複：檢查項目名稱是否已存在
                        let alreadyExists = report.items.contains { $0.itemName == parsedItem.safeItemName }
                        if alreadyExists { continue }

                        let category = HealthItemCategory(rawValue: parsedItem.safeCategory) ?? .other
                        let status = HealthItemStatus(rawValue: parsedItem.safeStatus) ?? .normal

                        let healthItem = HealthItem(
                            itemName: parsedItem.safeItemName,
                            itemNameEN: parsedItem.safeItemNameEN,
                            category: category,
                            value: parsedItem.value,
                            valueString: parsedItem.safeValueString,
                            unit: parsedItem.safeUnit,
                            referenceRange: parsedItem.safeReferenceRange,
                            status: status,
                            report: report
                        )
                        report.items.append(healthItem)
                        newItemCount += 1
                    }
                }

                try? modelContext.save()
                parseStatus = "完成！新增 \(newItemCount) 項檢查項目。"
            } catch {
                parseStatus = "解析失敗：\(error.localizedDescription)"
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
