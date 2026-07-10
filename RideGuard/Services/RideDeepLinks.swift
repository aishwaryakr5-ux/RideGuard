import Foundation
import CoreLocation
import UIKit

/// Opens Uber or Google Maps with a destination. These are helpers — they do
/// not feed RideGuard trip data. RideGuard still monitors via its own GPS +
/// MapKit planned route.
enum RideDeepLinks {
    /// Uber deep link with dropoff. Falls back to the App Store / web if Uber
    /// isn't installed.
    static func openUber(dropoff: Place, pickup: CLLocationCoordinate2D?) {
        var parts = [
            "action=setPickup",
            "dropoff[latitude]=\(dropoff.latitude)",
            "dropoff[longitude]=\(dropoff.longitude)",
            "dropoff[nickname]=\(urlEncode(dropoff.name))"
        ]
        if let pickup {
            parts.append("pickup[latitude]=\(pickup.latitude)")
            parts.append("pickup[longitude]=\(pickup.longitude)")
        } else {
            parts.append("pickup=my_location")
        }

        let uberURL = URL(string: "uber://?\(parts.joined(separator: "&"))")
        let webURL = URL(string: "https://m.uber.com/ul/?\(parts.joined(separator: "&"))")

        if let uberURL, UIApplication.shared.canOpenURL(uberURL) {
            UIApplication.shared.open(uberURL)
        } else if let webURL {
            UIApplication.shared.open(webURL)
        }
    }

    /// Google Maps directions to the destination (walking/driving UI in Maps).
    static func openGoogleMaps(destination: Place, origin: CLLocationCoordinate2D?) {
        let dest = "\(destination.latitude),\(destination.longitude)"
        let originPart: String
        if let origin {
            originPart = "\(origin.latitude),\(origin.longitude)"
        } else {
            originPart = "Current+Location"
        }

        // Prefer the Google Maps app if installed; otherwise open in Safari.
        let appURL = URL(string: "comgooglemaps://?saddr=\(originPart)&daddr=\(dest)&directionsmode=driving")
        let webURL = URL(string: "https://www.google.com/maps/dir/?api=1&origin=\(originPart)&destination=\(dest)&travelmode=driving")

        if let appURL, UIApplication.shared.canOpenURL(appURL) {
            UIApplication.shared.open(appURL)
        } else if let webURL {
            UIApplication.shared.open(webURL)
        }
    }

    private static func urlEncode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? value
    }
}
