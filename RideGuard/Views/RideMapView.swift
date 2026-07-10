import SwiftUI
import MapKit
import UIKit

/// MKMapView wrapper (iOS 16 has no SwiftUI polyline support). Draws the planned
/// route as a dashed guide, the actual driven path tinted by the current tier,
/// plus destination and live-car annotations.
struct RideMapView: UIViewRepresentable {
    var planned: [CLLocationCoordinate2D]
    var breadcrumb: [CLLocationCoordinate2D]
    var current: CLLocationCoordinate2D?
    var destination: Place
    var tier: RideAlertTier

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.overrideUserInterfaceStyle = .dark
        map.showsUserLocation = false
        map.pointOfInterestFilter = .excludingAll
        map.isRotateEnabled = false
        map.isPitchEnabled = false
        // This map is a glanceable status display embedded in a ScrollView, so
        // disable its own pan/zoom gestures — otherwise the map swallows the
        // drag and the page can't be scrolled.
        map.isScrollEnabled = false
        map.isZoomEnabled = false
        if let region = Self.region(planned) { map.setRegion(region, animated: false) }
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.removeOverlays(map.overlays)
        map.removeAnnotations(map.annotations)

        if planned.count > 1 {
            let line = MKPolyline(coordinates: planned, count: planned.count)
            line.title = "planned"
            map.addOverlay(line)
        }
        if breadcrumb.count > 1 {
            let line = MKPolyline(coordinates: breadcrumb, count: breadcrumb.count)
            line.title = "driven"
            map.addOverlay(line)
        }
        context.coordinator.tierColor = UIColor(tier.tint)

        let dest = MKPointAnnotation()
        dest.coordinate = destination.coordinate
        dest.title = destination.name
        map.addAnnotation(dest)

        if let current {
            let car = CarAnnotation()
            car.coordinate = current
            map.addAnnotation(car)
        }
    }

    private static func region(_ coords: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard !coords.isEmpty else { return nil }
        let lats = coords.map(\.latitude), lons = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(
            latitude: (lats.min()! + lats.max()!) / 2,
            longitude: (lons.min()! + lons.max()!) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: (lats.max()! - lats.min()!) * 1.6 + 0.01,
            longitudeDelta: (lons.max()! - lons.min()!) * 1.6 + 0.01
        )
        return MKCoordinateRegion(center: center, span: span)
    }

    final class CarAnnotation: NSObject, MKAnnotation {
        var coordinate = CLLocationCoordinate2D()
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var tierColor: UIColor = .systemGreen

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let line = overlay as? MKPolyline else {
                return MKOverlayRenderer(overlay: overlay)
            }
            let renderer = MKPolylineRenderer(polyline: line)
            if line.title == "planned" {
                renderer.strokeColor = UIColor.white.withAlphaComponent(0.35)
                renderer.lineWidth = 4
                renderer.lineDashPattern = [2, 6]
            } else {
                renderer.strokeColor = tierColor
                renderer.lineWidth = 6
                renderer.lineCap = .round
            }
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is CarAnnotation {
                let id = "car"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                    ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                view.image = Self.carImage(color: tierColor)
                view.centerOffset = .zero
                return view
            }
            if annotation is MKPointAnnotation {
                let id = "dest"
                let marker = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                    ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: id)
                marker.annotation = annotation
                marker.markerTintColor = .systemRed
                marker.glyphImage = UIImage(systemName: "flag.checkered")
                return marker
            }
            return nil
        }

        private static func carImage(color: UIColor) -> UIImage? {
            let cfg = UIImage.SymbolConfiguration(pointSize: 26, weight: .bold)
            let base = UIImage(systemName: "location.north.circle.fill", withConfiguration: cfg)
            return base?.withTintColor(color, renderingMode: .alwaysOriginal)
        }
    }
}
