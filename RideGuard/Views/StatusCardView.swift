import SwiftUI

/// The glanceable status card mirrored (in spirit) by the Live Activity.
struct StatusCardView: View {
    let tier: RideAlertTier
    let assessment: DeviationAssessment?

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(Theme.tierGradient(tier)).frame(width: 44, height: 44)
                        Image(systemName: tier.symbol)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(headline)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                if let a = assessment {
                    ProgressView(value: min(1, max(0, a.progress)))
                        .tint(tier.tint)

                    HStack(spacing: 0) {
                        metric(value: "\(a.etaMinutes)", unit: "min ETA", system: "clock")
                        divider
                        metric(value: String(format: "%.1f", a.remainingKm), unit: "km left", system: "point.topleft.down.curvedto.point.bottomright.up")
                        divider
                        metric(value: "\(a.speedKmh)", unit: "km/h", system: "speedometer")
                    }
                }
            }
        }
    }

    private var headline: String {
        if tier == .checkIn { return "Are you okay?" }
        if tier == .emergency { return "Emergency — help alerted" }
        return assessment?.headline ?? tier.title
    }

    private var detail: String {
        if tier == .emergency { return "Live location + audio shared with guardians" }
        return assessment?.detail ?? "Monitoring your route"
    }

    private var divider: some View {
        Rectangle().fill(Theme.cardStroke).frame(width: 1, height: 30)
    }

    private func metric(value: String, unit: String, system: String) -> some View {
        VStack(spacing: 3) {
            Label(value, systemImage: system)
                .labelStyle(.titleOnly)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}
