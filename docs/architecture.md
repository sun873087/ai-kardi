# AI-Kardi 架構文件

## 技術棧

| 技術 | 用途 |
|------|------|
| SwiftUI | UI 框架 (iOS 17+) |
| SwiftData | 資料持久化 + CloudKit 同步 |
| HealthKit | Apple Health 29 種指標整合 |
| CloudKit | 私有資料庫跨裝置同步 |
| Swift Charts | 趨勢圖表 |
| PDFKit | PDF 匯入與匯出 |
| PhotosUI | 相簿選取 |
| AVFoundation | 相機拍照 |
| CoreLocation | 天氣定位、附近餐廳 |
| BackgroundTasks | 每週健康資料同步 |
| UserNotifications | 服藥提醒、週報通知 |
| Security (Keychain) | API Key 安全儲存 |
| NSUbiquitousKeyValueStore | 設定 iCloud 同步 |

## 專案目錄結構

```
AI-Kardi/
├── App/                           # 進入點、常數
│   ├── AI_KardiApp.swift          # SwiftData 初始化、環境物件注入、CloudKit 遷移
│   └── AppConstants.swift
├── Models/                        # SwiftData @Model
│   ├── HealthReport.swift
│   ├── HealthItem.swift
│   ├── FoodRecord.swift
│   ├── WeeklyReport.swift
│   ├── AIAnalysisRecord.swift
│   ├── ChatMessage.swift
│   ├── HealthMetric.swift         # 29 種健康指標 enum
│   ├── HealthItemCategory.swift   # 10 種健檢分類 enum
│   ├── MedicationReminder.swift   # 服藥提醒 struct
│   └── MenstrualCycle/
│       ├── PeriodRecord.swift
│       ├── PeriodDayLog.swift
│       ├── DailySymptomLog.swift
│       ├── CycleEnums.swift       # FlowIntensity, CycleSymptom, CyclePhase 等
│       └── MenstrualCycleSettings.swift
├── ViewModels/                    # @Observable ViewModel
│   ├── HealthDashboardViewModel.swift
│   ├── FoodAnalysisViewModel.swift
│   ├── SettingsViewModel.swift
│   ├── MenstrualCycleViewModel.swift
│   ├── ReportDetailViewModel.swift
│   ├── ReportListViewModel.swift
│   ├── ReportUploadViewModel.swift
│   └── YearlyComparisonViewModel.swift
├── Views/
│   ├── ContentView.swift          # 主 TabView（4+1 條件式 Tab）
│   ├── Health/                    # 健康儀表板
│   ├── Food/                      # 食物分析
│   ├── AIInsight/                 # AI 洞察（週報 + 聊天）
│   ├── Reports/                   # 健檢報告
│   ├── WeeklyReport/              # 週報
│   ├── MenstrualCycle/            # 經期追蹤（9 個視圖）
│   ├── Comparison/                # 年度比較
│   ├── Settings/                  # 設定頁面
│   └── Shared/                    # 共用元件
├── Services/
│   ├── LLM/                       # LLM 抽象層
│   │   ├── LLMServiceProtocol.swift
│   │   ├── LLMServiceManager.swift
│   │   ├── LLMServiceFactory.swift
│   │   ├── LLMMessage.swift
│   │   ├── Providers/             # 4 個 Provider 實作
│   │   └── Prompts/               # 9 個 Prompt 模板
│   ├── HealthKit/                 # HealthKit 授權與查詢
│   ├── MenstrualCycle/            # 經期服務與預測引擎
│   ├── Parsing/                   # 報告解析、食物分析、項目規範化
│   ├── Notification/              # 服藥提醒通知管理
│   ├── Sync/                      # SyncedSettings（iCloud KVS）
│   ├── Weather/                   # 天氣服務
│   ├── Location/                  # 附近餐廳搜尋
│   ├── Media/                     # 相機、圖片處理、PDF 匯入
│   ├── Export/                    # PDF 匯出
│   ├── Background/                # BGProcessingTask
│   └── DemoDataSeeder.swift       # 開發用假資料
├── Extensions/                    # Date, Color, Data 擴充
├── Resources/
│   ├── Prompts/                   # 18 個 prompt 文字檔（9 組中英配對）
│   └── Assets.xcassets/
├── Localizable.xcstrings          # 繁體中文本地化
└── InfoPlist.xcstrings
```

## 架構模式：MVVM + 依賴注入

```
Views (@State, @Query)
  → ViewModels (@Observable)
    → Services (@Observable, 透過 .environment() 注入)
      → Models (SwiftData @Model, CloudKit 同步)
```

### 環境物件（在 AI_KardiApp.swift 注入）

| 環境物件 | 職責 |
|----------|------|
| `LLMServiceManager` | AI 服務管理（Provider 切換、API Key、模型選擇） |
| `HealthKitService` | Apple Health 授權與資料查詢 |
| `WeatherService` | 天氣資訊取得 |
| `MenstrualCycleService` | 經期追蹤、預測、HealthKit 寫入 |
| `ModelContext` | SwiftData 上下文（由 `.modelContainer` 自動注入） |

## SwiftData 模型關係圖

```
HealthReport (1) ──── (N) HealthItem
  reportDate, year, hospitalName         itemName / itemNameEN
  sourceType (.pdf / .photo)             category (HealthItemCategory)
  originalImageData                      value / valueString
  notes                                  unit, referenceRange
                                         status (HealthItemStatus)

PeriodRecord (1) ──── (N) PeriodDayLog
  startDate, endDate                     date
  cycleLength                            flowIntensity (FlowIntensity)
  isActive

DailySymptomLog (獨立)
  date, symptoms, cervicalMucus
  ovulationTestResult, basalTemperature

FoodRecord (獨立)                    WeeklyReport (獨立)
  imageData, analysisResult              weekStartDate, reportContent
  estimatedCalories, suggestions         isAIGenerated

AIAnalysisRecord (獨立)              ChatMessage (獨立)
  analysisType, provider                 role, content, imageData
  prompt, response                       suggestedQuestions
```

**共 9 個 SwiftData 模型，全部支援 CloudKit 同步。**

> CloudKit 要求 relationship 必須為 optional。專案使用 `_items` + computed property 模式安全存取。

## LLM 抽象層

### 架構

```
LLMServiceProtocol (協定)
  ├── sendRequest(_:) async throws -> LLMResponse
  ├── sendVisionRequest(_:) async throws -> LLMResponse
  └── listModels() async throws -> [String]

LLMServiceFactory (工廠)
  └── create(provider:apiKey:model:) -> LLMServiceProtocol

LLMServiceManager (@Observable, 環境物件)
  ├── currentProvider / currentService
  ├── API Key 管理 (KeychainHelper)
  └── 模型列表動態取得
```

### Provider

| Provider | API 格式 | 預設模型 |
|----------|----------|----------|
| OpenAI | Chat Completions | GPT-4.1 |
| Claude | Messages API | Claude Sonnet 4.6 |
| Gemini | generateContent | Gemini 2.5 Flash |
| Groq | OpenAI 相容 | Llama 3.3 70B |

### Prompt 模板

| Prompt | 用途 | 回傳格式 |
|--------|------|---------|
| FoodAnalysisPrompt | 食物照片營養分析 | JSON (FoodAnalysisResult) |
| HealthReportParsingPrompt | 健檢報告圖片解析 | JSON (ParsedHealthItem) |
| HealthSuggestionPrompt | 個人化健康建議 | JSON |
| MealSuggestionPrompt | 餐點建議 | JSON |
| WeeklyReportPrompt | 週報生成 | Markdown |
| YearlyComparisonPrompt | 年度健康比較 | JSON |
| CycleAwarePrompt | 經期感知分析 | Markdown |
| AIChatQAPrompt | AI 聊天問答 | Markdown + [SUGGESTIONS] |
| PromptManager | Prompt 讀取與模板替換 | — |

所有 Prompt 有中英文配對檔案（共 18 個），儲存於 `Resources/Prompts/`，可在 App 內即時編輯。

## 服務層

| 服務 | 檔案 | 職責 |
|------|------|------|
| LLMServiceManager | `LLM/LLMServiceManager.swift` | AI 服務管理、API Key (Keychain)、Provider 切換 |
| HealthKitService | `HealthKit/HealthKitService.swift` | 29 種指標授權與查詢 |
| HealthDataAggregator | `HealthKit/HealthDataAggregator.swift` | 週間數據聚合 |
| MenstrualCycleService | `MenstrualCycle/MenstrualCycleService.swift` | 經期記錄、預測、HealthKit 寫入 |
| CyclePredictionEngine | `MenstrualCycle/CyclePredictionEngine.swift` | 加權平均週期計算、排卵窗口 |
| ReportParsingService | `Parsing/ReportParsingService.swift` | AI 解析健檢照片 |
| FoodAnalysisService | `Parsing/FoodAnalysisService.swift` | AI 分析食物照片 |
| HealthItemNormalizer | `Parsing/HealthItemNormalizer.swift` | 檢驗項目規範化與去重 |
| HealthItemCatalog | `Parsing/HealthItemCatalog.swift` | 預設檢驗項目目錄 |
| MedicationReminderManager | `Notification/MedicationReminderManager.swift` | 服藥通知排程 |
| SyncedSettings | `Sync/SyncedSettings.swift` | iCloud KVS + UserDefaults 雙寫 |
| WeatherService | `Weather/WeatherService.swift` | 定位 + OpenMeteo API |
| NearbyRestaurantService | `Location/NearbyRestaurantService.swift` | 附近餐廳搜尋 |
| CameraService | `Media/CameraService.swift` | 相機拍照 |
| ImageProcessingService | `Media/ImageProcessingService.swift` | 圖片壓縮與處理 |
| PDFImportService | `Media/PDFImportService.swift` | PDF 檔案匯入 |
| HealthReportPDFRenderer | `Export/HealthReportPDFRenderer.swift` | PDF 報告匯出 |
| WeeklyHealthSyncTask | `Background/WeeklyHealthSyncTask.swift` | BGProcessingTask |
| DemoDataSeeder | `DemoDataSeeder.swift` | 開發用假資料（3 年健檢、食物、週報、經期） |

## 導航結構

```
ContentView (TabView)
├─ Tab 0: 健康儀表板 (HealthDashboardView)
│  ├─ 天氣卡、AI 建議卡、今日數據、水分追蹤、體重趨勢
│  └─ ⚙️ → SettingsView (右上角齒輪)
│       ├─ API Key / 模型管理
│       ├─ 健康指標啟用
│       ├─ 熱量 / 水分目標
│       ├─ MenstrualCycleSettingsSection
│       ├─ MedicationReminderSection
│       ├─ PromptManagementView → PromptEditorView
│       └─ DemoDataSeeder (#if DEBUG)
├─ Tab 1: 食物分析 (FoodAnalysisView)
│  ├─ TodayCalorieSummaryView
│  ├─ FoodHistoryView → FoodRecordDetailView
│  └─ NearbyRestaurantView
├─ Tab 2: AI 洞察 (AIInsightView)
│  ├─ 子標籤 [週報]: WeeklyReportView → WeeklyReportDetailView
│  │   └─ WeeklyReportScheduleView (sheet)
│  └─ 子標籤 [AI 問答]: AIChatView
│       └─ ChatBubbleView
├─ Tab 3: 健檢報告 (ReportListView)
│  ├─ ReportDetailView → HealthItemEditView
│  ├─ ReportUploadView (sheet)
│  └─ YearlyComparisonView
└─ Tab 4: 經期追蹤 (MenstrualCycleTabView) ← 條件顯示
   ├─ CycleCalendarView（月 / 年檢視）
   ├─ CycleStatusCard
   ├─ CycleInsightsView
   ├─ PeriodLoggingSheet
   ├─ DailySymptomSheet
   └─ CycleAIAnalysisSheet
```

**4 個固定 Tab + 1 個條件式 Tab**（經期追蹤需在設定中啟用 `menstrualCycle_isEnabled`）。設定頁面從健康儀表板右上角齒輪圖示進入，不是獨立 Tab。

## iCloud 同步策略

三層架構，分別處理不同類型的資料：

| 層級 | 技術 | 同步內容 |
|------|------|---------|
| 資料層 | CloudKit（SwiftData 自動同步） | 健檢報告、食物紀錄、週報、聊天、經期記錄等 9 個 @Model |
| 設定層 | iCloud KVS（NSUbiquitousKeyValueStore） | 健康指標啟用、LLM 模型選擇、熱量/水分目標、服藥提醒、經期設定、自訂 Prompt 等 |
| 安全層 | Keychain（本機） | API Key（前綴 `com.ai-kardi.llm`），**不透過 iCloud 同步** |

### SyncedSettings 同步機制

- **雙寫**：同時寫入 UserDefaults + NSUbiquitousKeyValueStore
- **同步前綴**：`health_metric_enabled_`、`menstrualCycle_`、`llm_model_`、`custom_prompt_`、`weekly_report_`、`medication_`、`chat_`
- **同步精確 Key**：`llm_current_provider`、`llm_timeout_interval`、`daily_calorie_target`、`daily_water_target`
- **監聽**：`NSUbiquitousKeyValueStore.didChangeExternallyNotification` 接收其他裝置更新

## 隱私設計

- 所有健康資料存於 SwiftData + CloudKit 私有資料庫，無第三方伺服器
- API Key 僅存於本機 Keychain，不隨 iCloud 同步
- 使用者自帶 API Key，資料直送選定的 AI Provider
- 需要的權限：HealthKit 讀取、相機、相簿、定位、通知
