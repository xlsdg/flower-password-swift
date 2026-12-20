import Foundation

/// Monotonic time budget shared by the reads that run before the panel appears.
struct TimeBudget {
    private let deadline: ContinuousClock.Instant

    init(seconds: TimeInterval) {
        deadline = ContinuousClock.now.advanced(by: .seconds(seconds))
    }

    var remaining: TimeInterval {
        let components = (deadline - ContinuousClock.now).components
        return max(0, Double(components.seconds) + Double(components.attoseconds) / 1e18)
    }

    var isExpired: Bool { remaining <= 0 }
}
