    import Foundation

/// Stub for real HealthKit / sensor integration.
///
/// To activate:
///   1. Change `typealias ActiveDataSource = MockDataSource` → `LiveSensorDataSource`
///      in DataSource.swift.
///   2. Add HealthKit capability in Xcode Signing & Capabilities (paid team required
///      for background delivery; basic read works on free team).
///   3. Implement each method using HKHealthStore queries.
///      See HealthKitManager.swift for query patterns.
///
/// Until then, this returns empty signals so the app degrades gracefully
/// to showing only manual check-off data — no crashes, no stale mock numbers.
@MainActor
final class LiveSensorDataSource: DataSource {
    func signals(for domains: [Domain], days: Int) async -> [DomainSignal] {
        // TODO: query HKHealthStore for each domain's sensor-mapped habits
        return []
    }
}
