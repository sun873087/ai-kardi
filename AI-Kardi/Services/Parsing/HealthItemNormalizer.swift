import Foundation

struct NormalizedHealthItem {
    let itemName: String
    let itemNameEN: String
    let category: HealthItemCategory
    let value: Double?
    let valueString: String
    let unit: String
    let referenceRange: String
    let status: HealthItemStatus
    let sortOrder: Int
}

enum HealthItemNormalizer {

    /// 將 LLM 解析出的 ParsedHealthItem 陣列正規化：匹配目錄 → 覆寫為正規名稱 → 指定 sortOrder → 以 canonicalName 去重
    static func normalize(_ items: [ParsedHealthItem]) -> [NormalizedHealthItem] {
        var seen = Set<String>()
        var result: [NormalizedHealthItem] = []

        for item in items {
            let parsedCategory = HealthItemCategory(rawValue: item.safeCategory) ?? .other
            let status = HealthItemStatus(rawValue: item.safeStatus) ?? .normal

            let match = HealthItemCatalog.findMatch(
                itemName: item.safeItemName,
                itemNameEN: item.safeItemNameEN,
                category: parsedCategory
            )

            let canonicalName = match?.canonicalName ?? item.safeItemName
            let canonicalNameEN = match?.canonicalNameEN ?? item.safeItemNameEN
            let category = match?.category ?? parsedCategory
            let sortOrder = match?.sortOrder ?? 9999

            // 去重：同一 canonicalName 只保留第一筆
            let dedupeKey = canonicalName
            guard !seen.contains(dedupeKey) else { continue }
            seen.insert(dedupeKey)

            result.append(NormalizedHealthItem(
                itemName: canonicalName,
                itemNameEN: canonicalNameEN,
                category: category,
                value: item.value,
                valueString: item.safeValueString,
                unit: item.safeUnit,
                referenceRange: item.safeReferenceRange,
                status: status,
                sortOrder: sortOrder
            ))
        }

        return result.sorted { $0.sortOrder < $1.sortOrder }
    }

    /// 針對既有 HealthItem 重新匹配 catalog，更新名稱和排序
    static func renormalize(_ item: HealthItem) {
        let match = HealthItemCatalog.findMatch(
            itemName: item.itemName,
            itemNameEN: item.itemNameEN,
            category: item.category
        )
        if let match {
            item.itemName = match.canonicalName
            item.itemNameEN = match.canonicalNameEN
            item.category = match.category
            item.sortOrder = match.sortOrder
        }
    }
}
