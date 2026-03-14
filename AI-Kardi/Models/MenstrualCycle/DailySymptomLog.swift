import SwiftData
import Foundation

@Model
class DailySymptomLog {
    var id: UUID = UUID()
    var date: Date = Date()
    var symptomsRawValue: String = ""
    var cervicalMucusRawValue: String?
    var ovulationTestRawValue: String?
    var basalBodyTemperature: Double?
    var notes: String = ""
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        date: Date,
        symptoms: [CycleSymptom] = [],
        cervicalMucus: CervicalMucusType? = nil,
        ovulationTestResult: OvulationTestResult? = nil,
        basalBodyTemperature: Double? = nil,
        notes: String = "",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.date = date
        self.symptomsRawValue = symptoms.map(\.rawValue).joined(separator: ",")
        self.cervicalMucusRawValue = cervicalMucus?.rawValue
        self.ovulationTestRawValue = ovulationTestResult?.rawValue
        self.basalBodyTemperature = basalBodyTemperature
        self.notes = notes
        self.createdAt = createdAt
    }

    // MARK: - Computed Properties

    var symptoms: [CycleSymptom] {
        get {
            guard !symptomsRawValue.isEmpty else { return [] }
            return symptomsRawValue.split(separator: ",").compactMap {
                CycleSymptom(rawValue: String($0))
            }
        }
        set {
            symptomsRawValue = newValue.map(\.rawValue).joined(separator: ",")
        }
    }

    var cervicalMucus: CervicalMucusType? {
        get { cervicalMucusRawValue.flatMap { CervicalMucusType(rawValue: $0) } }
        set { cervicalMucusRawValue = newValue?.rawValue }
    }

    var ovulationTestResult: OvulationTestResult? {
        get { ovulationTestRawValue.flatMap { OvulationTestResult(rawValue: $0) } }
        set { ovulationTestRawValue = newValue?.rawValue }
    }
}
