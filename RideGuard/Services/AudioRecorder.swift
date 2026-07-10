import Foundation
import AVFoundation

/// Captures a short audio clip when the trip escalates, so guardians get context
/// ("what's happening") and there's an evidence trail. In production this would
/// be a rolling ~60s buffer continuously overwritten; here we start capturing at
/// the check-in tier so the clip already exists by the time an emergency fires.
///
/// Everything is wrapped defensively: on a Simulator without a microphone we
/// fall back to a simulated capture so the demo never crashes.
@MainActor
final class AudioRecorder: ObservableObject {

    @Published private(set) var isRecording = false
    @Published private(set) var elapsed: TimeInterval = 0
    @Published private(set) var lastClipURL: URL?
    @Published private(set) var usingSimulatedCapture = false

    private var recorder: AVAudioRecorder?
    private var ticker: Timer?
    private var startedAt: Date?

    func startRollingCapture() {
        guard !isRecording else { return }
        startedAt = Date()
        elapsed = 0
        isRecording = true
        startTicker()

        #if targetEnvironment(simulator)
        usingSimulatedCapture = true
        return
        #else
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("rideguard-\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 12_000,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ]
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.record()
            recorder = rec
            lastClipURL = url
            usingSimulatedCapture = false
        } catch {
            usingSimulatedCapture = true
            print("[RideGuard] Audio capture fell back to simulated: \(error)")
        }
        #endif
    }

    func stop() {
        recorder?.stop()
        recorder = nil
        ticker?.invalidate()
        ticker = nil
        isRecording = false
        #if !targetEnvironment(simulator)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    private func startTicker() {
        ticker?.invalidate()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let startedAt = self.startedAt else { return }
                self.elapsed = Date().timeIntervalSince(startedAt)
            }
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }
}
