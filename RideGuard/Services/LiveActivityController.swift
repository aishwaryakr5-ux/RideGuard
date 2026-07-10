import Foundation
import ActivityKit

/// Thin wrapper around ActivityKit. Owns the single in-flight Live Activity and
/// keeps its content state in sync with the trip. All the glanceable
/// lock-screen / Dynamic Island magic is rendered by the widget extension; this
/// class just feeds it data. Requires iOS 16.2+ (the app's deployment target).
final class LiveActivityController {

    private var activity: Activity<RideActivityAttributes>?

    var isActive: Bool { activity != nil }

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    /// Starts a Live Activity for the trip. No-op if the user disabled them.
    func start(attributes: RideActivityAttributes, state: RideActivityAttributes.ContentState) {
        guard areActivitiesEnabled else { return }
        end() // ensure only one is ever live

        do {
            let content = ActivityContent(state: state, staleDate: nil)
            activity = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
        } catch {
            print("[RideGuard] Failed to start Live Activity: \(error)")
        }
    }

    func update(_ state: RideActivityAttributes.ContentState) {
        guard let activity else { return }
        Task {
            let alert = Self.alertConfiguration(for: state.tier)
            await activity.update(
                ActivityContent(state: state, staleDate: nil),
                alertConfiguration: alert
            )
        }
    }

    func end() {
        guard let activity else { return }
        let finished = activity
        self.activity = nil
        Task {
            await finished.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Only the escalated tiers should break through with a haptic/sound on the
    /// Lock Screen; normal/alternate updates stay silent.
    private static func alertConfiguration(for tier: RideAlertTier) -> AlertConfiguration? {
        switch tier {
        case .normal, .alternate:
            return nil
        case .checkIn:
            return AlertConfiguration(
                title: "Are you okay?",
                body: "Your ride left the expected route. Tap to confirm you're safe.",
                sound: .default
            )
        case .emergency:
            return AlertConfiguration(
                title: "Emergency alert sent",
                body: "Sharing your live location and audio with your guardians.",
                sound: .default
            )
        }
    }
}
