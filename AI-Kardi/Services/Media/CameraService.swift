import UIKit

// MARK: - Camera Service

struct CameraService {

    /// 壓縮圖片至指定的最大檔案大小（KB）。
    /// 實際的相機/相簿選取由 SwiftUI 的 PhotosPicker 處理。
    static func compressImage(_ image: UIImage, maxSizeKB: Int = 500) -> Data? {
        let maxBytes = maxSizeKB * 1024

        // 先嘗試高品質壓縮
        var compressionQuality: CGFloat = 0.9
        let minQuality: CGFloat = 0.1
        let step: CGFloat = 0.1

        while compressionQuality >= minQuality {
            guard let data = image.jpegData(compressionQuality: compressionQuality) else {
                return nil
            }
            if data.count <= maxBytes {
                return data
            }
            compressionQuality -= step
        }

        // 若最低品質仍超過大小限制，嘗試縮小圖片
        let scaleFactor = sqrt(Double(maxBytes) / Double(image.jpegData(compressionQuality: minQuality)?.count ?? maxBytes))
        let newSize = CGSize(
            width: image.size.width * CGFloat(scaleFactor),
            height: image.size.height * CGFloat(scaleFactor)
        )

        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resizedImage = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }

        return resizedImage.jpegData(compressionQuality: minQuality)
    }
}
