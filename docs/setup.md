# AI-Kardi 開發環境設定指南

## 環境需求

| 項目 | 版本 |
|------|------|
| Xcode | 16+ |
| iOS Deployment Target | 17.0 |
| Swift | 5.9 |
| [XcodeGen](https://github.com/yonaskolb/XcodeGen) | 最新版 |

## 建置步驟

### 1. 安裝 XcodeGen

```bash
brew install xcodegen
```

### 2. 產生 Xcode 專案

xcodeproj 在 `.gitignore` 中，由 XcodeGen 從 `project.yml` 產生：

```bash
xcodegen generate
```

### 3. 建置

```bash
xcodebuild build -project AI-Kardi.xcodeproj -scheme AI-Kardi \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

### 4. 安裝到模擬器並啟動

```bash
xcrun simctl install booted \
  ~/Library/Developer/Xcode/DerivedData/AI-Kardi-*/Build/Products/Debug-iphonesimulator/AI-Kardi.app

xcrun simctl launch booted com.aikardi.app
```

## 模擬器操作

```bash
# 啟動模擬器
xcrun simctl boot "iPhone 17 Pro"

# 安裝 App
xcrun simctl install booted \
  ~/Library/Developer/Xcode/DerivedData/AI-Kardi-*/Build/Products/Debug-iphonesimulator/AI-Kardi.app

# 啟動 App
xcrun simctl launch booted com.aikardi.app

# 截圖
xcrun simctl io booted screenshot output.png

# 終止 App
xcrun simctl terminate booted com.aikardi.app

# 解除安裝
xcrun simctl uninstall booted com.aikardi.app
```

> `simctl` 沒有 `tap` 指令，無法直接操作 UI 元素。需手動在模擬器操作或透過 UI Test 導航到目標頁面後截圖驗證。

### 啟動參數

支援 `--tab` 啟動參數直接跳到指定分頁：

```bash
xcrun simctl launch booted com.aikardi.app --tab food
```

## 關鍵配置

| 項目 | 值 |
|------|------|
| Bundle ID | `com.aikardi.app` |
| Team ID | `4JZ2DLCD43` |
| CloudKit Container | `iCloud.com.aikardi.app` |

## 假資料載入

使用 `DemoDataSeeder` 在模擬器載入開發用假資料：

```swift
DemoDataSeeder.seed(in: context)     // 載入（3 年健檢報告、食物紀錄、週報、經期資料）
DemoDataSeeder.clearAll(in: context) // 清除所有假資料
DemoDataSeeder.isSeeded              // 檢查是否已載入
```

在設定頁面底部的「開發者工具」區塊可操作（僅 DEBUG build 顯示）。

## 注意事項

### 新增 Swift 檔案

新增檔案後**必須**執行 `xcodegen generate` 重新產生 xcodeproj，否則新檔案不會被編譯。

### SwiftData + CloudKit

- `@Model` 的所有 relationship 必須為 **optional**，以相容 CloudKit
- 專案使用 `_items` + computed property 模式安全存取 optional relationship

### API Key 儲存

- API Key 存於 Keychain（前綴 `com.ai-kardi.llm`），不走 UserDefaults 或 iCloud
- 每台裝置需各自設定 API Key

### 設定同步

- 新增需同步的設定 key 時，須在 `SyncedSettings` 的 `syncedPrefixes` 或 `syncedExactKeys` 中註冊

### UI 本地化

- 所有 UI 字串使用 `String(localized:)` 以支援本地化
- 預設語言：繁體中文 (zh-Hant)
