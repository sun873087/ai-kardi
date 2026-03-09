import PDFKit
import UIKit

// MARK: - PDF Import Service

struct PDFImportService {

    /// 從 PDF 資料中擷取所有內嵌的圖片。
    static func extractImages(from pdfData: Data) -> [UIImage] {
        guard let document = PDFDocument(data: pdfData) else { return [] }

        var images: [UIImage] = []

        // 健檢報告 PDF 直接渲染每頁為圖片
        return renderPages(from: pdfData)
    }

    /// 將每個 PDF 頁面渲染為指定 DPI 的 UIImage。
    static func renderPages(from pdfData: Data, dpi: CGFloat = 200) -> [UIImage] {
        guard let document = PDFDocument(data: pdfData) else { return [] }

        let scale = dpi / 72.0
        var images: [UIImage] = []

        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }

            let pageRect = page.bounds(for: .mediaBox)
            let renderSize = CGSize(
                width: pageRect.width * scale,
                height: pageRect.height * scale
            )

            let renderer = UIGraphicsImageRenderer(size: renderSize)
            let image = renderer.image { context in
                let cgContext = context.cgContext

                // 白色背景
                cgContext.setFillColor(UIColor.white.cgColor)
                cgContext.fill(CGRect(origin: .zero, size: renderSize))

                // PDF 座標系統轉換
                cgContext.translateBy(x: 0, y: renderSize.height)
                cgContext.scaleBy(x: scale, y: -scale)

                page.draw(with: .mediaBox, to: cgContext)
            }

            images.append(image)
        }

        return images
    }
}
