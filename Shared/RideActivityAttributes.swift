import Foundation
import ActivityKit
import SwiftUI

/// The four-tier escalation ladder that powers every alert decision in RideGuard.
///
/// The whole product philosophy lives here: most of the time nothing scary is
/// happening, so we stay quiet (`normal`). When the driver deviates but is still
/// clearly heading to the destination we *reassure* instead of alarm
/// (`alternate`). Only a genuine problem escalates to `checkIn`, and only an
/// unanswered check-in (or a manual SOS) becomes an `emergency`.
public enum RideAlertTier: String, Codable, Hashable, CaseIterable, Sendable {
    case normal
    case alternate
    case checkIn
    case emergency

    public var title: String {
        switch self {
        case .normal:    return "On track"
        case .alternate: return "New route"
        case .checkIn:   return "Are you okay?"
        case .emergency: return "Emergency"
        }
    }

    /// SF Symbol used across the app and the Live Activity for this tier.
    public var symbol: String {
        switch self {
        case .normal:    return "checkmark.shield.fill"
        case .alternate: return "arrow.triangle.branch"
        case .checkIn:   return "questionmark.circle.fill"
        case .emergency: return "exclamationmark.triangle.fill"
        }
    }

    /// Rank used to decide whether a new assessment is an escalation.
    public var severity: Int {
        switch self {
        case .normal:    return 0
        case .alternate: return 1
        case .checkIn:   return 2
        case .emergency: return 3
        }
    }
}

/// Why the driver left the planned route. Only meaningful for `.alternate`,
/// this is what turns a scary "OFF ROUTE" into a reassuring explanation.
public enum AlternateRouteReason: String, Codable, Hashable, Sendable {
    case traffic
    case faster
    case roadClosure
    case pickupDetour

    public var explanation: String {
        switch self {
        case .traffic:     return "Heavier traffic on your usual road"
        case .faster:      return "This route is a few minutes faster"
        case .roadClosure: return "Road closure ahead on the usual route"
        case .pickupDetour:return "Minor detour, still heading to your stop"
        }
    }
}

/// Shared between the app and the widget extension. This is the contract that
/// ActivityKit uses to render the Live Activity on the Lock Screen and in the
/// Dynamic Island.
public struct RideActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var tier: RideAlertTier
        public var etaMinutes: Int
        public var distanceRemainingKm: Double
        public var progress: Double            // 0...1 along the planned route
        public var headline: String
        public var detail: String
        public var speedKmh: Int
        /// When set (check-in tier), the Live Activity shows a live countdown.
        public var countdownEndsAt: Date?

        public init(
            tier: RideAlertTier,
            etaMinutes: Int,
            distanceRemainingKm: Double,
            progress: Double,
            headline: String,
            detail: String,
            speedKmh: Int,
            countdownEndsAt: Date? = nil
        ) {
            self.tier = tier
            self.etaMinutes = etaMinutes
            self.distanceRemainingKm = distanceRemainingKm
            self.progress = progress
            self.headline = headline
            self.detail = detail
            self.speedKmh = speedKmh
            self.countdownEndsAt = countdownEndsAt
        }
    }

    public var tripId: String
    public var destinationName: String
    public var driverName: String
    public var vehicle: String
    public var plate: String

    public init(
        tripId: String,
        destinationName: String,
        driverName: String,
        vehicle: String,
        plate: String
    ) {
        self.tripId = tripId
        self.destinationName = destinationName
        self.driverName = driverName
        self.vehicle = vehicle
        self.plate = plate
    }
}

/// Colors are defined once and reused by both the app UI and the widget so the
/// experience feels like one product.
public extension RideAlertTier {
    var tint: Color {
        switch self {
        case .normal:    return Color(red: 0.24, green: 0.80, blue: 0.55)
        case .alternate: return Color(red: 0.30, green: 0.62, blue: 0.98)
        case .checkIn:   return Color(red: 0.98, green: 0.74, blue: 0.20)
        case .emergency: return Color(red: 0.95, green: 0.30, blue: 0.31)
        }
    }
}
