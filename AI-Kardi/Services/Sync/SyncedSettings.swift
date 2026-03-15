import Foundation

/// 使用 NSUbiquitousKeyValueStore (iCloud KVS) 同步 UserDefaults 設定
final class SyncedSettings {

    static let shared = SyncedSettings()

    private let defaults = UserDefaults.standard
    private let kvs = NSUbiquitousKeyValueStore.default

    /// 需同步的 key 前綴/完整 key
    private let syncedPrefixes = [
        "health_metric_enabled_",
        "menstrualCycle_",
        "llm_model_",
        "custom_prompt_",
        "weekly_report_",
        "medication_",
        "chat_",
    ]

    private let syncedExactKeys = [
        "llm_current_provider",
        "llm_timeout_interval",
        "daily_calorie_target",
        "daily_water_target",
    ]

    /// 不同步的 key（遷移 flag、本地快取）
    private let excludedKeys: Set<String> = [
        "healthItemSortOrderMigrationV1",
        "cloudKitMigrationV1",
        "llm_cycle_prediction",
    ]

    private init() {
        startObserving()
        kvs.synchronize()
    }

    // MARK: - Public API

    func set(_ value: Any?, forKey key: String) {
        defaults.set(value, forKey: key)
        if shouldSync(key) {
            kvs.set(value, forKey: key)
        }
    }

    func set(_ value: Bool, forKey key: String) {
        defaults.set(value, forKey: key)
        if shouldSync(key) {
            kvs.set(value, forKey: key)
        }
    }

    func set(_ value: Int, forKey key: String) {
        defaults.set(value, forKey: key)
        if shouldSync(key) {
            kvs.set(Int64(value), forKey: key)
        }
    }

    func set(_ value: Double, forKey key: String) {
        defaults.set(value, forKey: key)
        if shouldSync(key) {
            kvs.set(value, forKey: key)
        }
    }

    func set(_ value: String, forKey key: String) {
        defaults.set(value, forKey: key)
        if shouldSync(key) {
            kvs.set(value, forKey: key)
        }
    }

    func bool(forKey key: String) -> Bool {
        defaults.bool(forKey: key)
    }

    func integer(forKey key: String) -> Int {
        defaults.integer(forKey: key)
    }

    func double(forKey key: String) -> Double {
        defaults.double(forKey: key)
    }

    func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    func object(forKey key: String) -> Any? {
        defaults.object(forKey: key)
    }

    func removeObject(forKey key: String) {
        defaults.removeObject(forKey: key)
        if shouldSync(key) {
            kvs.removeObject(forKey: key)
        }
    }

    // MARK: - Sync Logic

    private func shouldSync(_ key: String) -> Bool {
        if excludedKeys.contains(key) { return false }
        if syncedExactKeys.contains(key) { return true }
        return syncedPrefixes.contains { key.hasPrefix($0) }
    }

    private func startObserving() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(kvsDidChange(_:)),
            name: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: kvs
        )
    }

    @objc private func kvsDidChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let changedKeys = userInfo[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String]
        else { return }

        for key in changedKeys {
            guard shouldSync(key) else { continue }
            let value = kvs.object(forKey: key)
            defaults.set(value, forKey: key)
        }

        // 通知 App 設定已從其他裝置更新
        NotificationCenter.default.post(name: .syncedSettingsDidChange, object: nil)
    }
}

extension Notification.Name {
    static let syncedSettingsDidChange = Notification.Name("syncedSettingsDidChange")
}
