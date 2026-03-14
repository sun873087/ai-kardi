import SwiftData
import Foundation

@Model
class PeriodDayLog {
    var id: UUID = UUID()
    var date: Date = Date()
    var flowIntensityRawValue: String = "medium"
    var periodRecord: PeriodRecord?
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        date: Date,
        flowIntensity: FlowIntensity,
        periodRecord: PeriodRecord? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.date = date
        self.flowIntensityRawValue = flowIntensity.rawValue
        self.periodRecord = periodRecord
        self.createdAt = createdAt
    }

    var flowIntensity: FlowIntensity {
        get { FlowIntensity(rawValue: flowIntensityRawValue) ?? .medium }
        set { flowIntensityRawValue = newValue.rawValue }
    }
}
