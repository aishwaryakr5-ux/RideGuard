import SwiftUI

@main
struct RideGuardApp: App {
    @StateObject private var trip = TripViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(trip)
                .preferredColorScheme(.dark)
        }
    }
}
