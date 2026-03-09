import Foundation

extension Data {
    /// Size of the data in kilobytes.
    var sizeInKB: Double {
        Double(count) / 1024.0
    }

    /// Returns a Base64-encoded data URI string with the specified MIME type.
    ///
    /// Useful for embedding images in LLM API requests, e.g.:
    /// `"data:image/jpeg;base64,/9j/4AAQ..."`.
    func base64MimeString(mimeType: String) -> String {
        let base64 = self.base64EncodedString()
        return "data:\(mimeType);base64,\(base64)"
    }
}
