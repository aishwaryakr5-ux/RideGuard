import ActivityKit
import WidgetKit
import SwiftUI

/// The glanceable heart of RideGuard: the Lock Screen banner and Dynamic Island
/// presentations that let a passenger monitor their ride *without ever opening
/// an app*.
struct RideGuardLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RideActivityAttributes.self) { context in
            LockScreenView(context: context)
                .activityBackgroundTint(Color.black.opacity(0.35))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            let tier = state.tier
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(context.attributes.destinationName).font(.caption).lineLimit(1)
                    } icon: {
                        Image(systemName: tier.symbol).foregroundStyle(tier.tint)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if tier == .checkIn, let ends = state.countdownEndsAt {
                        Text(timerInterval: Date()...ends)
                            .font(.title3.bold().monospacedDigit())
                            .foregroundStyle(tier.tint)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 64)
                    } else {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("\(state.etaMinutes)").font(.title3.bold())
                            Text("min").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(state.headline)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(tier.tint)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        ProgressView(value: min(1, max(0, state.progress))).tint(tier.tint)
                        Text(state.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
            } compactLeading: {
                Image(systemName: tier.symbol).foregroundStyle(tier.tint)
            } compactTrailing: {
                if tier == .checkIn, let ends = state.countdownEndsAt {
                    Text(timerInterval: Date()...ends)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(tier.tint)
                        .frame(maxWidth: 44)
                } else {
                    Text("\(state.etaMinutes)m").font(.caption2).foregroundStyle(tier.tint)
                }
            } minimal: {
                Image(systemName: tier.symbol).foregroundStyle(tier.tint)
            }
            .keylineTint(tier.tint)
        }
    }
}

/// Lock Screen / banner presentation.
private struct LockScreenView: View {
    let context: ActivityViewContext<RideActivityAttributes>

    private var state: RideActivityAttributes.ContentState { context.state }
    private var tier: RideAlertTier { state.tier }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(tier.tint.opacity(0.22)).frame(width: 44, height: 44)
                    Image(systemName: tier.symbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(tier.tint)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.headline)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(state.detail)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(2)
                }
                Spacer(minLength: 8)
                trailingAccessory
            }

            ProgressView(value: min(1, max(0, state.progress))).tint(tier.tint)

            HStack {
                Label(context.attributes.destinationName, systemImage: "mappin.and.ellipse")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                Spacer()
                Text("\(String(format: "%.1f", state.distanceRemainingKm)) km · \(state.speedKmh) km/h")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if tier == .checkIn, let ends = state.countdownEndsAt {
            VStack(spacing: 0) {
                Text(timerInterval: Date()...ends)
                    .font(.title2.bold().monospacedDigit())
                    .foregroundStyle(tier.tint)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 74)
                Text("tap: I'm safe").font(.caption2).foregroundStyle(.white.opacity(0.6))
            }
        } else if tier == .emergency {
            Text("SOS")
                .font(.headline.bold())
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(tier.tint, in: Capsule())
                .foregroundStyle(.white)
        } else {
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(state.etaMinutes)")
                    .font(.title.bold().monospacedDigit())
                    .foregroundStyle(.white)
                Text("min ETA").font(.caption2).foregroundStyle(.white.opacity(0.6))
            }
        }
    }
}
