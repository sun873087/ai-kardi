import CoreFoundation
import Foundation

enum AppConstants {
    static let appName = "AI-Kardi"
    static let keychainServicePrefix = "com.aikardi."
    static let defaultMaxTokens = 4096
    static let imageMaxSizeKB = 500
    static let imageMaxDimension: CGFloat = 2048
    static let weeklyTaskIdentifier = "com.aikardi.weekly-health-sync"
}
