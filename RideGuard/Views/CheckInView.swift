import SwiftUI

/// The "Are you okay?" gate. A countdown gives a scared or incapacitated user a
/// chance to respond before guardians are alerted automatically.
struct CheckInView: View {
    @EnvironmentObject var trip: TripViewModel

    var body: some View {
        VStack {
            Spacer()
            GlassCard(padding: 22) {
                VStack(spacing: 18) {
                    countdownRing

                    VStack(spacing: 6) {
                        Text("Are you okay?")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(trip.assessment?.detail ?? "Your ride left the expected route.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                    }

                    Label("Guardians alerted automatically at 0", systemImage: "person.2.wave.2.fill")
                        .font(.caption)
                        .foregroundStyle(RideAlertTier.checkIn.tint)

                    Button {
                        trip.confirmSafe()
                    } label: {
                        Text("I'm safe")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .foregroundStyle(.black)
                            .background(RideAlertTier.normal.tint, in: RoundedRectangle(cornerRadius: 16))
                    }

                    Button(role: .destructive) {
                        trip.triggerSOS()
                    } label: {
                        Text("This is an emergency")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
            .padding(16)
        }
        .background {
            Color.black.opacity(0.35).ignoresSafeArea()
        }
    }

    private var countdownRing: some View {
        let total = max(trip.checkInSeconds, 1)
        let remaining = trip.countdownRemaining ?? 0
        let fraction = Double(remaining) / Double(total)
        return ZStack {
            Circle().stroke(Theme.cardStroke, lineWidth: 10).frame(width: 108, height: 108)
            Circle()
                .trim(from: 0, to: CGFloat(fraction))
                .stroke(RideAlertTier.checkIn.tint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 108, height: 108)
                .animation(.linear(duration: 1), value: remaining)
            Text("\(remaining)")
                .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
        }
    }
}
