import SwiftUI

/// The emergency surface. Shows exactly what RideGuard is doing on the user's
/// behalf — live location, audio, guardian notifications — plus the one-tap
/// Call Police action and a way to stand everything down.
struct EmergencyView: View {
    @EnvironmentObject var trip: TripViewModel
    @State private var pulse = false

    var body: some View {
        ZStack {
            RideAlertTier.emergency.tint.opacity(0.22).ignoresSafeArea()
            LinearGradient(colors: [.black.opacity(0.6), .black.opacity(0.85)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    header
                    activeActions
                    dispatchLog
                    Spacer(minLength: 8)
                    buttons
                }
                .padding(20)
            }
        }
        .onAppear { pulse = true }
    }

    private var header: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(RideAlertTier.emergency.tint.opacity(0.25))
                    .frame(width: 96, height: 96)
                    .scaleEffect(pulse ? 1.15 : 0.9)
                    .animation(.easeInOut(duration: 1).repeatForever(autoreverses: true), value: pulse)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundStyle(RideAlertTier.emergency.tint)
            }
            Text("Emergency")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(.white)
            Text("Your guardians are being alerted with your live location.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
        }
        .padding(.top, 12)
    }

    private var activeActions: some View {
        VStack(spacing: 10) {
            statusRow(icon: "location.fill.viewfinder",
                      title: "Live location sharing",
                      subtitle: trip.guardianService.isLiveSharing ? "Active" : "Starting…",
                      on: trip.guardianService.isLiveSharing)
            statusRow(icon: "waveform",
                      title: trip.audioRecorder.usingSimulatedCapture ? "Audio capture (simulated)" : "Audio capture",
                      subtitle: trip.audioRecorder.isRecording
                        ? "Recording · \(Int(trip.audioRecorder.elapsed))s"
                        : "Idle",
                      on: trip.audioRecorder.isRecording)
        }
    }

    private func statusRow(icon: String, title: String, subtitle: String, on: Bool) -> some View {
        GlassCard(padding: 14) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(on ? RideAlertTier.normal.tint : Theme.textSecondary)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Text(subtitle).font(.caption).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Circle().fill(on ? RideAlertTier.normal.tint : Theme.textSecondary.opacity(0.4))
                    .frame(width: 10, height: 10)
            }
        }
    }

    private var dispatchLog: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What we're doing")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            ForEach(trip.guardianService.dispatches) { d in
                GlassCard(padding: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        Text(d.channel.rawValue)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(RideAlertTier.alternate.tint.opacity(0.25), in: Capsule())
                            .foregroundStyle(.white)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(d.recipient).font(.caption.weight(.semibold)).foregroundStyle(.white)
                            Text(d.detail).font(.caption).foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                    }
                }
            }
        }
    }

    private var buttons: some View {
        VStack(spacing: 12) {
            if trip.dialPoliceEnabled {
                Button {
                    trip.dialPolice()
                } label: {
                    Label("Call Police (\(trip.policeNumber))", systemImage: "phone.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .foregroundStyle(.white)
                        .background(RideAlertTier.emergency.tint, in: RoundedRectangle(cornerRadius: 18))
                }
            }
            Button {
                trip.confirmSafe()
            } label: {
                Text("I'm safe — stand down")
                    .font(.headline)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .foregroundStyle(.black)
                    .background(RideAlertTier.normal.tint, in: RoundedRectangle(cornerRadius: 18))
            }
        }
    }
}
