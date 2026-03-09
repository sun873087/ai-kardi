import SwiftUI

extension Color {
    /// Primary green for healthy / normal status.
    static let primaryGreen = Color(red: 0.30, green: 0.78, blue: 0.47)

    /// Warning orange for borderline / caution status.
    static let warningOrange = Color(red: 1.0, green: 0.60, blue: 0.20)

    /// Danger red for abnormal / critical status.
    static let dangerRed = Color(red: 0.93, green: 0.26, blue: 0.26)

    /// Info blue for informational indicators.
    static let infoBlue = Color(red: 0.20, green: 0.56, blue: 0.96)

    /// Returns a theme color based on a status value's raw string.
    ///
    /// Mapping logic:
    /// - "normal", "good", "healthy" → `primaryGreen`
    /// - "warning", "borderline", "caution" → `warningOrange`
    /// - "danger", "critical", "abnormal" → `dangerRed`
    /// - Everything else → `infoBlue`
    static func forStatus<S: RawRepresentable>(_ status: S) -> Color where S.RawValue == String {
        switch status.rawValue.lowercased() {
        case "normal", "good", "healthy":
            return .primaryGreen
        case "warning", "borderline", "caution":
            return .warningOrange
        case "danger", "critical", "abnormal":
            return .dangerRed
        default:
            return .infoBlue
        }
    }
}
