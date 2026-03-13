import SwiftUI
import SwiftData
import Observation

@Observable
final class ReportUploadViewModel {

    // MARK: - Properties

    var selectedImages: [Data] = []
    var isParsing: Bool = false
    var parseProgress: Double = 0.0
    var error: String?
    var sourceType: ReportSourceType = .photo

    // MARK: - Dependencies

    private let parsingService: ReportParsingService
    private let llmService: LLMServiceProtocol

    // MARK: - Init

    init(parsingService: ReportParsingService, llmService: LLMServiceProtocol) {
        self.parsingService = parsingService
        self.llmService = llmService
    }

    // MARK: - Image Processing

    func processSelectedImages() {
        selectedImages = selectedImages.compactMap { imageData in
            ImageProcessingService.processForLLM(imageData)
        }
    }

    // MARK: - Parse & Save

    func parseAndSave(modelContext: ModelContext) async {
        guard !selectedImages.isEmpty else {
            error = "請先選擇圖片。"
            return
        }

        isParsing = true
        parseProgress = 0.0
        error = nil

        let totalImages = Double(selectedImages.count)

        do {
            for (index, imageData) in selectedImages.enumerated() {
                // Build vision request
                let systemMessage = LLMChatMessage(
                    role: .system,
                    text: HealthReportParsingPrompt.buildPrompt()
                )
                let userMessage = LLMChatMessage(
                    role: .user,
                    content: [
                        .text(String(localized: "請解析這張健康檢查報告圖片。")),
                        .imageData(imageData, mimeType: "image/jpeg"),
                    ]
                )
                let request = LLMRequest(
                    messages: [systemMessage, userMessage],
                    temperature: 0.1,
                    responseFormat: .json
                )

                let response = try await llmService.sendVisionRequest(request)

                // Parse JSON response
                guard let jsonData = response.content.data(using: .utf8) else {
                    throw LLMError.invalidResponse("無法解碼回應內容。")
                }

                let parsedReport = try JSONDecoder().decode(ParsedReport.self, from: jsonData)

                // Create HealthReport
                let dateFormatter = DateFormatter()
                dateFormatter.dateFormat = "yyyy-MM-dd"
                let reportDate = dateFormatter.date(from: parsedReport.safeReportDate) ?? Date()
                let calendar = Calendar.current
                let year = calendar.component(.year, from: reportDate)

                let report = HealthReport(
                    reportDate: reportDate,
                    year: year,
                    hospitalName: parsedReport.safeHospitalName,
                    sourceType: sourceType,
                    originalImageData: imageData
                )

                // Create HealthItems
                for parsedItem in parsedReport.safeItems {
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
                }

                modelContext.insert(report)

                parseProgress = Double(index + 1) / totalImages
            }

            try modelContext.save()
            selectedImages.removeAll()
        } catch {
            self.error = error.localizedDescription
        }

        isParsing = false
    }

    // MARK: - PDF Import

    func importPDF(data: Data) {
        sourceType = .pdf
        let renderedPages = PDFImportService.renderPages(from: data)
        let processedPages = renderedPages.compactMap { $0.jpegData(compressionQuality: 0.7) }
        selectedImages.append(contentsOf: processedPages)
    }
}
