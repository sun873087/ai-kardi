# AI-Kardi 功能詳細說明

## 健康儀表板

健康儀表板是 App 首頁，整合 Apple Health 數據、天氣、AI 建議於一體。

### 功能

- **天氣卡片**：根據定位顯示即時天氣與體感提醒
- **AI 健康建議**：結合當日健康數據自動生成個人化建議，可查看歷史建議
- **今日健康數據**：自選最多 29 種 HealthKit 指標，以卡片呈現
- **水分攝取追蹤**：視覺化進度條，可自訂每日目標（預設 2000 mL）
- **體重趨勢圖**：折線圖支援 30 / 90 天切換，顯示目前、最低、最高體重及趨勢方向

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `HealthDashboardView`, `HealthSuggestionHistoryView` |
| ViewModel | `HealthDashboardViewModel` |
| Service | `HealthKitService`, `HealthDataAggregator`, `WeatherService` |
| Model | `HealthMetric` (enum, 29 種指標) |
| Prompt | `HealthSuggestionPrompt` |

### 健康指標清單

基礎（步數、心率、睡眠、體重、血壓）、活動（主動能量、基礎代謝、運動時間、站立、步行距離）、身體測量（體脂率、BMI、腰圍、體溫）、心肺（靜息心率、HRV、血氧、呼吸速率）、營養（水分攝取）、血糖等共 29 種。使用者可在設定中啟用 / 停用各指標。

---

## 食物營養分析

拍照即可辨識食物並獲得營養資訊。

### 功能

- **拍照 / 選擇照片**：支援相機即拍或從相簿選取
- **AI 營養分析**：辨識食物名稱、估算重量、計算熱量與營養素（蛋白質、碳水、脂肪、纖維）
- **餐點評估**：AI 綜合評價餐點均衡度
- **每日熱量統計**：追蹤今日已攝取熱量，對比每日目標
- **營養建議**：AI 根據分析結果提供改善建議
- **歷史紀錄**：查看過往食物分析結果
- **附近餐廳**：根據定位搜尋附近餐廳

### 使用流程

1. 拍照或選擇食物照片
2. AI Vision 分析圖片，回傳結構化 JSON
3. 顯示食物清單、各項營養素、總熱量
4. 儲存紀錄至 SwiftData

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `FoodAnalysisView`, `FoodHistoryView`, `FoodRecordDetailView`, `TodayCalorieSummaryView`, `NearbyRestaurantView` |
| ViewModel | `FoodAnalysisViewModel` |
| Service | `FoodAnalysisService`, `CameraService`, `ImageProcessingService`, `NearbyRestaurantService` |
| Model | `FoodRecord` |
| Prompt | `FoodAnalysisPrompt`, `MealSuggestionPrompt` |

---

## AI 洞察

包含兩個子標籤：**週報** 與 **AI 問答聊天**。

### 週報

- **自動生成**：彙整過去一週 HealthKit 數據、飲食紀錄、健檢結果、經期資訊
- **多角色分析**：AI 以營養師、健身教練、健康管理師等角色提供不同視角的建議
- **通知排程**：可設定每週自動提醒生成週報（預設週日 20:00）
- **Markdown 呈現**：週報內容以 Markdown 格式顯示

### AI 問答聊天

- **多輪對話**：保留完整對話歷史（可設定保留 7-30 天）
- **健康數據上下文**：自動整合 HealthKit、飲食、健檢、經期等個人數據
- **圖片上傳**：支援 Vision 模式，可發送圖片進行分析
- **建議問題**：每次回覆後自動生成 3 個後續建議問題
- **非健康限制**：提示詞引導 AI 專注於健康相關話題

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `AIInsightView`, `AIChatView`, `ChatBubbleView`, `WeeklyReportView`, `WeeklyReportDetailView`, `WeeklyReportScheduleView` |
| Service | `HealthDataAggregator` |
| Model | `ChatMessage`, `WeeklyReport` |
| Prompt | `AIChatQAPrompt`, `WeeklyReportPrompt` |

---

## 健檢報告管理

上傳健檢報告，AI 自動解析並管理歷年資料。

### 功能

- **多種上傳方式**：拍照、從相簿選取、匯入 PDF
- **AI 智慧解析**：Vision AI 辨識檢驗項目名稱、數值、單位、參考範圍（失敗自動重試 2 次）
- **項目規範化**：自動比對預設目錄，統一名稱與分類
- **十大分類**：血液常規、肝功能、腎功能、血糖、血脂、甲狀腺、尿液檢查、代謝、腫瘤標記、其他
- **異常標記**：正常（綠）/ 偏高（橙）/ 偏低（黃）/ 危急（紅）
- **手動編輯**：可新增、修改、刪除檢驗項目
- **年度比較**：跨年度同類項目趨勢對比，AI 分析變化
- **PDF 匯出**：一鍵匯出 A4 格式 PDF，按分類分組，異常色彩標示，自動分頁

### 使用流程

1. 拍照或匯入健檢報告
2. AI 解析圖片 → 結構化檢驗項目
3. 規範化比對 → 分類、去重
4. 檢視結果，手動修正
5. 儲存報告

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `ReportListView`, `ReportDetailView`, `ReportUploadView`, `HealthItemEditView`, `YearlyComparisonView` |
| ViewModel | `ReportListViewModel`, `ReportDetailViewModel`, `ReportUploadViewModel`, `YearlyComparisonViewModel` |
| Service | `ReportParsingService`, `HealthItemNormalizer`, `HealthItemCatalog`, `PDFImportService`, `HealthReportPDFRenderer` |
| Model | `HealthReport`, `HealthItem`, `HealthItemCategory`, `HealthItemStatus` |
| Prompt | `HealthReportParsingPrompt`, `YearlyComparisonPrompt` |

---

## 經期智慧追蹤

完整的經期管理模組，結合統計預測與 AI 分析。

### 功能

- **經期記錄**：記錄開始 / 結束日期、每日流量強度（微量 / 少量 / 中量 / 大量）
- **症狀記錄**：10 種症狀（經痛、情緒波動、疲倦、頭痛、腹脹、乳房脹痛、痘痘、腰痠、噁心、失眠）
- **其他記錄**：宮頸黏液、排卵試紙結果、基礎體溫
- **週期預測**：加權平均算法（近期權重高），排除異常值（15-60 天），年齡 based 預設值
- **AI 預測**：LLM 分析歷史數據，提供進階預測（30 天快取）
- **排卵窗口**：自動計算並在日曆標記
- **日曆視覺化**：月 / 年檢視，流量標記、預測標記、排卵窗口
- **備孕模式**：強化排卵窗口提示
- **HealthKit 整合**：可將經期資料寫入 Apple Health

### 週期階段

| 階段 | 顏色 | 說明 |
|------|------|------|
| 經期 | 紅 | menstrual |
| 濾泡期 | 橙 | follicular |
| 排卵期 | 紫 | ovulation |
| 黃體期 | 藍 | luteal |

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `MenstrualCycleTabView`, `CycleCalendarView`, `CycleStatusCard`, `CycleInsightsView`, `CycleAIAnalysisSheet`, `PeriodLoggingSheet`, `DailySymptomSheet` |
| ViewModel | `MenstrualCycleViewModel` |
| Service | `MenstrualCycleService`, `CyclePredictionEngine` |
| Model | `PeriodRecord`, `PeriodDayLog`, `DailySymptomLog`, `CycleEnums`, `MenstrualCycleSettings` |
| Prompt | `CycleAwarePrompt` |
| Settings | `MenstrualCycleSettingsSection`（啟用、模式、出生年份、HealthKit 寫入、AI 預測） |

---

## 服藥提醒

管理每日服藥提醒通知。

### 功能

- **多藥物管理**：最多 5 種藥物
- **多時段提醒**：每種藥物可設定多個提醒時間
- **每日重複**：使用 `UNCalendarNotificationTrigger` 每日重複推播
- **活動開關**：可暫停 / 啟用個別提醒
- **iCloud 同步**：提醒設定透過 SyncedSettings 同步

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `MedicationReminderSection`（在 SettingsView 內） |
| Service | `MedicationReminderManager` |
| Model | `MedicationReminder` (struct), `ReminderTime` (struct) |

---

## 設定頁面

從健康儀表板右上角齒輪圖示進入。

### 功能清單

| 區塊 | 內容 |
|------|------|
| AI 服務 | Provider 選擇、API Key 輸入、模型選擇（動態取得）、連線測試、超時設定 |
| 健康指標 | 啟用 / 停用個別指標 |
| 營養目標 | 每日熱量目標、每日水分目標 |
| AI 聊天 | 聊天紀錄保留天數 |
| 經期追蹤 | 啟用開關、追蹤模式、出生年份、HealthKit 寫入、AI 預測 |
| 服藥提醒 | 新增 / 編輯 / 刪除藥物與提醒時間 |
| Prompt 管理 | 查看 / 編輯 9 種 Prompt 模板 |
| Vision 測試 | 測試 AI Vision 功能 |
| 開發者工具 | 載入 / 清除假資料（DEBUG only） |

### 涉及元件

| 類型 | 檔案 |
|------|------|
| View | `SettingsView`, `MenstrualCycleSettingsSection`, `MedicationReminderSection`, `PromptManagementView`, `PromptEditorView` |
| ViewModel | `SettingsViewModel` |
