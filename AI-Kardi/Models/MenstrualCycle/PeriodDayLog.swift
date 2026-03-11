import SwiftData
import Foundation

@Model
final class PeriodDayLog {
    @Attribute(.unique) var id: UUID
    var date: Date
    var flowIntensityRawValue: String
    var periodRecord: PeriodRecord?
    var createdAt: Date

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
