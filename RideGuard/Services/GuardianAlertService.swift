import Foundation
import CoreLocation

/// A single action taken during an escalation, surfaced in the UI so the demo
/// clearly shows *what RideGuard did on the user's behalf*.
struct AlertDispatch: Identifiable, Hashable {
    enum Channel: String {
        case liveLocation = "Live location"
        case audio = "Audio clip"
        case sms = "SMS"
        case resolved = "Resolved"
    }
    let id = UUID()
    let timestamp: Date
    let channel: Channel
    let recipient: String
    let detail: String
}

/// Simulates the guardian-notification backend. The *logic and UX* are real
/// (who gets told what, in what order); actually delivering SMS / a live-share
/// link would be a server concern we stub out for the portfolio build.
@MainActor
final class GuardianAlertService: ObservableObject {

    @Published private(set) var dispatches: [AlertDispatch] = []
    @Published private(set) var isLiveSharing = false

    /// Fired when the escalation reaches emergency: share live location + audio
    /// with every guardian, in that order.
    func triggerEmergency(
        guardians: [Guardian],
        location: CLLocationCoordinate2D,
        hasAudio: Bool
    ) {
        isLiveSharing = true
        let link = shareLink(for: location)

        for g in guardians {
            log(.liveLocation, to: g.name, detail: "Live location shared: \(link)")
            if hasAudio {
                log(.audio, to: g.name, detail: "Streaming live audio from the ride")
            }
            log(.sms, to: g.name,
                detail: "\"I might be in trouble in my ride. Tracking me here.\"")
        }
    }

    /// User confirmed they're fine after an alert had gone out.
    func markResolved(guardians: [Guardian]) {
        guard isLiveSharing else { return }
        isLiveSharing = false
        for g in guardians {
            log(.resolved, to: g.name, detail: "\"False alarm — I'm safe. \u{2764}\u{fe0f}\"")
        }
    }

    func reset() {
        dispatches.removeAll()
        isLiveSharing = false
    }

    // MARK: - Private

    private func log(_ channel: AlertDispatch.Channel, to recipient: String, detail: String) {
        dispatches.insert(
            AlertDispatch(timestamp: Date(), channel: channel, recipient: recipient, detail: detail),
            at: 0
        )
    }

    private func shareLink(for c: CLLocationCoordinate2D) -> String {
        String(format: "rideguard.app/t/%04d", abs((Int(c.latitude * 1e4) ^ Int(c.longitude * 1e4)) % 10000))
    }
}
