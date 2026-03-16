import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

// MARK: - Document Characteristic

enum DocumentCharacteristic {
    case normal
    case lowContrast
    case dark
    case overExposed
}

// MARK: - Image Enhancement Service

enum ImageEnhancementService {

    private static let context = CIContext()

    /// 分析影像特徵，判斷文件類型。
    static func analyzeCharacteristic(of imageData: Data) -> DocumentCharacteristic {
        guard let ciImage = CIImage(data: imageData) else { return .normal }

        // 計算平均亮度
        let extent = ciImage.extent
        guard let avgFilter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: ciImage,
            kCIInputExtentKey: CIVector(cgRect: extent)
        ]),
        let outputImage = avgFilter.outputImage else {
            return .normal
        }

        var pixel = [UInt8](repeating: 0, count: 4)
        context.render(
            outputImage,
            toBitmap: &pixel,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )

        let r = Float(pixel[0]) / 255.0
        let g = Float(pixel[1]) / 255.0
        let b = Float(pixel[2]) / 255.0
        let brightness = (r + g + b) / 3.0

        // 簡易對比度估計：取樣多點的亮度變異
        // 這裡用平均亮度做粗略判斷
        if brightness < 0.25 {
            return .dark
        } else if brightness > 0.85 {
            return .overExposed
        }

        // 用直方圖判斷對比度
        if let histogram = computeHistogramSpread(ciImage: ciImage, context: context) {
            if histogram < 0.3 {
                return .lowContrast
            }
        }

        return .normal
    }

    /// 增強影像以提高 OCR 辨識率。
    static func enhanceForOCR(_ imageData: Data) -> Data {
        guard let ciImage = CIImage(data: imageData) else { return imageData }

        let characteristic = analyzeCharacteristic(of: imageData)
        let enhanced: CIImage

        switch characteristic {
        case .lowContrast:
            enhanced = applyContrastEnhancement(ciImage)
        case .dark:
            enhanced = applyDarkEnhancement(ciImage)
        case .overExposed:
            enhanced = applyOverExposedCorrection(ciImage)
        case .normal:
            enhanced = applySharpen(ciImage)
        }

        guard let cgImage = context.createCGImage(enhanced, from: enhanced.extent) else {
            return imageData
        }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.9) ?? imageData
    }

    // MARK: - Enhancement Strategies

    /// 低對比：提高對比度 + 銳化
    private static func applyContrastEnhancement(_ image: CIImage) -> CIImage {
        var result = image

        // 提高對比度
        if let colorControls = CIFilter(name: "CIColorControls", parameters: [
            kCIInputImageKey: result,
            "inputContrast": 1.3
        ])?.outputImage {
            result = colorControls
        }

        // 銳化
        result = applySharpen(result)
        return result
    }

    /// 偏暗：增加曝光 + 輕度提高對比
    private static func applyDarkEnhancement(_ image: CIImage) -> CIImage {
        var result = image

        // 增加曝光
        if let exposure = CIFilter(name: "CIExposureAdjust", parameters: [
            kCIInputImageKey: result,
            "inputEV": 1.0
        ])?.outputImage {
            result = exposure
        }

        // 輕度提高對比
        if let colorControls = CIFilter(name: "CIColorControls", parameters: [
            kCIInputImageKey: result,
            "inputContrast": 1.15
        ])?.outputImage {
            result = colorControls
        }

        return result
    }

    /// 過曝：降低曝光
    private static func applyOverExposedCorrection(_ image: CIImage) -> CIImage {
        if let exposure = CIFilter(name: "CIExposureAdjust", parameters: [
            kCIInputImageKey: image,
            "inputEV": -0.5
        ])?.outputImage {
            return exposure
        }
        return image
    }

    /// 僅銳化（適用 normal）
    private static func applySharpen(_ image: CIImage) -> CIImage {
        if let sharpen = CIFilter(name: "CIUnsharpMask", parameters: [
            kCIInputImageKey: image,
            "inputRadius": 1.5,
            "inputIntensity": 0.5
        ])?.outputImage {
            return sharpen
        }
        return image
    }

    // MARK: - Histogram Analysis

    /// 計算直方圖的分佈範圍（0~1），值越低表示對比度越低。
    private static func computeHistogramSpread(ciImage: CIImage, context: CIContext) -> Float? {
        guard let histFilter = CIFilter(name: "CIAreaHistogram", parameters: [
            kCIInputImageKey: ciImage,
            kCIInputExtentKey: CIVector(cgRect: ciImage.extent),
            "inputScale": 1.0,
            "inputCount": 64
        ]),
        let histImage = histFilter.outputImage else {
            return nil
        }

        var histData = [UInt8](repeating: 0, count: 64 * 4)
        context.render(
            histImage,
            toBitmap: &histData,
            rowBytes: 64 * 4,
            bounds: CGRect(x: 0, y: 0, width: 64, height: 1),
            format: .RGBA8,
            colorSpace: CGColorSpaceCreateDeviceRGB()
        )

        // 取 R 通道代表亮度分佈
        var firstNonZero = 64
        var lastNonZero = 0
        for i in 0..<64 {
            let value = histData[i * 4] // R channel
            if value > 2 { // 略過極低計數
                firstNonZero = min(firstNonZero, i)
                lastNonZero = max(lastNonZero, i)
            }
        }

        guard lastNonZero > firstNonZero else { return 0 }
        return Float(lastNonZero - firstNonZero) / 64.0
    }
}
