import BackgroundTasks
import Foundation

// MARK: - Weekly Health Sync Task

enum WeeklyHealthSyncTask {

    static let taskIdentifier = "com.aikardi.weekly-health-sync"

    // MARK: - Register

    static func registerTask() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: taskIdentifier,
            using: nil
        ) { task in
            guard let processingTask = task as? BGProcessingTask else { return }
            handleTask(processingTask)
        }
    }

    // MARK: - Schedule

    static func scheduleTask() {
        let request = BGProcessingTaskRequest(identifier: taskIdentifier)
        request.requiresNetworkConnectivity = false
        request.requiresExternalPower = false

        // 排程於下次適當時間執行（至少一天後）
        request.earliestBeginDate = Calendar.current.date(byAdding: .day, value: 1, to: Date())

        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            print("[WeeklyHealthSyncTask] 排程失敗：\(error.localizedDescription)")
        }
    }

    // MARK: - Handle Task

    static func handleTask(_ task: BGProcessingTask) {
        // 排程下一次執行
        scheduleTask()

        let syncTask = Task {
            do {
                let healthKitService = HealthKitService()
                try await healthKitService.requestAuthorization()

                let summary = try await HealthDataAggregator.aggregateWeekly(from: healthKitService)

                // 儲存摘要至 UserDefaults 以供後續使用
                let defaults = UserDefaults.standard
                defaults.set(summary.averageSteps, forKey: "lastSync_averageSteps")
                defaults.set(summary.averageHeartRate, forKey: "lastSync_averageHeartRate")
                defaults.set(summary.averageSleepHours, forKey: "lastSync_averageSleepHours")
                if let weight = summary.latestWeight {
                    defaults.set(weight, forKey: "lastSync_latestWeight")
                }
                if let bp = summary.latestBloodPressure {
                    defaults.set(bp.systolic, forKey: "lastSync_systolic")
                    defaults.set(bp.diastolic, forKey: "lastSync_diastolic")
                }
                defaults.set(Date().timeIntervalSince1970, forKey: "lastSync_timestamp")

                task.setTaskCompleted(success: true)
            } catch {
                print("[WeeklyHealthSyncTask] 同步失敗：\(error.localizedDescription)")
                task.setTaskCompleted(success: false)
            }
        }

        // 處理任務過期
        task.expirationHandler = {
            syncTask.cancel()
        }
    }
}
