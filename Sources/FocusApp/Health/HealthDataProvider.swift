import Foundation
import HealthKit

/// Toegang tot Apple Health, achter een protocol zodat de rest van de app (en de tests) zonder
/// HealthKit werkt. HealthKit werkt in de simulator-CI niet volledig; daar gebruiken we `MockHealthProvider`.
protocol HealthDataProvider: AnyObject {
    /// Of Apple Health op dit toestel bestaat (op sommige iPads niet).
    var isAvailable: Bool { get }
    /// Of het systeemscherm van Apple Health nog nooit is getoond voor onze gegevenstypen.
    /// Let op: iOS vertelt nooit of iemand lezen heeft geweigerd. Een lege uitkomst kan dus
    /// "geen toestemming" of "geen gegevens" betekenen; beide behandelen we neutraal.
    func needsAuthorizationRequest() async -> Bool
    /// Toont het systeemscherm van Apple Health (alleen lezen: slaap en stappen).
    func requestAuthorization() async throws
    func sleepSamples(in interval: DateInterval) async throws -> [SleepSample]
    /// Stappen in het interval, of nil als er niets is.
    func steps(in interval: DateInterval) async throws -> Int?
}

/// De echte koppeling met HealthKit. Alleen lezen; deze app schrijft nooit naar Apple Health.
final class HealthKitProvider: HealthDataProvider {
    private let store = HKHealthStore()

    /// De enige typen die Outstudy leest (strategie sectie 14: alleen wat nodig is).
    static var readTypes: Set<HKObjectType> {
        [HKCategoryType(.sleepAnalysis), HKQuantityType(.stepCount)]
    }

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func needsAuthorizationRequest() async -> Bool {
        guard isAvailable else { return false }
        do {
            let status = try await store.statusForAuthorizationRequest(toShare: [], read: Self.readTypes)
            return status != .unnecessary
        } catch {
            return true
        }
    }

    func requestAuthorization() async throws {
        guard isAvailable else { return }
        try await store.requestAuthorization(toShare: [], read: Self.readTypes)
    }

    func sleepSamples(in interval: DateInterval) async throws -> [SleepSample] {
        let type = HKCategoryType(.sleepAnalysis)
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end, options: [])
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit,
                                      sortDescriptors: nil) { _, samples, error in
                if let error {
                    if Self.isNoData(error) { continuation.resume(returning: []) } else { continuation.resume(throwing: error) }
                    return
                }
                let asleep = HKCategoryValueSleepAnalysis.allAsleepValues
                let result: [SleepSample] = (samples as? [HKCategorySample] ?? []).compactMap { sample in
                    guard let value = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { return nil }
                    if asleep.contains(value) {
                        return SleepSample(start: sample.startDate, end: sample.endDate, kind: .asleep)
                    }
                    if value == .inBed {
                        return SleepSample(start: sample.startDate, end: sample.endDate, kind: .inBed)
                    }
                    return nil // wakker
                }
                continuation.resume(returning: result)
            }
            store.execute(query)
        }
    }

    func steps(in interval: DateInterval) async throws -> Int? {
        let type = HKQuantityType(.stepCount)
        let predicate = HKQuery.predicateForSamples(withStart: interval.start, end: interval.end, options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            // HKStatisticsQuery haalt dubbele stappen van iPhone en Apple Watch er zelf uit.
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                          options: .cumulativeSum) { _, statistics, error in
                if let error {
                    if Self.isNoData(error) { continuation.resume(returning: nil) } else { continuation.resume(throwing: error) }
                    return
                }
                let steps = statistics?.sumQuantity().map { Int($0.doubleValue(for: .count())) }
                continuation.resume(returning: steps)
            }
            store.execute(query)
        }
    }

    private static func isNoData(_ error: Error) -> Bool {
        (error as? HKError)?.code == .errorNoData
    }
}

/// Nepgegevens voor tests, previews en screenshots in CI. Leest nooit echte gezondheidsgegevens.
final class MockHealthProvider: HealthDataProvider {
    var isAvailable: Bool
    var needsRequest: Bool
    var samples: [SleepSample]
    var stepCount: Int?
    var error: Error?
    private(set) var requestCount = 0
    private(set) var readCount = 0

    init(isAvailable: Bool = true, needsRequest: Bool = true, samples: [SleepSample] = [], stepCount: Int? = nil) {
        self.isAvailable = isAvailable
        self.needsRequest = needsRequest
        self.samples = samples
        self.stepCount = stepCount
    }

    func needsAuthorizationRequest() async -> Bool { isAvailable && needsRequest }

    func requestAuthorization() async throws {
        requestCount += 1
        needsRequest = false
    }

    func sleepSamples(in interval: DateInterval) async throws -> [SleepSample] {
        readCount += 1
        if let error { throw error }
        return samples.filter { $0.end > interval.start && $0.start < interval.end }
    }

    func steps(in interval: DateInterval) async throws -> Int? {
        readCount += 1
        if let error { throw error }
        return stepCount
    }

    /// Een nacht van 23:20 tot 07:00 (7 u 40 min) en 5.240 stappen: "Uitgerust".
    static func demo(now: Date = Date(), calendar: Calendar = .current, needsRequest: Bool = false) -> MockHealthProvider {
        let today = calendar.startOfDay(for: now)
        let start = today.addingTimeInterval(-40 * 60)
        let end = today.addingTimeInterval(7 * 3600)
        return MockHealthProvider(needsRequest: needsRequest,
                                  samples: [SleepSample(start: start, end: end, kind: .asleep)],
                                  stepCount: 5_240)
    }
}
