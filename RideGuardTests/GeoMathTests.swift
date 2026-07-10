import XCTest
import CoreLocation
@testable import RideGuard

final class GeoMathTests: XCTestCase {
    func testHaversineOneDegreeLongitudeAtEquator() {
        let d = GeoMath.haversine(.init(latitude: 0, longitude: 0),
                                  .init(latitude: 0, longitude: 1))
        // ~111.2 km per degree of longitude at the equator.
        XCTAssertEqual(d, 111_195, accuracy: 500)
    }

    func testBearingDueEast() {
        let b = GeoMath.bearing(from: .init(latitude: 0, longitude: 0),
                                to: .init(latitude: 0, longitude: 1))
        XCTAssertEqual(b, 90, accuracy: 0.5)
    }

    func testDistanceToSegmentOnLineIsNearZero() {
        let a = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let b = CLLocationCoordinate2D(latitude: 0, longitude: 0.02)
        let mid = CLLocationCoordinate2D(latitude: 0, longitude: 0.01)
        XCTAssertLessThan(GeoMath.distanceToSegment(mid, a, b), 1)
    }

    func testDistanceToSegmentPerpendicularOffset() {
        let a = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let b = CLLocationCoordinate2D(latitude: 0, longitude: 0.02)
        // ~0.001° latitude north of the mid-point ≈ 111 m off the line.
        let off = CLLocationCoordinate2D(latitude: 0.001, longitude: 0.01)
        XCTAssertEqual(GeoMath.distanceToSegment(off, a, b), 111, accuracy: 20)
    }

    func testNearestReturnsCorrectSegmentIndex() {
        let line = [
            CLLocationCoordinate2D(latitude: 0, longitude: 0.0),
            CLLocationCoordinate2D(latitude: 0, longitude: 0.01),
            CLLocationCoordinate2D(latitude: 0, longitude: 0.02)
        ]
        let result = GeoMath.nearest(to: .init(latitude: 0.0001, longitude: 0.015), on: line)
        XCTAssertEqual(result.segmentIndex, 1)
        XCTAssertLessThan(result.distance, 50)
    }

    func testRemainingDistanceAtDestinationIsZero() {
        let line = [
            CLLocationCoordinate2D(latitude: 0, longitude: 0.0),
            CLLocationCoordinate2D(latitude: 0, longitude: 0.05)
        ]
        let remaining = GeoMath.remainingDistance(from: .init(latitude: 0, longitude: 0.05), along: line)
        XCTAssertEqual(remaining, 0, accuracy: 5)
    }

    func testTotalLengthMatchesHaversineForTwoPoints() {
        let a = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        let b = CLLocationCoordinate2D(latitude: 0, longitude: 0.02)
        XCTAssertEqual(GeoMath.totalLength(of: [a, b]), GeoMath.haversine(a, b), accuracy: 1)
    }
}
