import SwiftUI

struct CycleStatusCard: View {

    let phase: CyclePhase?
    let dayInCycle: Int?
    let averageCycleLength: Double?
    let predictedNextPeriod: Date?
    let ovulationWindow: DateInterval?
    let anomalies: [CycleAnomaly]

    var body: some View {
        VStack(spacing: 16) {
            // 圓形進度環
            HStack(spacing: 20) {
                cycleRing
                cycleInfo
            }

            // 異常警示
            if !anomalies.isEmpty {
                ForEach(anomalies) { anomaly in
                    HStack {
                        Image(systemName: anomaly.icon)
                            .foregroundStyle(.orange)
                        Text(anomaly.description)
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Cycle Ring

    private var cycleRing: some View {
        ZStack {
            Circle()
                .stroke(Color(.systemGray4), lineWidth: 8)
                .frame(width: 100, height: 100)

            if let day = dayInCycle, let total = averageCycleLength {
                Circle()
                    .trim(from: 0, to: min(Double(day) / total, 1.0))
                    .stroke(
                        (phase?.color ?? .gray).gradient,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 2) {
                if let day = dayInCycle {
                    Text("第 \(day) 天")
                        .font(.headline)
                        .fontWeight(.bold)
                } else {
                    Text("--")
                        .font(.headline)
                }

                if let total = averageCycleLength {
                    Text("/ \(Int(total.rounded())) 天")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Cycle Info

    private var cycleInfo: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 當前階段
            if let phase {
                HStack(spacing: 6) {
                    Image(systemName: phase.icon)
                        .foregroundStyle(phase.color)
                    Text(phase.displayName)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(phase.color)
                }
            }

            // 距下次經期倒數
            if let nextPeriod = predictedNextPeriod {
                let daysUntil = Calendar.current.dateComponents([.day], from: Date(), to: nextPeriod).day ?? 0
                if daysUntil > 0 {
                    Label("距下次經期 \(daysUntil) 天", systemImage: "calendar")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Label("預計經期已到", systemImage: "calendar.badge.exclamationmark")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            // 排卵窗口
            ovulationLabel
        }
    }

    @ViewBuilder
    private var ovulationLabel: some View {
        if let window = ovulationWindow {
            if window.contains(Date()) {
                Label("排卵窗口中", systemImage: "sparkle")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(.purple)
            } else if window.start > Date() {
                let daysUntil = Calendar.current.dateComponents([.day], from: Date(), to: window.start).day ?? 0
                Label("距排卵期 \(daysUntil) 天", systemImage: "sparkle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
