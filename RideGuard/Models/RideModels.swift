import Foundation
import CoreLocation

/// A named point on the map (origin, destination, guardian home, etc.).
struct Place: Hashable, Codable {
    var name: String
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(name: String, latitude: Double, longitude: Double) {
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
    }

    init(name: String, _ coordinate: CLLocationCoordinate2D) {
        self.name = name
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
    }
}

/// The route RideGuard *expects* the driver to take. Deviation is measured
/// against this line.
struct PlannedRoute {
    var origin: Place
    var destination: Place
    var polyline: [CLLocationCoordinate2D]

    var totalLength: Double { GeoMath.totalLength(of: polyline) }
}

/// A trusted contact who receives live location + audio if things escalate.
struct Guardian: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var phone: String
    var relationship: String
}

/// The demo scenarios that drive the on-device simulation. Each one keeps the
/// *planned* route fixed but changes what the car actually does, so you can show
/// off every branch of the engine without leaving your desk.
enum RideScenario: String, CaseIterable, Identifiable {
    case onRoute
    case alternateTraffic
    case wrongTurn
    case oddStop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .onRoute:          return "On route"
        case .alternateTraffic: return "Alternate route"
        case .wrongTurn:        return "Wrong turn"
        case .oddStop:          return "Odd stop"
        }
    }

    var subtitle: String {
        switch self {
        case .onRoute:          return "Driver follows the expected path"
        case .alternateTraffic: return "Different road, still heading to you"
        case .wrongTurn:        return "Driver heads away from destination"
        case .oddStop:          return "Car stops in an odd place"
        }
    }

    var symbol: String {
        switch self {
        case .onRoute:          return "checkmark.circle"
        case .alternateTraffic: return "arrow.triangle.branch"
        case .wrongTurn:        return "arrow.uturn.left"
        case .oddStop:          return "pause.circle"
        }
    }

    var alternateReason: AlternateRouteReason {
        switch self {
        case .alternateTraffic: return .traffic
        default:                return .faster
        }
    }
}

/// All the fixed demo content lives here.
enum SampleData {

    static let origin = Place(name: "HITEC City", latitude: 17.4483, longitude: 78.3915)
    static let destination = Place(name: "Charminar", latitude: 17.3616, longitude: 78.4747)

    /// The planned route: a handful of anchor points heading south-east across
    /// Hyderabad. The simulator interpolates between them for smooth motion.
    static let plannedPolyline: [CLLocationCoordinate2D] = [
        .init(latitude: 17.4483, longitude: 78.3915),
        .init(latitude: 17.4300, longitude: 78.4050),
        .init(latitude: 17.4150, longitude: 78.4200),
        .init(latitude: 17.4000, longitude: 78.4350),
        .init(latitude: 17.3850, longitude: 78.4480),
        .init(latitude: 17.3720, longitude: 78.4600),
        .init(latitude: 17.3616, longitude: 78.4747)
    ]

    static var plannedRoute: PlannedRoute {
        PlannedRoute(origin: origin, destination: destination, polyline: plannedPolyline)
    }

    /// The path the car actually drives for each scenario.
    static func drivenPath(for scenario: RideScenario) -> [CLLocationCoordinate2D] {
        switch scenario {
        case .onRoute:
            return plannedPolyline

        case .alternateTraffic:
            // Parallel road offset ~300 m to the north-east through the middle,
            // rejoining before the destination. Off-corridor but always closing
            // the gap to Charminar.
            return [
                .init(latitude: 17.4483, longitude: 78.3915),
                .init(latitude: 17.4330, longitude: 78.4095),
                .init(latitude: 17.4185, longitude: 78.4255),
                .init(latitude: 17.4035, longitude: 78.4405),
                .init(latitude: 17.3870, longitude: 78.4505),
                .init(latitude: 17.3720, longitude: 78.4600),
                .init(latitude: 17.3616, longitude: 78.4747)
            ]

        case .wrongTurn:
            // Follows the plan briefly, then veers north-west — away from the
            // destination. Distance-to-dest grows, so the engine escalates.
            return [
                .init(latitude: 17.4483, longitude: 78.3915),
                .init(latitude: 17.4300, longitude: 78.4050),
                .init(latitude: 17.4150, longitude: 78.4200),
                .init(latitude: 17.4210, longitude: 78.4090),
                .init(latitude: 17.4320, longitude: 78.3940),
                .init(latitude: 17.4470, longitude: 78.3790),
                .init(latitude: 17.4620, longitude: 78.3650)
            ]

        case .oddStop:
            // Drives to a mid-point then simply stops there (handled by the
            // simulator, which stops advancing and reports zero speed).
            return [
                .init(latitude: 17.4483, longitude: 78.3915),
                .init(latitude: 17.4300, longitude: 78.4050),
                .init(latitude: 17.4150, longitude: 78.4200)
            ]
        }
    }

    static let defaultGuardians: [Guardian] = [
        Guardian(name: "Amma", phone: "+91 98••• •••21", relationship: "Mother"),
        Guardian(name: "Rohan", phone: "+91 90••• •••07", relationship: "Best friend")
    ]

    static let driver = (name: "Suresh K.", vehicle: "White Maruti Dzire", plate: "TS 09 AB 4321")
}
