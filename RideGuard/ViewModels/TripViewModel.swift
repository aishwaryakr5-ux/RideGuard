import Foundation
import CoreLocation
import Combine
import SwiftUI
import UIKit

/// The conductor. Owns the escalation state machine and wires the engine,
/// GPS (live or simulated), Live Activity, audio capture, and guardian alerts.
///
/// Escalation flow:
///   normal / alternate  ── engine assessment, Live Activity stays calm
///   checkIn             ── start countdown + begin audio capture
///     ├─ user taps "I'm safe"   → back to monitoring (tell guardians if needed)
///     └─ countdown hits 0       → EMERGENCY
///   emergency           ── share live location + audio, offer Call Police
@MainActor
final class TripViewModel: ObservableObject {

    // MARK: Trip state
    @Published private(set) var tripActive = false
    @Published private(set) var arrived = false
    @Published private(set) var isLiveTrip = false
    @Published private(set) var activeScenario: RideScenario?
    @Published private(set) var assessment: DeviationAssessment?
    @Published private(set) var effectiveTier: RideAlertTier = .normal
    @Published var plannedRoute = SampleData.plannedRoute

    // MARK: Live-setup state
    @Published var isFetchingRoute = false
    @Published var routeError: String?
    @Published private(set) var lastKnownCoordinate: CLLocationCoordinate2D?

    // MARK: Map state
    @Published private(set) var breadcrumb: [CLLocationCoordinate2D] = []
    @Published private(set) var currentCoordinate: CLLocationCoordinate2D?

    // MARK: Escalation state
    @Published private(set) var countdownRemaining: Int?
    @Published private(set) var emergencyActive = false
    /// Set when the user taps "I'm safe" for an ongoing concern. Prevents the
    /// same unchanged situation (e.g. a sustained odd stop) from immediately
    /// re-triggering the check-in on the next location sample. Cleared once the
    /// ride is clearly fine again (back on route / progressing).
    private var checkInAcknowledged = false

    // MARK: Settings
    @Published var guardians: [Guardian] = SampleData.defaultGuardians
    @Published var dialPoliceEnabled = true
    @Published var policeNumber = "112"
    @Published var checkInSeconds = 15

    // MARK: Sub-services
    let audioRecorder = AudioRecorder()
    let guardianService = GuardianAlertService()
    let locationService = LocationService()

    private var engine: DeviationEngine?
    private var simulator: RideSimulator?
    private let liveActivity = LiveActivityController()
    private var countdownTimer: Timer?
    private var countdownEndsAt: Date?
    private var cancellables = Set<AnyCancellable>()

    init() {
        audioRecorder.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        guardianService.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)
        locationService.objectWillChange
            .sink { [weak self] in self?.objectWillChange.send() }
            .store(in: &cancellables)

        // Keep a lightweight location fix so destination search can bias nearby.
        locationService.onSample = { [weak self] sample in
            Task { @MainActor in
                guard let self else { return }
                self.lastKnownCoordinate = sample.coordinate
                if self.tripActive && self.isLiveTrip {
                    self.handle(sample)
                }
            }
        }
        locationService.requestAuthorization()
    }

    var liveActivitiesAvailable: Bool { liveActivity.areActivitiesEnabled }

    // MARK: - Demo trip (scripted GPS)

    func startTrip(scenario: RideScenario) {
        stopTrip(endActivity: true)

        isLiveTrip = false
        activeScenario = scenario
        arrived = false
        emergencyActive = false
        checkInAcknowledged = false
        breadcrumb = []
        routeError = nil
        plannedRoute = SampleData.plannedRoute
        guardianService.reset()

        var config = DeviationEngine.Config()
        // Demo-friendly timings so escalations happen in seconds, not minutes.
        config.progressWindow = 6
        config.minProgressMeters = 25
        config.stopDurationForConcern = 10
        config.assumedAlternateReason = scenario.alternateReason
        engine = DeviationEngine(route: plannedRoute, config: config)

        let path = SampleData.drivenPath(for: scenario)
        let sim = RideSimulator(holdAtEnd: scenario == .oddStop)
        sim.onSample = { [weak self] sample in
            Task { @MainActor in self?.handle(sample) }
        }
        sim.onArrived = { [weak self] in
            Task { @MainActor in self?.handleArrival() }
        }
        simulator = sim

        tripActive = true
        effectiveTier = .normal
        startLiveActivity()
        sim.start(path: path)
    }

    // MARK: - Live trip (real GPS + MapKit route)

    /// Builds a MapKit driving route to `destination`, then monitors live GPS.
    func startLiveTrip(to destination: Place) async {
        stopTrip(endActivity: true)
        routeError = nil
        isFetchingRoute = true
        defer { isFetchingRoute = false }

        locationService.requestAuthorization()
        // Nudge a fix so we have an origin if possible.
        locationService.startTracking()

        // Brief wait for a first fix when permission was just granted.
        if lastKnownCoordinate == nil {
            try? await Task.sleep(nanoseconds: 800_000_000)
        }

        let originCoord = lastKnownCoordinate
            ?? locationService.lastCoordinate
            ?? SampleData.origin.coordinate
        let origin = Place(name: "Current location", latitude: originCoord.latitude, longitude: originCoord.longitude)

        do {
            let route = try await RouteService.fetchDrivingRoute(from: origin, to: destination)
            beginLiveMonitoring(route: route)
        } catch {
            routeError = error.localizedDescription
            locationService.stopTracking()
        }
    }

    private func beginLiveMonitoring(route: PlannedRoute) {
        isLiveTrip = true
        activeScenario = nil
        arrived = false
        emergencyActive = false
        checkInAcknowledged = false
        breadcrumb = []
        plannedRoute = route
        guardianService.reset()

        var config = DeviationEngine.Config()
        // Real-ride timings (less twitchy than the compressed demo).
        config.progressWindow = 20
        config.minProgressMeters = 40
        config.stopDurationForConcern = 45
        config.assumedAlternateReason = .traffic
        engine = DeviationEngine(route: route, config: config)

        tripActive = true
        effectiveTier = .normal
        startLiveActivity()
        locationService.startTracking()
    }

    func stopTrip(endActivity: Bool = true) {
        simulator?.stop()
        simulator = nil
        locationService.stopTracking()
        cancelCountdown()
        audioRecorder.stop()
        if endActivity { liveActivity.end() }
        tripActive = false
        emergencyActive = false
        countdownRemaining = nil
        isLiveTrip = false
        activeScenario = nil
    }

    // MARK: - External apps

    func openUber(to destination: Place? = nil) {
        let dropoff = destination ?? plannedRoute.destination
        let pickup = currentCoordinate ?? lastKnownCoordinate ?? locationService.lastCoordinate
        RideDeepLinks.openUber(dropoff: dropoff, pickup: pickup)
    }

    func openGoogleMaps(to destination: Place? = nil) {
        let dropoff = destination ?? plannedRoute.destination
        let origin = currentCoordinate ?? lastKnownCoordinate ?? locationService.lastCoordinate ?? plannedRoute.origin.coordinate
        RideDeepLinks.openGoogleMaps(destination: dropoff, origin: origin)
    }

    // MARK: - Sample handling / state machine

    private func handle(_ sample: LocationSample) {
        guard let engine, tripActive else { return }
        let result = engine.assess(sample)
        assessment = result
        currentCoordinate = sample.coordinate
        lastKnownCoordinate = sample.coordinate
        breadcrumb.append(sample.coordinate)

        // Live arrival: near destination and basically stopped / crawling.
        if isLiveTrip,
           result.remainingKm <= 0.12,
           result.speedKmh < 8 {
            handleArrival()
            return
        }

        if emergencyActive {
            pushLiveActivity(for: .emergency, from: result)
            return
        }

        switch result.tier {
        case .normal:
            cancelCountdown()
            checkInAcknowledged = false
            effectiveTier = .normal
        case .alternate:
            cancelCountdown()
            checkInAcknowledged = false
            effectiveTier = .alternate
        case .checkIn:
            if checkInAcknowledged {
                effectiveTier = .normal
                assessment?.headline = "You're safe"
                assessment?.detail = "You marked yourself safe — RideGuard is still watching."
            } else {
                effectiveTier = .checkIn
                beginCountdownIfNeeded()
            }
        case .emergency:
            escalateToEmergency()
        }

        pushLiveActivity(for: effectiveTier, from: assessment ?? result)
    }

    private func handleArrival() {
        guard tripActive else { return }
        arrived = true
        effectiveTier = .normal
        cancelCountdown()
        if let result = assessment { pushLiveActivity(for: .normal, from: result) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            self?.stopTrip(endActivity: true)
        }
    }

    // MARK: - Countdown

    private func beginCountdownIfNeeded() {
        guard countdownRemaining == nil else { return }
        audioRecorder.startRollingCapture()
        countdownRemaining = checkInSeconds
        countdownEndsAt = Date().addingTimeInterval(TimeInterval(checkInSeconds))

        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickCountdown() }
        }
        RunLoop.main.add(t, forMode: .common)
        countdownTimer = t
    }

    private func tickCountdown() {
        guard let remaining = countdownRemaining else { return }
        if remaining <= 1 {
            escalateToEmergency()
        } else {
            countdownRemaining = remaining - 1
        }
    }

    private func cancelCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        countdownRemaining = nil
        countdownEndsAt = nil
    }

    // MARK: - Emergency

    private func escalateToEmergency() {
        cancelCountdown()
        emergencyActive = true
        effectiveTier = .emergency
        if !audioRecorder.isRecording { audioRecorder.startRollingCapture() }

        let coord = currentCoordinate ?? plannedRoute.destination.coordinate
        guardianService.triggerEmergency(
            guardians: guardians,
            location: coord,
            hasAudio: true
        )
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        if let result = assessment { pushLiveActivity(for: .emergency, from: result) }
    }

    func confirmSafe() {
        let wasEmergency = emergencyActive
        cancelCountdown()
        emergencyActive = false
        checkInAcknowledged = true
        effectiveTier = .normal
        assessment?.headline = "You're safe"
        assessment?.detail = "You marked yourself safe — RideGuard is still watching."
        audioRecorder.stop()
        if wasEmergency { guardianService.markResolved(guardians: guardians) }
        if let result = assessment { pushLiveActivity(for: effectiveTier, from: result) }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    func triggerSOS() {
        escalateToEmergency()
    }

    func dialPolice() {
        guard let url = URL(string: "tel://\(policeNumber.filter { $0.isNumber })") else { return }
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - Live Activity plumbing

    private func startLiveActivity() {
        let attributes = RideActivityAttributes(
            tripId: UUID().uuidString,
            destinationName: plannedRoute.destination.name,
            driverName: isLiveTrip ? "Live ride" : SampleData.driver.name,
            vehicle: isLiveTrip ? "Your cab" : SampleData.driver.vehicle,
            plate: isLiveTrip ? "—" : SampleData.driver.plate
        )
        let state = RideActivityAttributes.ContentState(
            tier: .normal,
            etaMinutes: max(1, Int((plannedRoute.totalLength / 1000 / 26 * 60).rounded())),
            distanceRemainingKm: plannedRoute.totalLength / 1000,
            progress: 0,
            headline: "Trip started",
            detail: "Monitoring your route to \(plannedRoute.destination.name)",
            speedKmh: 0,
            countdownEndsAt: nil
        )
        liveActivity.start(attributes: attributes, state: state)
    }

    private func pushLiveActivity(for tier: RideAlertTier, from result: DeviationAssessment) {
        let (headline, detail) = displayText(for: tier, result: result)
        let state = RideActivityAttributes.ContentState(
            tier: tier,
            etaMinutes: result.etaMinutes,
            distanceRemainingKm: result.remainingKm,
            progress: result.progress,
            headline: headline,
            detail: detail,
            speedKmh: result.speedKmh,
            countdownEndsAt: tier == .checkIn ? countdownEndsAt : nil
        )
        liveActivity.update(state)
    }

    private func displayText(for tier: RideAlertTier, result: DeviationAssessment) -> (String, String) {
        switch tier {
        case .emergency:
            return ("Emergency — help alerted", "Live location + audio shared with guardians")
        case .checkIn:
            return ("Are you okay?", result.detail)
        default:
            return (result.headline, result.detail)
        }
    }
}
