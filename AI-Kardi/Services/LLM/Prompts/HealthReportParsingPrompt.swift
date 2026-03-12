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

    /// Hardcoded fallback（當 Bundle .txt 也不可用時）
    static let fallbackPrompt = """
        你是一位專業的醫療健康報告解析助手。請仔細分析使用者提供的健康檢查報告圖片，並將所有檢驗項目擷取為結構化的 JSON 資料。

        ## 解析規則

        1. **醫院名稱**：從報告中辨識出醫療機構名稱。若無法辨識，填入 "未知"。
        2. **報告日期**：擷取報告日期，格式為 YYYY-MM-DD。若無法辨識，填入今天的日期。
        3. **檢驗項目**：逐一擷取每個檢驗項目的以下資訊：
           - `itemName`：項目中文名稱
           - `itemNameEN`：項目英文名稱或國際通用醫學縮寫（如 WBC, RBC, ALT, AST, HbA1c, TSH 等）。若報告中無英文名稱，請根據醫學知識補充縮寫。
           - `category`：項目分類，必須為以下其中之一：
             - `bloodRoutine`（血液常規）
             - `liverFunction`（肝功能）
             - `kidneyFunction`（腎功能）
             - `bloodSugar`（血糖）
             - `bloodLipid`（血脂）
             - `thyroid`（甲狀腺）
             - `urinalysis`（尿液檢查）
             - `metabolic`（代謝）
             - `tumor`（腫瘤標記）
             - `other`（其他）
           - `value`：數值型結果（若為非數值結果則填入 null）
           - `valueString`：結果的原始字串表示
           - `unit`：單位
           - `referenceRange`：參考範圍（原始字串）
           - `status`：狀態判斷，必須為以下其中之一：
             - `normal`（正常）
             - `abnormalHigh`（偏高）
             - `abnormalLow`（偏低）
             - `critical`（危急值）

        ## 注意事項

        - 請務必以**繁體中文**回覆。
        - 若報告中已標註異常（如箭頭、星號、H/L 標記），請據此判斷 status。
        - 若報告未標註但數值超出參考範圍，請自行判斷 status。
        - 請確保回傳的是**合法的 JSON 格式**，不要包含任何額外文字或 markdown 標記。

        ## 回傳格式

        請嚴格按照以下 JSON 結構回傳：

        {
          "hospitalName": "醫院名稱",
          "reportDate": "YYYY-MM-DD",
          "items": [
            {
              "itemName": "項目中文名",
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
