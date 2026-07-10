import Foundation
import CoreLocation

/// Replays a driven path over time so every engine branch can be demoed on a
/// stationary simulator or device. Time is compressed (an acceleration factor)
/// so a ~14 km trip plays out in under a minute, while reported speeds stay
/// realistic for the UI and ETA math.
final class RideSimulator {

    var onSample: ((LocationSample) -> Void)?
    var onArrived: (() -> Void)?

    private var timer: Timer?
    private var path: [CLLocationCoordinate2D] = []
    private var segmentLengths: [Double] = []
    private var totalLength: Double = 0
    private var distanceTravelled: Double = 0

    private let tickInterval: TimeInterval = 0.5
    private let baseSpeedKmh: Double
    private let accelerationFactor: Double
    private let holdAtEnd: Bool   // for the "odd stop" scenario

    private(set) var isRunning = false

    init(baseSpeedKmh: Double = 28, accelerationFactor: Double = 34, holdAtEnd: Bool = false) {
        self.baseSpeedKmh = baseSpeedKmh
        self.accelerationFactor = accelerationFactor
        self.holdAtEnd = holdAtEnd
    }

    func start(path: [CLLocationCoordinate2D]) {
        stop()
        guard path.count > 1 else { return }
        self.path = path
        segmentLengths = zip(path, path.dropFirst()).map { GeoMath.haversine($0, $1) }
        totalLength = segmentLengths.reduce(0, +)
        distanceTravelled = 0
        isRunning = true

        emit(at: path[0], speedKmh: baseSpeedKmh)

        let t = Timer(timeInterval: tickInterval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    // MARK: - Private

    private func tick() {
        let metersPerTick = (baseSpeedKmh / 3.6) * tickInterval * accelerationFactor
        distanceTravelled += metersPerTick

        if distanceTravelled >= totalLength {
            let end = path[path.count - 1]
            if holdAtEnd {
                emit(at: end, speedKmh: 0)
            } else {
                emit(at: end, speedKmh: 0)
                stop()
                onArrived?()
            }
            return
        }

        let coord = coordinate(atDistance: distanceTravelled)
        let jitter = Double.random(in: -2...2)
        emit(at: coord, speedKmh: max(0, baseSpeedKmh + jitter))
    }

    private func emit(at coordinate: CLLocationCoordinate2D, speedKmh: Double) {
        onSample?(LocationSample(coordinate: coordinate, timestamp: Date(), speedKmh: speedKmh))
    }

    private func coordinate(atDistance distance: Double) -> CLLocationCoordinate2D {
        var remaining = distance
        for (i, segLen) in segmentLengths.enumerated() {
            if remaining <= segLen {
                let f = segLen > 0 ? remaining / segLen : 0
                return interpolate(path[i], path[i + 1], fraction: f)
            }
            remaining -= segLen
        }
        return path[path.count - 1]
    }

    private func interpolate(
        _ a: CLLocationCoordinate2D,
        _ b: CLLocationCoordinate2D,
        fraction f: Double
    ) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: a.latitude + (b.latitude - a.latitude) * f,
            longitude: a.longitude + (b.longitude - a.longitude) * f
        )
    }
}
