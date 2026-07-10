import Foundation
import CoreLocation

/// Real CoreLocation wrapper. Demo trips use `RideSimulator`; live trips point
/// `onSample` at this service so the same DeviationEngine consumes phone GPS.
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {

    var onSample: ((LocationSample) -> Void)?

    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    @Published private(set) var lastCoordinate: CLLocationCoordinate2D?

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
        manager.distanceFilter = 10
        lastCoordinate = manager.location?.coordinate
        authorization = manager.authorizationStatus
    }

    func requestAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    func startTracking() {
        // Background updates require Always auth; with When In Use we still get
        // foreground (and brief background) fixes without crashing.
        if manager.authorizationStatus == .authorizedAlways {
            manager.allowsBackgroundLocationUpdates = true
        }
        manager.pausesLocationUpdatesAutomatically = false
        manager.startUpdatingLocation()
    }

    func stopTracking() {
        manager.stopUpdatingLocation()
        if manager.allowsBackgroundLocationUpdates {
            manager.allowsBackgroundLocationUpdates = false
        }
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if authorization == .authorizedWhenInUse || authorization == .authorizedAlways {
            lastCoordinate = manager.location?.coordinate
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        lastCoordinate = loc.coordinate
        let speedKmh = max(0, loc.speed) * 3.6
        onSample?(LocationSample(
            coordinate: loc.coordinate,
            timestamp: loc.timestamp,
            speedKmh: speedKmh
        ))
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("[RideGuard] Location error: \(error.localizedDescription)")
    }
}
