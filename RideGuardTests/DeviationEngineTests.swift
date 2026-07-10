import XCTest
import CoreLocation
@testable import RideGuard

final class DeviationEngineTests: XCTestCase {
    /// A simple straight west→east route from (0,0) to (0, 0.05).
    private func makeRoute() -> PlannedRoute {
        PlannedRoute(
            origin: Place(name: "A", latitude: 0, longitude: 0),
            destination: Place(name: "B", latitude: 0, longitude: 0.05),
            polyline: [
                CLLocationCoordinate2D(latitude: 0, longitude: 0.0),
                CLLocationCoordinate2D(latitude: 0, longitude: 0.05)
            ]
        )
    }

    /// Demo-fast timings so escalations resolve within a handful of samples.
    private func fastConfig() -> DeviationEngine.Config {
        var c = DeviationEngine.Config()
        c.progressWindow = 6
        c.minProgressMeters = 25
        c.stopDurationForConcern = 10
        return c
    }

    private func sample(_ lat: Double, _ lon: Double, _ t: Date, speed: Double) -> LocationSample {
        LocationSample(coordinate: .init(latitude: lat, longitude: lon), timestamp: t, speedKmh: speed)
    }

    func testOnRouteStaysNormal() {
        let engine = DeviationEngine(route: makeRoute(), config: fastConfig())
        let base = Date()
        var last: DeviationAssessment?
        for i in 0..<5 {
            last = engine.assess(sample(0, 0.005 * Double(i), base.addingTimeInterval(Double(i) * 3), speed: 30))
        }
        XCTAssertEqual(last?.tier, .normal)
    }

    func testOffRouteButApproachingIsAlternate() {
        let engine = DeviationEngine(route: makeRoute(), config: fastConfig())
        let base = Date()
        var last: DeviationAssessment?
        // ~333 m north of the line (off corridor) while moving east toward the
        // destination — distance-to-destination keeps shrinking.
        let lons = [0.005, 0.012, 0.020, 0.030, 0.040, 0.046]
        for (i, lon) in lons.enumerated() {
            last = engine.assess(sample(0.003, lon, base.addingTimeInterval(Double(i) * 3), speed: 30))
        }
        XCTAssertEqual(last?.tier, .alternate)
    }

    func testOffRouteAndMovingAwayTriggersCheckIn() {
        let engine = DeviationEngine(route: makeRoute(), config: fastConfig())
        let base = Date()
        var last: DeviationAssessment?
        // Off corridor (north) AND heading west, away from the destination.
        let lons = [0.030, 0.024, 0.018, 0.012, 0.006, 0.001]
        for (i, lon) in lons.enumerated() {
            last = engine.assess(sample(0.003, lon, base.addingTimeInterval(Double(i) * 3), speed: 30))
        }
        XCTAssertEqual(last?.tier, .checkIn)
    }

    func testSustainedStopAwayFromDestinationIsCheckIn() {
        let engine = DeviationEngine(route: makeRoute(), config: fastConfig())
        let base = Date()
        var last: DeviationAssessment?
        // Parked on the route but far from the destination for 20s.
        for i in 0..<5 {
            last = engine.assess(sample(0, 0.02, base.addingTimeInterval(Double(i) * 5), speed: 0))
        }
        XCTAssertEqual(last?.tier, .checkIn)
    }
}
