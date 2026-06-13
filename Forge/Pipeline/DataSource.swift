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

/// Switched to LiveSensorDataSource — real HealthKit on device, MockDataSource fallback on simulator.
typealias ActiveDataSource = LiveSensorDataSource
