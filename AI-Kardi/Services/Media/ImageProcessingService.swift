import UIKit

// MARK: - Image Processing Service

struct ImageProcessingService {

    /// 處理圖片以供 LLM 使用：修正方向、縮放至最大 2048px、壓縮為 JPEG。
    static func processForLLM(_ imageData: Data) -> Data? {
        guard let originalImage = UIImage(data: imageData) else { return nil }

        // 修正圖片方向
        let fixedImage = fixOrientation(originalImage)

        // 縮放至最大 1024px（長邊），減少 base64 大小避免斷線
        let resizedImage = resizeToMaxDimension(fixedImage, maxDimension: 1024)

        // 壓縮為 JPEG（品質 0.5）
        return resizedImage.jpegData(compressionQuality: 0.5)
    }

    // MARK: - Private Helpers

    /// 修正圖片方向，確保 imageOrientation 為 .up。
    private static func fixOrientation(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }

        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in
            image.draw(at: .zero)
        }
    }

    /// 縮放圖片，使最長邊不超過指定像素。
    private static func resizeToMaxDimension(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let width = image.size.width
        let height = image.size.height
        let longestSide = max(width, height)

        guard longestSide > maxDimension else { return image }

        let scale = maxDimension / longestSide
        let newSize = CGSize(
            width: width * scale,
            height: height * scale
        )

        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
