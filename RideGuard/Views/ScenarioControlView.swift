import SwiftUI

/// The demo control panel: pick a scenario to replay so every branch of the
/// engine can be shown live.
struct ScenarioControlView: View {
    @EnvironmentObject var trip: TripViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Demo scenarios")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)

            Text("Scripted GPS so you can show every alert branch without leaving your desk.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(RideScenario.allCases) { scenario in
                    Button {
                        trip.startTrip(scenario: scenario)
                    } label: {
                        scenarioTile(scenario)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func scenarioTile(_ scenario: RideScenario) -> some View {
        let isActive = trip.activeScenario == scenario && trip.tripActive
        return VStack(alignment: .leading, spacing: 8) {
            Image(systemName: scenario.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(isActive ? .white : Theme.textPrimary)
            Text(scenario.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isActive ? .white : Theme.textPrimary)
            Text(scenario.subtitle)
                .font(.caption)
                .foregroundStyle(isActive ? .white.opacity(0.85) : Theme.textSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .padding(14)
        .background(
            isActive ? AnyShapeStyle(Theme.tierGradient(.alternate)) : AnyShapeStyle(Theme.card),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.cardStroke, lineWidth: 1)
        )
    }
}
