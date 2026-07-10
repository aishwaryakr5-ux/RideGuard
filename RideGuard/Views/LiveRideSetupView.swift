import SwiftUI
import CoreLocation

/// Live ride setup: search a destination, fetch a MapKit driving route, then
/// monitor real GPS. Optional deep links open Uber or Google Maps with the
/// same dropoff — they don't feed RideGuard; RideGuard watches independently.
struct LiveRideSetupView: View {
    @EnvironmentObject var trip: TripViewModel

    @State private var query = ""
    @State private var results: [Place] = []
    @State private var selected: Place?
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Live ride")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)

            Text("Set where you're going. RideGuard builds the expected route with Apple Maps, then watches your phone GPS on its own — no scenario to pick.")
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.textSecondary)
                TextField("Search destination", text: $query)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                    .onChange(of: query) { newValue in
                        scheduleSearch(newValue)
                    }
                if isSearching {
                    ProgressView().scaleEffect(0.8)
                }
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.cardStroke, lineWidth: 1)
            )

            if let searchError {
                Text(searchError)
                    .font(.caption)
                    .foregroundStyle(RideAlertTier.emergency.tint)
            }

            if let selected {
                selectedCard(selected)
            } else if !results.isEmpty {
                resultsList
            }

            if let routeError = trip.routeError {
                Text(routeError)
                    .font(.caption)
                    .foregroundStyle(RideAlertTier.emergency.tint)
            }

            Button {
                guard let selected else { return }
                Task { await trip.startLiveTrip(to: selected) }
            } label: {
                HStack {
                    if trip.isFetchingRoute {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "location.fill.viewfinder")
                    }
                    Text(trip.isFetchingRoute ? "Building route…" : "Start live monitoring")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(.white)
                .background(
                    selected == nil || trip.isFetchingRoute
                        ? Color.gray.opacity(0.4)
                        : RideAlertTier.normal.tint,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }
            .disabled(selected == nil || trip.isFetchingRoute)

            if selected != nil {
                HStack(spacing: 10) {
                    deepLinkButton(title: "Open in Uber", system: "car.fill") {
                        if let selected { trip.openUber(to: selected) }
                    }
                    deepLinkButton(title: "Google Maps", system: "map.fill") {
                        if let selected { trip.openGoogleMaps(to: selected) }
                    }
                }
                Text("Opens Uber/Maps with this destination. RideGuard still monitors separately after you tap Start.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .onAppear {
            trip.locationService.requestAuthorization()
            // Warm a location fix so search + route origin are nearby.
            trip.locationService.startTracking()
        }
    }

    private var resultsList: some View {
        VStack(spacing: 0) {
            ForEach(Array(results.prefix(6).enumerated()), id: \.offset) { _, place in
                Button {
                    selected = place
                    results = []
                    query = place.name
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "mappin.circle.fill")
                            .foregroundStyle(RideAlertTier.alternate.tint)
                        Text(place.name)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.leading)
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 4)
                }
                .buttonStyle(.plain)
                if place.name != results.prefix(6).last?.name {
                    Divider().overlay(Theme.cardStroke)
                }
            }
        }
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func selectedCard(_ place: Place) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "flag.checkered.circle.fill")
                .font(.title2)
                .foregroundStyle(RideAlertTier.normal.tint)
            VStack(alignment: .leading, spacing: 2) {
                Text("Going to")
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
                Text(place.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            Button("Change") {
                selected = nil
            }
            .font(.caption.weight(.semibold))
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(RideAlertTier.normal.tint.opacity(0.4), lineWidth: 1)
        )
    }

    private func deepLinkButton(title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: system)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .foregroundStyle(Theme.textPrimary)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Theme.cardStroke, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func scheduleSearch(_ text: String) {
        searchTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else {
            results = []
            searchError = nil
            return
        }
        // Don't re-search if user just picked a result and query matches the name.
        if selected?.name == trimmed { return }

        searchTask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            await runSearch(trimmed)
        }
    }

    private func runSearch(_ text: String) async {
        isSearching = true
        searchError = nil
        defer { isSearching = false }
        do {
            let near = trip.lastKnownCoordinate ?? trip.locationService.lastCoordinate
            let places = try await RouteService.searchPlaces(query: text, near: near)
            results = places
            if places.isEmpty {
                searchError = "No places found. Try a more specific name."
            }
        } catch {
            searchError = error.localizedDescription
            results = []
        }
    }
}
