import SwiftUI

struct ContentView: View {
    @EnvironmentObject var trip: TripViewModel
    @State private var showSettings = false
    @State private var mode: RideMode = .live

    private enum RideMode: String, CaseIterable {
        case live = "Live ride"
        case demo = "Demo"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                dashboard

                if trip.countdownRemaining != nil && !trip.emergencyActive {
                    CheckInView()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .zIndex(1)
                }
                if trip.emergencyActive {
                    EmergencyView()
                        .transition(.opacity)
                        .zIndex(2)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.85), value: trip.countdownRemaining)
            .animation(.easeInOut, value: trip.emergencyActive)
            .navigationTitle("RideGuard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "person.2.fill")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView().environmentObject(trip)
            }
        }
        .tint(trip.effectiveTier.tint)
    }

    private var dashboard: some View {
        ScrollView {
            VStack(spacing: 16) {
                driverCard
                mapCard
                StatusCardView(tier: trip.effectiveTier, assessment: trip.assessment)

                if trip.tripActive {
                    activeControls
                    if trip.isLiveTrip {
                        liveExternalLinks
                    }
                } else {
                    modePicker
                    if mode == .live {
                        LiveRideSetupView()
                    } else {
                        ScenarioControlView()
                    }
                }

                if !trip.liveActivitiesAvailable {
                    liveActivityHint
                }
            }
            .padding(16)
        }
        .onChange(of: mode) { newMode in
            if newMode == .demo && !trip.tripActive {
                trip.locationService.stopTracking()
            }
        }
    }

    private var modePicker: some View {
        Picker("Mode", selection: $mode) {
            ForEach(RideMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
    }

    private var driverCard: some View {
        GlassCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Theme.backgroundElevated).frame(width: 48, height: 48)
                    Image(systemName: trip.isLiveTrip ? "location.fill" : "car.fill")
                        .foregroundStyle(Theme.textPrimary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    if trip.isLiveTrip {
                        Text("Live GPS monitoring")
                            .font(.headline).foregroundStyle(Theme.textPrimary)
                        Text("Watching your phone location vs the planned route")
                            .font(.caption).foregroundStyle(Theme.textSecondary)
                    } else {
                        Text(SampleData.driver.name).font(.headline).foregroundStyle(Theme.textPrimary)
                        Text("\(SampleData.driver.vehicle) · \(SampleData.driver.plate)")
                            .font(.caption).foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("TO").font(.caption2).foregroundStyle(Theme.textSecondary)
                    Text(trip.plannedRoute.destination.name)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                }
            }
        }
    }

    private var mapCard: some View {
        RideMapView(
            planned: trip.plannedRoute.polyline,
            breadcrumb: trip.breadcrumb,
            current: trip.currentCoordinate,
            destination: trip.plannedRoute.destination,
            tier: trip.effectiveTier
        )
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.cardStroke, lineWidth: 1)
        )
    }

    private var activeControls: some View {
        HStack(spacing: 12) {
            Button(role: .destructive) {
                trip.stopTrip()
            } label: {
                Label("End trip", systemImage: "stop.fill")
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16))

            Button {
                trip.triggerSOS()
            } label: {
                Label("SOS", systemImage: "sos")
                    .font(.headline)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .foregroundStyle(.white)
            }
            .background(RideAlertTier.emergency.tint, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private var liveExternalLinks: some View {
        HStack(spacing: 10) {
            Button { trip.openUber() } label: {
                Label("Uber", systemImage: "car.fill")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))

            Button { trip.openGoogleMaps() } label: {
                Label("Google Maps", systemImage: "map.fill")
                    .font(.caption.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
        }
        .foregroundStyle(Theme.textPrimary)
    }

    private var liveActivityHint: some View {
        GlassCard {
            HStack(spacing: 10) {
                Image(systemName: "lock.iphone").foregroundStyle(Theme.textSecondary)
                Text("Enable Live Activities in Settings to see updates on your Lock Screen.")
                    .font(.caption).foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView().environmentObject(TripViewModel())
    }
}
