import UIKit

enum HealthReportPDFRenderer {

    static func render(report: HealthReport) -> Data {
        let pageWidth: CGFloat = 595.2   // A4
        let pageHeight: CGFloat = 841.8
        let margin: CGFloat = 40
        let contentWidth = pageWidth - margin * 2

        let renderer = UIGraphicsPDFRenderer(
            bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        )

        return renderer.pdfData { context in
            context.beginPage()
            var y = margin

            // MARK: - Header

            let titleFont = UIFont.boldSystemFont(ofSize: 20)
            let subtitleFont = UIFont.systemFont(ofSize: 12, weight: .medium)
            let bodyFont = UIFont.systemFont(ofSize: 10)
            let headerFont = UIFont.boldSystemFont(ofSize: 13)
            let smallFont = UIFont.systemFont(ofSize: 9)

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: titleFont,
                .foregroundColor: UIColor.black,
            ]
            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: subtitleFont,
                .foregroundColor: UIColor.darkGray,
            ]

            let title = report.hospitalName.isEmpty ? "健康檢查報告" : report.hospitalName
            let titleStr = NSAttributedString(string: title, attributes: titleAttrs)
            titleStr.draw(at: CGPoint(x: margin, y: y))
            y += titleStr.size().height + 4

            let dateFormatter = DateFormatter()
            dateFormatter.dateFormat = "yyyy 年 M 月 d 日"
            let dateLine = "報告日期：\(dateFormatter.string(from: report.reportDate))　　來源：\(sourceTypeName(report.sourceType))"
            let dateStr = NSAttributedString(string: dateLine, attributes: subtitleAttrs)
            dateStr.draw(at: CGPoint(x: margin, y: y))
            y += dateStr.size().height + 2

            let countLine = "共 \(report.items.count) 項檢查項目"
            let countStr = NSAttributedString(string: countLine, attributes: subtitleAttrs)
            countStr.draw(at: CGPoint(x: margin, y: y))
            y += countStr.size().height + 12

            // Divider
            y = drawDivider(at: y, margin: margin, width: contentWidth, context: context)

            // MARK: - Grouped Items

            let grouped = groupedItems(from: report)

            let colWidths: [CGFloat] = [
                contentWidth * 0.28,  // 項目名
                contentWidth * 0.15,  // 數值
                contentWidth * 0.12,  // 單位
                contentWidth * 0.28,  // 參考範圍
                contentWidth * 0.17,  // 狀態
            ]

            for group in grouped {
                // Check page space for header + at least one row
                if y + 50 > pageHeight - margin {
                    context.beginPage()
                    y = margin
                }

                // Category header
                let catAttrs: [NSAttributedString.Key: Any] = [
                    .font: headerFont,
                    .foregroundColor: UIColor.systemBlue,
                ]
                let catStr = NSAttributedString(string: group.category.displayName, attributes: catAttrs)
                catStr.draw(at: CGPoint(x: margin, y: y))
                y += catStr.size().height + 6

                // Table header
                y = drawTableHeader(at: y, margin: margin, colWidths: colWidths, font: smallFont)

                // Rows
                for item in group.items {
                    let rowHeight: CGFloat = 18
                    if y + rowHeight > pageHeight - margin {
                        context.beginPage()
                        y = margin
                        y = drawTableHeader(at: y, margin: margin, colWidths: colWidths, font: smallFont)
                    }

                    let isAbnormal = item.status != .normal
                    if isAbnormal {
                        let bgColor: UIColor = item.status == .critical
                            ? UIColor.systemRed.withAlphaComponent(0.1)
                            : UIColor.systemOrange.withAlphaComponent(0.08)
                        let rect = CGRect(x: margin, y: y, width: contentWidth, height: rowHeight)
                        bgColor.setFill()
                        UIBezierPath(rect: rect).fill()
                    }

                    let rowAttrs: [NSAttributedString.Key: Any] = [
                        .font: bodyFont,
                        .foregroundColor: UIColor.black,
                    ]
                    let statusColor: UIColor = {
                        switch item.status {
                        case .normal: return .darkGray
                        case .abnormalHigh: return .systemOrange
                        case .abnormalLow: return .systemYellow
                        case .critical: return .systemRed
                        }
                    }()
                    let statusAttrs: [NSAttributedString.Key: Any] = [
                        .font: bodyFont,
                        .foregroundColor: statusColor,
                    ]

                    let cells: [(String, [NSAttributedString.Key: Any])] = [
                        (item.itemName, rowAttrs),
                        (item.valueString, rowAttrs),
                        (item.unit, rowAttrs),
                        (item.referenceRange, rowAttrs),
                        (statusDisplayName(item.status), statusAttrs),
                    ]

                    var x = margin
                    for (i, cell) in cells.enumerated() {
                        let str = NSAttributedString(string: cell.0, attributes: cell.1)
                        let drawRect = CGRect(x: x + 2, y: y + 2, width: colWidths[i] - 4, height: rowHeight - 4)
                        str.draw(in: drawRect)
                        x += colWidths[i]
                    }

                    y += rowHeight
                }

                y += 12
            }

            // MARK: - Notes

            if !report.notes.isEmpty {
                if y + 40 > pageHeight - margin {
                    context.beginPage()
                    y = margin
                }

                y = drawDivider(at: y, margin: margin, width: contentWidth, context: context)

                let notesHeaderAttrs: [NSAttributedString.Key: Any] = [
                    .font: headerFont,
                    .foregroundColor: UIColor.black,
                ]
                let notesHeader = NSAttributedString(string: "備註", attributes: notesHeaderAttrs)
                notesHeader.draw(at: CGPoint(x: margin, y: y))
                y += notesHeader.size().height + 4

                let notesAttrs: [NSAttributedString.Key: Any] = [
                    .font: bodyFont,
                    .foregroundColor: UIColor.darkGray,
                ]
                let notesStr = NSAttributedString(string: report.notes, attributes: notesAttrs)
                let maxNotesRect = CGRect(x: margin, y: y, width: contentWidth, height: pageHeight - margin - y)
                notesStr.draw(in: maxNotesRect)
            }
        }
    }

    // MARK: - Helpers

    private static func groupedItems(from report: HealthReport) -> [(category: HealthItemCategory, items: [HealthItem])] {
        let dict = Dictionary(grouping: report.items, by: \.category)
        return HealthItemCategory.allCases.compactMap { category in
            guard let items = dict[category], !items.isEmpty else { return nil }
            return (category: category, items: items.sorted {
                if $0.sortOrder != $1.sortOrder { return $0.sortOrder < $1.sortOrder }
                return $0.itemName < $1.itemName
            })
        }
    }

    private static func drawDivider(at y: CGFloat, margin: CGFloat, width: CGFloat, context: UIGraphicsPDFRendererContext) -> CGFloat {
        UIColor.lightGray.setStroke()
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: margin + width, y: y))
        path.lineWidth = 0.5
        path.stroke()
        return y + 8
    }

    private static func drawTableHeader(at y: CGFloat, margin: CGFloat, colWidths: [CGFloat], font: UIFont) -> CGFloat {
        let headers = ["項目名稱", "數值", "單位", "參考範圍", "狀態"]
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.gray,
        ]
        var x = margin
        for (i, header) in headers.enumerated() {
            let str = NSAttributedString(string: header, attributes: attrs)
            str.draw(at: CGPoint(x: x + 2, y: y))
            x += colWidths[i]
        }
        // Underline
        UIColor.lightGray.setStroke()
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y + 14))
        path.addLine(to: CGPoint(x: margin + colWidths.reduce(0, +), y: y + 14))
        path.lineWidth = 0.3
        path.stroke()
        return y + 16
    }

    private static func sourceTypeName(_ type: ReportSourceType) -> String {
        switch type {
        case .pdf: return "PDF"
        case .photo: return "照片"
        case .file: return "檔案"
        }
    }

    private static func statusDisplayName(_ status: HealthItemStatus) -> String {
        switch status {
        case .normal: return "正常"
        case .abnormalHigh: return "偏高"
        case .abnormalLow: return "偏低"
        case .critical: return "危急"
        }
    }
}
