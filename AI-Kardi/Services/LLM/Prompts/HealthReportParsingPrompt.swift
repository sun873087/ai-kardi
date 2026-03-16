import Foundation

// MARK: - Codable Structs

struct ParsedReport: Codable {
    let hospitalName: String?
    let reportDate: String?
    let items: [ParsedHealthItem]?

    var safeHospitalName: String { hospitalName ?? "未知" }
    var safeReportDate: String { reportDate ?? "" }
    var safeItems: [ParsedHealthItem] { items ?? [] }
}

struct ParsedHealthItem: Codable {
    let itemName: String?
    let itemNameEN: String?
    let category: String?
    let value: Double?
    let valueString: String?
    let unit: String?
    let referenceRange: String?
    let status: String?

    var safeItemName: String { itemName ?? "未知項目" }
    var safeItemNameEN: String { itemNameEN ?? "" }
    var safeCategory: String { category ?? "other" }
    var safeValueString: String { valueString ?? (value.map { String($0) } ?? "--") }
    var safeUnit: String { unit ?? "" }
    var safeReferenceRange: String { referenceRange ?? "" }
    var safeStatus: String { status ?? "normal" }
}

// MARK: - Prompt Template

enum HealthReportParsingPrompt {

    static func buildPrompt() -> String {
        PromptManager.shared.template(for: .healthReportParsing)
    }

    /// 在既有 prompt 前插入 OCR 結果，讓 LLM 以 OCR 文字為主要參考。
    static func buildPromptWithOCR(ocrText: String, confidence: Float) -> String {
        let base = buildPrompt()
        let ocrSection = """
        ## OCR Pre-processing Results

        The following text was extracted using on-device OCR (average confidence: \(Int(confidence * 100))%):

        ---
        \(ocrText)
        ---

        Use OCR text as PRIMARY reference for item names, values, units, reference ranges.
        Use the image to VERIFY layout/structure, symbols (arrows, H/L markers), and fill gaps.
        If OCR confidence is low (< 50%), rely more on the image.
        If OCR and image conflict, trust the image.

        """
        return ocrSection + base
    }

    /// Hardcoded fallback
    static var fallbackPrompt: String {
        let lang = PromptManager.responseLanguage
        return """
        You are a professional medical health report parsing assistant. Please carefully analyze the health check-up report image provided by the user, and extract all test items into structured JSON data.

        ## Parsing Rules

        1. **Hospital Name**: Identify the medical institution name from the report. If unrecognizable, use "Unknown".
        2. **Report Date**: Extract the report date in YYYY-MM-DD format. If unrecognizable, use today's date.
        3. **Test Items**: Extract the following information for each test item:
           - `itemName`: Item name in \(lang)
           - `itemNameEN`: English name or internationally recognized medical abbreviation (e.g., WBC, RBC, ALT, AST, HbA1c, TSH). If the report lacks an English name, supplement with the appropriate abbreviation.
           - `category`: Must be one of: `bloodRoutine`, `liverFunction`, `kidneyFunction`, `bloodSugar`, `bloodLipid`, `thyroid`, `urinalysis`, `metabolic`, `tumor`, `other`
           - `value`: Numeric result (null if non-numeric)
           - `valueString`: Original string representation
           - `unit`: Unit of measurement
           - `referenceRange`: Reference range (original string)
           - `status`: Must be one of: `normal`, `abnormalHigh`, `abnormalLow`, `critical`

        ## Important Notes

        - The `itemName` field MUST be in **\(lang)**.
        - If the report already marks abnormalities (arrows, asterisks, H/L markers), use those to determine status.
        - If not marked but values fall outside reference range, determine status yourself.
        - Ensure the response is **valid JSON format** with no additional text or markdown markers.

        ## Response Format

        Strictly follow this JSON structure:

        {
          "hospitalName": "Hospital name",
          "reportDate": "YYYY-MM-DD",
          "items": [
            {
              "itemName": "Item name",
              "itemNameEN": "English Name",
              "category": "bloodRoutine",
              "value": 5.2,
              "valueString": "5.2",
              "unit": "mg/dL",
              "referenceRange": "3.5-5.0",
              "status": "abnormalHigh"
            }
          ]
        }
        """
    }
}
