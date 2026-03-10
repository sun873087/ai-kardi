import Foundation

// MARK: - Catalog Entry

struct CatalogEntry {
    let canonicalName: String
    let canonicalNameEN: String
    let category: HealthItemCategory
    let sortOrder: Int
    let aliases: [String]
}

// MARK: - Health Item Catalog

enum HealthItemCatalog {

    // MARK: - Catalog Data

    static let entries: [CatalogEntry] = [
        // ── 血液常規 (bloodRoutine) ──
        CatalogEntry(canonicalName: "白血球", canonicalNameEN: "WBC", category: .bloodRoutine, sortOrder: 10,
                     aliases: ["白血球計數", "白血球數", "White Blood Cell", "WBC", "Leukocyte"]),
        CatalogEntry(canonicalName: "紅血球", canonicalNameEN: "RBC", category: .bloodRoutine, sortOrder: 20,
                     aliases: ["紅血球計數", "紅血球數", "Red Blood Cell", "RBC", "Erythrocyte"]),
        CatalogEntry(canonicalName: "血紅素", canonicalNameEN: "Hb", category: .bloodRoutine, sortOrder: 30,
                     aliases: ["血紅蛋白", "血色素", "Hemoglobin", "Hb", "HGB", "Hgb"]),
        CatalogEntry(canonicalName: "血球容積比", canonicalNameEN: "Hct", category: .bloodRoutine, sortOrder: 40,
                     aliases: ["血比容", "紅血球壓積", "Hematocrit", "Hct", "HCT", "PCV"]),
        CatalogEntry(canonicalName: "平均紅血球容積", canonicalNameEN: "MCV", category: .bloodRoutine, sortOrder: 50,
                     aliases: ["MCV", "Mean Corpuscular Volume"]),
        CatalogEntry(canonicalName: "平均紅血球血紅素", canonicalNameEN: "MCH", category: .bloodRoutine, sortOrder: 60,
                     aliases: ["MCH", "Mean Corpuscular Hemoglobin"]),
        CatalogEntry(canonicalName: "平均紅血球血紅素濃度", canonicalNameEN: "MCHC", category: .bloodRoutine, sortOrder: 70,
                     aliases: ["MCHC", "Mean Corpuscular Hemoglobin Concentration"]),
        CatalogEntry(canonicalName: "紅血球分佈寬度", canonicalNameEN: "RDW", category: .bloodRoutine, sortOrder: 80,
                     aliases: ["RDW", "RDW-CV", "Red Cell Distribution Width"]),
        CatalogEntry(canonicalName: "血小板", canonicalNameEN: "PLT", category: .bloodRoutine, sortOrder: 90,
                     aliases: ["血小板計數", "血小板數", "Platelet", "PLT", "Plt"]),
        CatalogEntry(canonicalName: "平均血小板容積", canonicalNameEN: "MPV", category: .bloodRoutine, sortOrder: 100,
                     aliases: ["MPV", "Mean Platelet Volume"]),
        CatalogEntry(canonicalName: "嗜中性球", canonicalNameEN: "Neutrophil", category: .bloodRoutine, sortOrder: 110,
                     aliases: ["嗜中性白血球", "中性球", "中性粒細胞", "Neutrophil", "Neut", "Seg", "NEUT%", "Neutrophil%"]),
        CatalogEntry(canonicalName: "淋巴球", canonicalNameEN: "Lymphocyte", category: .bloodRoutine, sortOrder: 120,
                     aliases: ["淋巴細胞", "Lymphocyte", "Lymph", "LYM", "LYMPH%", "Lymphocyte%"]),
        CatalogEntry(canonicalName: "單核球", canonicalNameEN: "Monocyte", category: .bloodRoutine, sortOrder: 130,
                     aliases: ["單核細胞", "Monocyte", "Mono", "MONO%", "Monocyte%"]),
        CatalogEntry(canonicalName: "嗜酸性球", canonicalNameEN: "Eosinophil", category: .bloodRoutine, sortOrder: 140,
                     aliases: ["嗜酸性白血球", "酸性球", "嗜伊紅血球", "Eosinophil", "Eosino", "EOS", "Eosinophil%"]),
        CatalogEntry(canonicalName: "嗜鹼性球", canonicalNameEN: "Basophil", category: .bloodRoutine, sortOrder: 150,
                     aliases: ["嗜鹼性白血球", "鹼性球", "Basophil", "Baso", "BASO", "Basophil%"]),

        // ── 肝功能 (liverFunction) ──
        CatalogEntry(canonicalName: "麩草酸轉氨酶", canonicalNameEN: "AST (GOT)", category: .liverFunction, sortOrder: 10,
                     aliases: ["GOT", "AST", "SGOT", "麩胺酸草醋酸轉氨基酶", "天門冬胺酸轉氨酶", "Aspartate Aminotransferase"]),
        CatalogEntry(canonicalName: "麩丙酮酸轉氨酶", canonicalNameEN: "ALT (GPT)", category: .liverFunction, sortOrder: 20,
                     aliases: ["GPT", "ALT", "SGPT", "麩胺酸丙酮酸轉氨基酶", "丙胺酸轉氨酶", "Alanine Aminotransferase"]),
        CatalogEntry(canonicalName: "γ-乙醯轉移酶", canonicalNameEN: "γ-GT", category: .liverFunction, sortOrder: 30,
                     aliases: ["γ-GT", "GGT", "r-GT", "γGT", "Gamma-GT", "Gamma-Glutamyl Transferase", "丙麩氨轉肽酶"]),
        CatalogEntry(canonicalName: "鹼性磷酸酶", canonicalNameEN: "ALP", category: .liverFunction, sortOrder: 40,
                     aliases: ["ALP", "Alk-P", "ALK", "Alkaline Phosphatase"]),
        CatalogEntry(canonicalName: "總蛋白", canonicalNameEN: "TP", category: .liverFunction, sortOrder: 50,
                     aliases: ["Total Protein", "TP", "血清總蛋白"]),
        CatalogEntry(canonicalName: "白蛋白", canonicalNameEN: "Albumin", category: .liverFunction, sortOrder: 60,
                     aliases: ["ALB", "Albumin", "白蛋白/球蛋白"]),
        CatalogEntry(canonicalName: "球蛋白", canonicalNameEN: "Globulin", category: .liverFunction, sortOrder: 70,
                     aliases: ["Globulin", "GLO"]),
        CatalogEntry(canonicalName: "白蛋白/球蛋白比", canonicalNameEN: "A/G Ratio", category: .liverFunction, sortOrder: 80,
                     aliases: ["A/G", "A/G比", "A/G Ratio", "白球比"]),
        CatalogEntry(canonicalName: "總膽紅素", canonicalNameEN: "T-Bil", category: .liverFunction, sortOrder: 90,
                     aliases: ["T-Bil", "T-BIL", "Total Bilirubin", "總膽紅素值"]),
        CatalogEntry(canonicalName: "直接膽紅素", canonicalNameEN: "D-Bil", category: .liverFunction, sortOrder: 100,
                     aliases: ["D-Bil", "D-BIL", "Direct Bilirubin"]),

        // ── 腎功能 (kidneyFunction) ──
        CatalogEntry(canonicalName: "血尿素氮", canonicalNameEN: "BUN", category: .kidneyFunction, sortOrder: 10,
                     aliases: ["BUN", "尿素氮", "Blood Urea Nitrogen"]),
        CatalogEntry(canonicalName: "肌酸酐", canonicalNameEN: "Creatinine", category: .kidneyFunction, sortOrder: 20,
                     aliases: ["Creatinine", "CRE", "Cr", "肌酐"]),
        CatalogEntry(canonicalName: "腎絲球過濾率", canonicalNameEN: "eGFR", category: .kidneyFunction, sortOrder: 30,
                     aliases: ["eGFR", "GFR", "腎絲球濾過率", "Estimated GFR", "腎小球過濾率"]),
        CatalogEntry(canonicalName: "尿酸", canonicalNameEN: "Uric Acid", category: .kidneyFunction, sortOrder: 40,
                     aliases: ["UA", "Uric Acid", "尿酸值"]),
        CatalogEntry(canonicalName: "鈉", canonicalNameEN: "Na", category: .kidneyFunction, sortOrder: 50,
                     aliases: ["Na", "Sodium", "血鈉"]),
        CatalogEntry(canonicalName: "鉀", canonicalNameEN: "K", category: .kidneyFunction, sortOrder: 60,
                     aliases: ["K", "Potassium", "血鉀"]),
        CatalogEntry(canonicalName: "氯", canonicalNameEN: "Cl", category: .kidneyFunction, sortOrder: 70,
                     aliases: ["Cl", "Chloride", "血氯"]),
        CatalogEntry(canonicalName: "鈣", canonicalNameEN: "Ca", category: .kidneyFunction, sortOrder: 80,
                     aliases: ["Ca", "Calcium", "血鈣"]),
        CatalogEntry(canonicalName: "磷", canonicalNameEN: "P", category: .kidneyFunction, sortOrder: 90,
                     aliases: ["P", "Phosphorus", "血磷", "無機磷"]),

        // ── 血糖 (bloodSugar) ──
        CatalogEntry(canonicalName: "飯前血糖", canonicalNameEN: "Fasting Glucose", category: .bloodSugar, sortOrder: 10,
                     aliases: ["空腹血糖", "AC Sugar", "AC", "FPG", "Fasting Glucose", "GLU-AC", "飯前血糖值", "血糖（飯前）"]),
        CatalogEntry(canonicalName: "飯後血糖", canonicalNameEN: "Postprandial Glucose", category: .bloodSugar, sortOrder: 20,
                     aliases: ["PC Sugar", "PC", "PPG", "Postprandial Glucose", "GLU-PC", "飯後血糖值", "血糖（飯後）"]),
        CatalogEntry(canonicalName: "糖化血色素", canonicalNameEN: "HbA1c", category: .bloodSugar, sortOrder: 30,
                     aliases: ["HbA1c", "A1C", "A1c", "Glycated Hemoglobin", "醣化血色素"]),
        CatalogEntry(canonicalName: "胰島素", canonicalNameEN: "Insulin", category: .bloodSugar, sortOrder: 40,
                     aliases: ["Insulin", "Fasting Insulin", "空腹胰島素"]),

        // ── 血脂 (bloodLipid) ──
        CatalogEntry(canonicalName: "總膽固醇", canonicalNameEN: "T-CHO", category: .bloodLipid, sortOrder: 10,
                     aliases: ["TC", "T-CHO", "Total Cholesterol", "膽固醇", "總膽固醇值"]),
        CatalogEntry(canonicalName: "三酸甘油酯", canonicalNameEN: "TG", category: .bloodLipid, sortOrder: 20,
                     aliases: ["TG", "Triglyceride", "三酸甘油脂"]),
        CatalogEntry(canonicalName: "高密度膽固醇", canonicalNameEN: "HDL-C", category: .bloodLipid, sortOrder: 30,
                     aliases: ["HDL", "HDL-C", "HDL Cholesterol", "高密度脂蛋白", "高密度脂蛋白膽固醇"]),
        CatalogEntry(canonicalName: "低密度膽固醇", canonicalNameEN: "LDL-C", category: .bloodLipid, sortOrder: 40,
                     aliases: ["LDL", "LDL-C", "LDL Cholesterol", "低密度脂蛋白", "低密度脂蛋白膽固醇"]),
        CatalogEntry(canonicalName: "極低密度膽固醇", canonicalNameEN: "VLDL-C", category: .bloodLipid, sortOrder: 50,
                     aliases: ["VLDL", "VLDL-C", "Very Low Density Lipoprotein"]),
        CatalogEntry(canonicalName: "膽固醇/高密度膽固醇比", canonicalNameEN: "TC/HDL Ratio", category: .bloodLipid, sortOrder: 60,
                     aliases: ["TC/HDL", "T-CHO/HDL", "膽固醇比值"]),

        // ── 甲狀腺 (thyroid) ──
        CatalogEntry(canonicalName: "甲狀腺刺激素", canonicalNameEN: "TSH", category: .thyroid, sortOrder: 10,
                     aliases: ["TSH", "Thyroid Stimulating Hormone", "促甲狀腺素"]),
        CatalogEntry(canonicalName: "游離甲狀腺素", canonicalNameEN: "Free T4", category: .thyroid, sortOrder: 20,
                     aliases: ["Free T4", "FT4", "游離T4", "Thyroxine Free"]),
        CatalogEntry(canonicalName: "游離三碘甲狀腺素", canonicalNameEN: "Free T3", category: .thyroid, sortOrder: 30,
                     aliases: ["Free T3", "FT3", "游離T3", "Triiodothyronine Free"]),
        CatalogEntry(canonicalName: "甲狀腺素", canonicalNameEN: "T4", category: .thyroid, sortOrder: 40,
                     aliases: ["T4", "Thyroxine", "甲狀腺素T4"]),
        CatalogEntry(canonicalName: "三碘甲狀腺素", canonicalNameEN: "T3", category: .thyroid, sortOrder: 50,
                     aliases: ["T3", "Triiodothyronine", "三碘甲狀腺原氨酸"]),

        // ── 尿液檢查 (urinalysis) ──
        CatalogEntry(canonicalName: "尿液酸鹼度", canonicalNameEN: "Urine pH", category: .urinalysis, sortOrder: 10,
                     aliases: ["Urine pH", "尿液pH", "酸鹼值"]),
        CatalogEntry(canonicalName: "尿比重", canonicalNameEN: "Urine SG", category: .urinalysis, sortOrder: 20,
                     aliases: ["SG", "Specific Gravity", "比重"]),
        CatalogEntry(canonicalName: "尿蛋白", canonicalNameEN: "Urine Protein", category: .urinalysis, sortOrder: 30,
                     aliases: ["Urine Protein", "PRO", "蛋白質"]),
        CatalogEntry(canonicalName: "尿糖", canonicalNameEN: "Urine Glucose", category: .urinalysis, sortOrder: 40,
                     aliases: ["Urine Glucose", "GLU", "尿中葡萄糖"]),
        CatalogEntry(canonicalName: "尿潛血", canonicalNameEN: "Urine OB", category: .urinalysis, sortOrder: 50,
                     aliases: ["OB", "Occult Blood", "潛血反應", "尿血"]),
        CatalogEntry(canonicalName: "尿膽紅素", canonicalNameEN: "Urine Bilirubin", category: .urinalysis, sortOrder: 60,
                     aliases: ["Urine BIL", "BIL", "膽紅素"]),
        CatalogEntry(canonicalName: "尿膽素原", canonicalNameEN: "Urobilinogen", category: .urinalysis, sortOrder: 70,
                     aliases: ["URO", "Urobilinogen", "尿膽原"]),
        CatalogEntry(canonicalName: "酮體", canonicalNameEN: "Ketone", category: .urinalysis, sortOrder: 80,
                     aliases: ["KET", "Ketone", "尿酮體"]),
        CatalogEntry(canonicalName: "亞硝酸鹽", canonicalNameEN: "Nitrite", category: .urinalysis, sortOrder: 90,
                     aliases: ["NIT", "Nitrite"]),
        CatalogEntry(canonicalName: "白血球酯酶", canonicalNameEN: "Leukocyte Esterase", category: .urinalysis, sortOrder: 100,
                     aliases: ["LEU", "Leukocyte Esterase", "白血球脂酶"]),
        CatalogEntry(canonicalName: "尿沉渣紅血球", canonicalNameEN: "Urine RBC", category: .urinalysis, sortOrder: 110,
                     aliases: ["Urine RBC", "尿紅血球", "紅血球(/HPF)"]),
        CatalogEntry(canonicalName: "尿沉渣白血球", canonicalNameEN: "Urine WBC", category: .urinalysis, sortOrder: 120,
                     aliases: ["Urine WBC", "尿白血球", "白血球(/HPF)"]),
        CatalogEntry(canonicalName: "上皮細胞", canonicalNameEN: "Epithelial Cell", category: .urinalysis, sortOrder: 130,
                     aliases: ["Epithelial Cell", "EPI", "上皮細胞(/HPF)"]),

        // ── 代謝 (metabolic) ──
        CatalogEntry(canonicalName: "鐵", canonicalNameEN: "Fe", category: .metabolic, sortOrder: 10,
                     aliases: ["Fe", "Iron", "血鐵", "血清鐵"]),
        CatalogEntry(canonicalName: "鐵蛋白", canonicalNameEN: "Ferritin", category: .metabolic, sortOrder: 20,
                     aliases: ["Ferritin", "血清鐵蛋白"]),
        CatalogEntry(canonicalName: "維生素D", canonicalNameEN: "Vitamin D", category: .metabolic, sortOrder: 30,
                     aliases: ["Vit D", "25-OH Vitamin D", "25(OH)D", "維他命D"]),
        CatalogEntry(canonicalName: "維生素B12", canonicalNameEN: "Vitamin B12", category: .metabolic, sortOrder: 40,
                     aliases: ["Vit B12", "B12", "維他命B12"]),
        CatalogEntry(canonicalName: "葉酸", canonicalNameEN: "Folate", category: .metabolic, sortOrder: 50,
                     aliases: ["Folate", "Folic Acid"]),
        CatalogEntry(canonicalName: "C-反應蛋白", canonicalNameEN: "CRP", category: .metabolic, sortOrder: 60,
                     aliases: ["CRP", "C-Reactive Protein", "hs-CRP", "高敏感度C反應蛋白"]),
        CatalogEntry(canonicalName: "乳酸脫氫酶", canonicalNameEN: "LDH", category: .metabolic, sortOrder: 70,
                     aliases: ["LDH", "Lactate Dehydrogenase"]),
        CatalogEntry(canonicalName: "肌酸激酶", canonicalNameEN: "CK", category: .metabolic, sortOrder: 80,
                     aliases: ["CK", "CPK", "Creatine Kinase"]),
        CatalogEntry(canonicalName: "同半胱胺酸", canonicalNameEN: "Homocysteine", category: .metabolic, sortOrder: 90,
                     aliases: ["Homocysteine", "HCY", "同型半胱氨酸"]),

        // ── 腫瘤標記 (tumor) ──
        CatalogEntry(canonicalName: "甲型胎兒蛋白", canonicalNameEN: "AFP", category: .tumor, sortOrder: 10,
                     aliases: ["AFP", "Alpha-Fetoprotein", "胎兒蛋白"]),
        CatalogEntry(canonicalName: "癌胚抗原", canonicalNameEN: "CEA", category: .tumor, sortOrder: 20,
                     aliases: ["CEA", "Carcinoembryonic Antigen"]),
        CatalogEntry(canonicalName: "攝護腺特異抗原", canonicalNameEN: "PSA", category: .tumor, sortOrder: 30,
                     aliases: ["PSA", "Prostate-Specific Antigen", "前列腺特異抗原"]),
        CatalogEntry(canonicalName: "CA-125", canonicalNameEN: "CA-125", category: .tumor, sortOrder: 40,
                     aliases: ["CA-125", "CA125", "Cancer Antigen 125"]),
        CatalogEntry(canonicalName: "CA-199", canonicalNameEN: "CA 19-9", category: .tumor, sortOrder: 50,
                     aliases: ["CA-199", "CA19-9", "CA 19-9", "Cancer Antigen 19-9"]),
        CatalogEntry(canonicalName: "CA-153", canonicalNameEN: "CA 15-3", category: .tumor, sortOrder: 60,
                     aliases: ["CA-153", "CA15-3", "CA 15-3", "Cancer Antigen 15-3"]),
    ]

    // MARK: - Lookup

    /// 根據項目名稱、英文名稱、分類找到最佳匹配的 CatalogEntry
    static func findMatch(itemName: String, itemNameEN: String = "", category: HealthItemCategory? = nil) -> CatalogEntry? {
        let name = itemName.trimmingCharacters(in: .whitespaces)
        let nameEN = itemNameEN.trimmingCharacters(in: .whitespaces)

        // 決定搜尋範圍
        let candidates: [CatalogEntry]
        if let category {
            candidates = entries.filter { $0.category == category }
        } else {
            candidates = entries
        }

        // 1. 精確匹配 canonicalName / canonicalNameEN
        if let exact = candidates.first(where: {
            $0.canonicalName == name || $0.canonicalNameEN.caseInsensitiveCompare(nameEN) == .orderedSame
        }) {
            return exact
        }

        // 2. 精確別名匹配（不區分大小寫）
        if let alias = candidates.first(where: {
            $0.aliases.contains(where: { a in a.caseInsensitiveCompare(name) == .orderedSame }) ||
            (!nameEN.isEmpty && $0.aliases.contains(where: { a in a.caseInsensitiveCompare(nameEN) == .orderedSame }))
        }) {
            return alias
        }

        // 3. 擴大搜尋範圍（不限 category）
        if category != nil {
            if let fallback = findMatch(itemName: itemName, itemNameEN: itemNameEN, category: nil) {
                return fallback
            }
        }

        // 4. 包含匹配（中文名稱，雙方至少 2 個字以避免單字誤配）
        if name.count >= 2 {
            if let contains = entries.first(where: {
                ($0.canonicalName.count >= 2 && ($0.canonicalName.contains(name) || name.contains($0.canonicalName))) ||
                $0.aliases.contains(where: { a in
                    a.count >= 2 && (a.localizedCaseInsensitiveContains(name) || name.localizedCaseInsensitiveContains(a))
                })
            }) {
                return contains
            }
        }

        // 5. 英文包含匹配（雙方至少 3 個字元以避免 Fe/K/P/Na 等短縮寫誤配）
        if nameEN.count >= 3 {
            if let containsEN = entries.first(where: {
                ($0.canonicalNameEN.count >= 3 && ($0.canonicalNameEN.localizedCaseInsensitiveContains(nameEN) || nameEN.localizedCaseInsensitiveContains($0.canonicalNameEN))) ||
                $0.aliases.contains(where: { a in
                    a.count >= 3 && (a.localizedCaseInsensitiveContains(nameEN) || nameEN.localizedCaseInsensitiveContains(a))
                })
            }) {
                return containsEN
            }
        }

        return nil
    }
}
