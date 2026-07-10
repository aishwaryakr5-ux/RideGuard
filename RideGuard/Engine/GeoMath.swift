import Foundation
import CoreLocation

/// Pure, dependency-free geospatial helpers. Kept free of UIKit/CoreLocation
/// managers so the deviation logic is fully unit-testable.
enum GeoMath {
    static let earthRadius = 6_371_000.0 // meters

    @inline(__always) static func toRadians(_ deg: Double) -> Double { deg * .pi / 180 }
    @inline(__always) static func toDegrees(_ rad: Double) -> Double { rad * 180 / .pi }

    /// Great-circle distance between two coordinates, in meters.
    static func haversine(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let dLat = toRadians(b.latitude - a.latitude)
        let dLon = toRadians(b.longitude - a.longitude)
        let lat1 = toRadians(a.latitude)
        let lat2 = toRadians(b.latitude)
        let h = sin(dLat / 2) * sin(dLat / 2)
              + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// Initial bearing from `a` to `b`, in degrees (0...360).
    static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let lat1 = toRadians(a.latitude), lat2 = toRadians(b.latitude)
        let dLon = toRadians(b.longitude - a.longitude)
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        return (toDegrees(atan2(y, x)) + 360).truncatingRemainder(dividingBy: 360)
    }

    /// Perpendicular ("cross-track") distance from point `p` to the geodesic
    /// segment `a`→`b`, clamped to the segment endpoints. Meters.
    static func distanceToSegment(
        _ p: CLLocationCoordinate2D,
        _ a: CLLocationCoordinate2D,
        _ b: CLLocationCoordinate2D
    ) -> Double {
        let dAB = haversine(a, b)
        if dAB < 1 { return haversine(p, a) }

        let d13 = haversine(a, p) / earthRadius
        let theta13 = toRadians(bearing(from: a, to: p))
        let theta12 = toRadians(bearing(from: a, to: b))

        let crossTrack = asin(max(-1, min(1, sin(d13) * sin(theta13 - theta12)))) * earthRadius
        let alongTrack = acos(max(-1, min(1, cos(d13) / cos(crossTrack / earthRadius)))) * earthRadius

        if alongTrack > dAB { return haversine(p, b) }
        let bearingDiff = abs(theta13 - theta12)
        if bearingDiff > .pi / 2 && bearingDiff < 3 * .pi / 2 { return haversine(p, a) }
        return abs(crossTrack)
    }

    /// Shortest distance from `p` to a polyline, in meters, plus the index of
    /// the nearest segment (its start vertex).
    static func nearest(
        to p: CLLocationCoordinate2D,
        on polyline: [CLLocationCoordinate2D]
    ) -> (distance: Double, segmentIndex: Int) {
        guard polyline.count > 1 else {
            let d = polyline.first.map { haversine(p, $0) } ?? .greatestFiniteMagnitude
            return (d, 0)
        }
        var best = Double.greatestFiniteMagnitude
        var bestIdx = 0
        for i in 0..<(polyline.count - 1) {
            let d = distanceToSegment(p, polyline[i], polyline[i + 1])
            if d < best { best = d; bestIdx = i }
        }
        return (best, bestIdx)
    }

    /// Remaining distance along the route from point `p` to the final vertex.
    static func remainingDistance(
        from p: CLLocationCoordinate2D,
        along polyline: [CLLocationCoordinate2D]
    ) -> Double {
        guard polyline.count > 1 else { return 0 }
        let (_, idx) = nearest(to: p, on: polyline)
        var total = haversine(p, polyline[idx + 1])
        for i in (idx + 1)..<(polyline.count - 1) {
            total += haversine(polyline[i], polyline[i + 1])
        }
        return total
    }

    /// Total length of a polyline in meters.
    static func totalLength(of polyline: [CLLocationCoordinate2D]) -> Double {
        guard polyline.count > 1 else { return 0 }
        var total = 0.0
        for i in 0..<(polyline.count - 1) {
            total += haversine(polyline[i], polyline[i + 1])
        }
        return total
    }
}
