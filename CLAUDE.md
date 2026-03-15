# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Language

永遠使用繁體中文（zh-Hant）回覆。UI 字串一律使用 `String(localized:)` 以支援本地化。

## Build & Run

```bash
# 產生 Xcode 專案（xcodeproj 在 .gitignore 中，由 XcodeGen 產生）
xcodegen generate

# 建置
xcodebuild build -project AI-Kardi.xcodeproj -scheme AI-Kardi \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'

# 安裝到模擬器並啟動
xcrun simctl install booted \
  ~/Library/Developer/Xcode/DerivedData/AI-Kardi-*/Build/Products/Debug-iphonesimulator/AI-Kardi.app
xcrun simctl launch booted com.aikardi.app
```

目前無測試 target。使用 `DemoDataSeeder` 載入假資料進行手動驗證。

## Simulator Automation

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

**注意**：`simctl` 沒有 `tap` 指令，無法直接操作 UI 元素。需要手動在模擬器操作或透過 UI Test 導航到目標頁面後截圖驗證。

## Key Configuration

| Item | Value |
|------|-------|
| Bundle ID | `com.aikardi.app` |
| Team ID | `4JZ2DLCD43` |
| CloudKit Container | `iCloud.com.aikardi.app` |

## UI Tab Structure

4 tabs：健康儀表板 → 食物分析 → 週報 → 健檢報告

設定頁面從健康儀表板右上角齒輪圖示進入。

## Architecture

MVVM + 依賴注入，iOS 17+ / Swift 5.9 / SwiftUI。

### 資料流
```
Views (@State, @Query)
  → ViewModels (@Observable)
    → Services (@Observable, 透過 .environment() 注入)
      → Models (SwiftData @Model, CloudKit 同步)
```

### 環境物件（在 AI_KardiApp.swift 注入）
- `LLMServiceManager` — AI 服務管理（多 Provider 工廠模式）
- `HealthKitService` — Apple Health 授權與資料查詢
- `WeatherService` — 天氣資訊
- `MenstrualCycleService` — 經期追蹤

### SwiftData 模型（全部支援 CloudKit）
`HealthReport` ↔ `HealthItem`、`FoodRecord`、`AIAnalysisRecord`、`WeeklyReport`、`PeriodRecord` ↔ `PeriodDayLog`、`DailySymptomLog`

CloudKit 要求 relationship 為 optional，專案使用 `_items` + computed property 模式安全存取。

### LLM 整合
- 4 個 Provider：OpenAI、Claude、Gemini、Groq
- Protocol：`LLMServiceProtocol`（`sendRequest` / `sendVisionRequest`）
- API Key 存 Keychain（前綴 `com.ai-kardi.llm`），不走 UserDefaults/iCloud
- Prompt 檔案在 `Resources/Prompts/`（中英文配對），可在 App 內即時編輯

### 設定同步（SyncedSettings）
使用 iCloud KVS 雙寫 UserDefaults + NSUbiquitousKeyValueStore。新增需同步的 key 時，在 `syncedPrefixes` 或 `syncedExactKeys` 中註冊。

## Key Conventions

- **新增 Swift 檔案後**必須執行 `xcodegen generate` 重新產生 xcodeproj，或手動加入 pbxproj
- SwiftData `@Model` 的 relationship 必須為 optional 以相容 CloudKit
- 健康指標定義在 `HealthMetric` enum（含 HKQuantityType 映射、單位、聚合方式）
- 健檢分類定義在 `HealthItemCategory` enum（含 displayName、icon、color）
- 通知排程參考 `WeeklyReportScheduleView` 的 `UNCalendarNotificationTrigger` 模式
- 設定區塊元件參考 `MenstrualCycleSettingsSection` 的獨立 Section 模式
