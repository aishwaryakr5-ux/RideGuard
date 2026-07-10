import Foundation
import CoreLocation

/// A single GPS observation fed into the engine.
struct LocationSample: Equatable {
    let coordinate: CLLocationCoordinate2D
    let timestamp: Date
    let speedKmh: Double

    static func == (lhs: LocationSample, rhs: LocationSample) -> Bool {
        lhs.timestamp == rhs.timestamp
            && lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
    }
}

/// The engine's verdict for one moment in the trip.
struct DeviationAssessment {
    var tier: RideAlertTier
    var corridorDistanceMeters: Double
    var remainingKm: Double
    var etaMinutes: Int
    var progress: Double
    var speedKmh: Int
    var reason: AlternateRouteReason?
    var headline: String
    var detail: String
    var isStopped: Bool
}

/// The brain of RideGuard.
///
/// Given the planned route and a stream of location samples, it decides which
/// escalation tier we're in. The design goal is *low false-alarm rate*: leaving
/// the drawn line is NOT enough to alarm. We only raise a check-in when the car
/// is off-corridor AND failing to make progress toward the destination (or has
/// stopped somewhere odd). Off-corridor but still closing the distance is a
/// reassuring "new route" instead.
final class DeviationEngine {

    struct Config {
        /// Within this many meters of the planned line we consider "on route".
        var onRouteRadius: Double = 55
        /// Beyond this many meters we consider the car to have left the corridor.
        var offRouteRadius: Double = 130
        /// Speeds below this (km/h) count as "stopped".
        var stopSpeedThreshold: Double = 3
        /// How long a car may sit still (away from the destination) before we
        /// treat it as an odd stop worth a check-in.
        var stopDurationForConcern: TimeInterval = 45
        /// Stops within this radius of the destination are expected (arrival).
        var nearDestinationRadius: Double = 180
        /// Look-back window used to judge whether the trip is making progress.
        var progressWindow: TimeInterval = 18
        /// Minimum distance (m) the trip must close within the window to count
        /// as "still progressing" toward the destination.
        var minProgressMeters: Double = 35
        /// Fallback average speed for ETA when we have no live speed.
        var averageSpeedKmh: Double = 26
        /// What reason to surface when we detect a benign alternate route.
        var assumedAlternateReason: AlternateRouteReason = .traffic
    }

    let route: PlannedRoute
    var config: Config

    private var history: [LocationSample] = []
    private var stoppedSince: Date?

    init(route: PlannedRoute, config: Config = Config()) {
        self.route = route
        self.config = config
    }

    func reset() {
        history.removeAll()
        stoppedSince = nil
    }

    // MARK: - Core

    func assess(_ sample: LocationSample) -> DeviationAssessment {
        history.append(sample)
        trimHistory(before: sample.timestamp)

        let coord = sample.coordinate
        let corridor = GeoMath.nearest(to: coord, on: route.polyline).distance
        let remainingMeters = GeoMath.remainingDistance(from: coord, along: route.polyline)
        let totalLength = max(route.totalLength, 1)
        let progress = min(1, max(0, 1 - remainingMeters / totalLength))

        let distanceToDest = GeoMath.haversine(coord, route.destination.coordinate)
        let isStopped = sample.speedKmh <= config.stopSpeedThreshold
        updateStopTracking(isStopped: isStopped, at: sample.timestamp)

        let eta = estimateETA(remainingMeters: remainingMeters)
        let speedInt = Int(sample.speedKmh.rounded())

        // 1. Arrived / basically there.
        if distanceToDest <= config.nearDestinationRadius && remainingMeters <= config.nearDestinationRadius {
            return DeviationAssessment(
                tier: .normal,
                corridorDistanceMeters: corridor,
                remainingKm: remainingMeters / 1000,
                etaMinutes: eta,
                progress: progress,
                speedKmh: speedInt,
                reason: nil,
                headline: "Almost there",
                detail: "Arriving at \(route.destination.name)",
                isStopped: isStopped
            )
        }

        // 2. Odd stop: sitting still, not near destination, for too long.
        if let stoppedSince,
           sample.timestamp.timeIntervalSince(stoppedSince) >= config.stopDurationForConcern,
           distanceToDest > config.nearDestinationRadius {
            let secs = Int(sample.timestamp.timeIntervalSince(stoppedSince))
            return DeviationAssessment(
                tier: .checkIn,
                corridorDistanceMeters: corridor,
                remainingKm: remainingMeters / 1000,
                etaMinutes: eta,
                progress: progress,
                speedKmh: speedInt,
                reason: nil,
                headline: "Stopped for a while",
                detail: "Car hasn't moved for \(secs)s away from your stop",
                isStopped: true
            )
        }

        // 3. On route → all good.
        if corridor <= config.onRouteRadius {
            return DeviationAssessment(
                tier: .normal,
                corridorDistanceMeters: corridor,
                remainingKm: remainingMeters / 1000,
                etaMinutes: eta,
                progress: progress,
                speedKmh: speedInt,
                reason: nil,
                headline: "On the expected route",
                detail: "\(String(format: "%.1f", remainingMeters / 1000)) km to \(route.destination.name)",
                isStopped: isStopped
            )
        }

        // 4. Off the corridor. The important fork: progressing or not?
        if corridor > config.offRouteRadius {
            if isMakingProgress(currentRemaining: remainingMeters, now: sample.timestamp) {
                // Benign alternate route → reassure, don't alarm.
                let reason = config.assumedAlternateReason
                return DeviationAssessment(
                    tier: .alternate,
                    corridorDistanceMeters: corridor,
                    remainingKm: remainingMeters / 1000,
                    etaMinutes: eta,
                    progress: progress,
                    speedKmh: speedInt,
                    reason: reason,
                    headline: "Driver took a different route",
                    detail: reason.explanation,
                    isStopped: isStopped
                )
            } else {
                // Off-route AND not getting closer → this is the real worry.
                return DeviationAssessment(
                    tier: .checkIn,
                    corridorDistanceMeters: corridor,
                    remainingKm: remainingMeters / 1000,
                    etaMinutes: eta,
                    progress: progress,
                    speedKmh: speedInt,
                    reason: nil,
                    headline: "Heading away from your route",
                    detail: "\(Int(corridor)) m off route and not getting closer",
                    isStopped: isStopped
                )
            }
        }

        // 5. In the grey band between on-route and off-route: stay calm but note it.
        return DeviationAssessment(
            tier: .normal,
            corridorDistanceMeters: corridor,
            remainingKm: remainingMeters / 1000,
            etaMinutes: eta,
            progress: progress,
            speedKmh: speedInt,
            reason: nil,
            headline: "Slight detour",
            detail: "Still tracking toward \(route.destination.name)",
            isStopped: isStopped
        )
    }

    // MARK: - Helpers

    private func trimHistory(before now: Date) {
        let cutoff = now.addingTimeInterval(-max(config.progressWindow, 60) - 5)
        history.removeAll { $0.timestamp < cutoff }
    }

    private func updateStopTracking(isStopped: Bool, at time: Date) {
        if isStopped {
            if stoppedSince == nil { stoppedSince = time }
        } else {
            stoppedSince = nil
        }
    }

    /// Is the remaining distance meaningfully smaller than it was a window ago?
    private func isMakingProgress(currentRemaining: Double, now: Date) -> Bool {
        guard let past = history.first(where: {
            now.timeIntervalSince($0.timestamp) >= config.progressWindow
        }) else {
            return (history.last?.speedKmh ?? 0) > config.stopSpeedThreshold
        }
        let pastRemaining = GeoMath.remainingDistance(from: past.coordinate, along: route.polyline)
        return (pastRemaining - currentRemaining) >= config.minProgressMeters
    }

    private func estimateETA(remainingMeters: Double) -> Int {
        let recent = history.suffix(6).map(\.speedKmh).filter { $0 > 1 }
        let avgSpeed = recent.isEmpty
            ? config.averageSpeedKmh
            : recent.reduce(0, +) / Double(recent.count)
        let speed = max(avgSpeed, 8)
        let minutes = (remainingMeters / 1000) / speed * 60
        return max(1, Int(minutes.rounded()))
    }
}
