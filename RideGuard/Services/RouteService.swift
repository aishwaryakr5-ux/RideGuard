import Foundation
import MapKit
import CoreLocation

/// Fetches place search results and driving routes via Apple MapKit.
/// This is what turns a user-picked destination into the polyline the
/// DeviationEngine compares live GPS against.
enum RouteService {
    enum RouteError: LocalizedError {
        case noRoute
        case directionsFailed(String)

        var errorDescription: String? {
            switch self {
            case .noRoute:
                return "Couldn't find a driving route to that destination."
            case .directionsFailed(let message):
                return message
            }
        }
    }

    /// Search for places near an optional region (usually the user's location).
    static func searchPlaces(
        query: String,
        near coordinate: CLLocationCoordinate2D?
    ) async throws -> [Place] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = [.pointOfInterest, .address]
        if let coordinate {
            request.region = MKCoordinateRegion(
                center: coordinate,
                latitudinalMeters: 40_000,
                longitudinalMeters: 40_000
            )
        }

        let response = try await MKLocalSearch(request: request).start()
        return response.mapItems.compactMap { item in
            guard let name = item.name ?? item.placemark.title else { return nil }
            let c = item.placemark.coordinate
            return Place(name: name, latitude: c.latitude, longitude: c.longitude)
        }
    }

    /// Ask MapKit for the expected automobile route from origin → destination.
    static func fetchDrivingRoute(
        from origin: Place,
        to destination: Place
    ) async throws -> PlannedRoute {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.coordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination.coordinate))
        request.transportType = .automobile
        request.requestsAlternateRoutes = false

        do {
            let response = try await MKDirections(request: request).calculate()
            guard let route = response.routes.first else { throw RouteError.noRoute }
            let polyline = Self.coordinates(from: route.polyline)
            guard polyline.count >= 2 else { throw RouteError.noRoute }
            return PlannedRoute(origin: origin, destination: destination, polyline: polyline)
        } catch let error as RouteError {
            throw error
        } catch {
            throw RouteError.directionsFailed(error.localizedDescription)
        }
    }

    private static func coordinates(from polyline: MKPolyline) -> [CLLocationCoordinate2D] {
        var coords = Array(repeating: CLLocationCoordinate2D(), count: polyline.pointCount)
        polyline.getCoordinates(&coords, range: NSRange(location: 0, length: polyline.pointCount))
        return coords
    }
}
