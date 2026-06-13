import Foundation

// MARK: - Protocol

/// Anything that can produce DomainSignals for a given domain/habit structure.
///
/// Conformers today: MockDataSource, LiveSensorDataSource (stub).
/// Future conformers: CloudSyncDataSource, WearableDataSource, etc.
///
/// The protocol takes `[Domain]` so each source can generate signals for whatever
/// domain structure the user has configured (including edited templates).
@MainActor
protocol DataSource: AnyObject {
    /// All signals for the past `days` days across all domains.
    func signals(for domains: [Domain], days: Int) async -> [DomainSignal]
}

// MARK: - Active source alias (one-line swap)

/// Change this to `LiveSensorDataSource` when ready for real data.
/// Every injection point uses this alias — nothing else needs touching.
typealias ActiveDataSource = MockDataSource
