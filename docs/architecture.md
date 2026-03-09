# AI-Kardi 架構文件

## 概述

AI-Kardi 是一款 iOS 健康管理 APP，透過 AI 解析健檢報告、整合 Apple Health 資料，提供個人化的健康建議。所有資料僅存於本地，無後端伺服器。

## 技術棧

| 技術 | 用途 |
|------|------|
| SwiftUI | UI 框架 (iOS 17+) |
| SwiftData | 本地資料持久化 |
| HealthKit | Apple Health 資料整合 |
| Swift Charts | 趨勢圖表 |
| PDFKit | PDF 報告匯入 |
| PhotosUI | 相簿選取 |
| BackgroundTasks | 每週健康資料同步 |
| Security (Keychain) | API Key 安全儲存 |

## 專案結構

```
AI-Kardi/
├── App/                    # 進入點、常數
├── Models/                 # SwiftData 資料模型
├── Services/
│   ├── LLM/               # LLM 抽象層 + 4 個 Provider
│   │   ├── Providers/      # OpenAI, Claude, Gemini, Groq
│   │   └── Prompts/        # 各功能的提示詞模板
│   ├── HealthKit/          # HealthKit 授權與資料查詢
│   ├── Media/              # 相機、PDF、圖片處理
│   ├── Parsing/            # 報告解析、食物分析
│   └── Background/         # 背景排程
├── ViewModels/             # @Observable ViewModel
├── Views/                  # SwiftUI 頁面
│   ├── Reports/            # 健檢報告（列表/上傳/明細）
│   ├── Comparison/         # 年度比較 + 趨勢圖
│   ├── Health/             # Apple Health 儀表板
│   ├── Food/               # 食物分析
│   ├── Settings/           # 設定頁面
│   └── Shared/             # 共用元件
└── Extensions/             # Date, Color, Data 擴充
```

## 資料模型

### 關係圖

```
HealthReport (1) ──── (N) HealthItem
     │
     ├── reportDate, year, hospitalName
     ├── sourceType (.pdf / .photo)
     ├── originalImageData
     └── notes

HealthItem
     ├── itemName / itemNameEN
     ├── category (HealthItemCategory enum)
     ├── value (Double?) / valueString
     ├── unit, referenceRange
     └── status (HealthItemStatus enum)

FoodRecord (獨立)
     ├── imageData
     ├── analysisResult, estimatedCalories
     └── suggestions

AIAnalysisRecord (獨立)
     ├── analysisType, provider
     └── prompt, response
```

### HealthItemCategory 分類

| 分類 | Raw Value | 說明 |
|------|-----------|------|
| bloodRoutine | bloodRoutine | 血液常規 |
| liverFunction | liverFunction | 肝功能 |
| kidneyFunction | kidneyFunction | 腎功能 |
| bloodSugar | bloodSugar | 血糖 |
| bloodLipid | bloodLipid | 血脂 |
| thyroid | thyroid | 甲狀腺 |
| urinalysis | urinalysis | 尿液檢查 |
| metabolic | metabolic | 代謝 |
| tumor | tumor | 腫瘤標記 |
| other | other | 其他 |

## LLM 抽象層

### 架構

```
LLMServiceProtocol (協定)
    ├── sendRequest(_:) async throws -> LLMResponse
    └── sendVisionRequest(_:) async throws -> LLMResponse

LLMServiceFactory (工廠)
    └── create(provider:apiKey:model:) -> LLMServiceProtocol

LLMServiceManager (@Observable)
    ├── currentProvider: LLMProviderType
    ├── currentService: LLMServiceProtocol?
    └── API Key 存取 (Keychain)
```

### 支援的 Provider

| Provider | API 格式 | 預設模型 |
|----------|----------|----------|
| OpenAI | Chat Completions | gpt-4o |
| Claude | Messages API | claude-sonnet-4-20250514 |
| Gemini | generateContent | gemini-2.0-flash |
| Groq | OpenAI 相容 | llama-3.3-70b-versatile |

### Prompt 模板

| 檔案 | 用途 | 回傳格式 |
|------|------|---------|
| HealthReportParsingPrompt | 解析健檢報告圖片 | JSON (ParsedReport) |
| YearlyComparisonPrompt | 年度健康數據比較 | JSON (YearlyComparisonResult) |
| HealthSuggestionPrompt | 個人化健康建議 | JSON (HealthSuggestionResult) |
| FoodAnalysisPrompt | 食物照片營養分析 | JSON (FoodAnalysisResult) |

## 導航結構

TabView 包含 5 個分頁：

| # | Tab | 頁面 | 主要功能 |
|---|-----|------|---------|
| 1 | 健檢報告 | ReportListView | 上傳/拍照解析報告 |
| 2 | 年度比較 | YearlyComparisonView | 跨年比較 + 趨勢圖 |
| 3 | 健康儀表板 | HealthDashboardView | Apple Health + AI 建議 |
| 4 | 食物分析 | FoodAnalysisView | 拍食物照片取得建議 |
| 5 | 設定 | SettingsView | LLM / HealthKit 設定 |

## 隱私設計

- 所有資料僅存本地 SwiftData，無後端伺服器
- API Key 存 Keychain，不用 UserDefaults
- 送 LLM 分析前顯示確認對話框，告知傳送內容與目標 provider
- 需要的權限：NSHealthShareUsageDescription、NSCameraUsageDescription、NSPhotoLibraryUsageDescription

## 依賴注入

透過 SwiftUI `@Environment` 注入：
- `LLMServiceManager` — LLM 服務管理
- `HealthKitService` — HealthKit 服務
- `ModelContext` — SwiftData 上下文（由 `.modelContainer` 自動注入）
