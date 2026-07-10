import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var trip: TripViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""
    @State private var newPhone = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(trip.guardians) { g in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g.name).font(.body.weight(.medium))
                                Text("\(g.relationship) · \(g.phone)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "person.crop.circle.badge.checkmark")
                                .foregroundStyle(RideAlertTier.normal.tint)
                        }
                    }
                    .onDelete { trip.guardians.remove(atOffsets: $0) }

                    HStack {
                        TextField("Name", text: $newName)
                        TextField("Phone", text: $newPhone)
                            .keyboardType(.phonePad)
                        Button {
                            guard !newName.isEmpty else { return }
                            trip.guardians.append(
                                Guardian(name: newName, phone: newPhone.isEmpty ? "—" : newPhone,
                                         relationship: "Contact")
                            )
                            newName = ""; newPhone = ""
                        } label: { Image(systemName: "plus.circle.fill") }
                    }
                } header: {
                    Text("Trusted guardians")
                } footer: {
                    Text("These contacts receive your live location and audio if a ride escalates to an emergency.")
                }

                Section("Emergency options") {
                    Toggle("Show Call Police button", isOn: $trip.dialPoliceEnabled)
                    if trip.dialPoliceEnabled {
                        HStack {
                            Text("Emergency number")
                            Spacer()
                            TextField("112", text: $trip.policeNumber)
                                .multilineTextAlignment(.trailing)
                                .keyboardType(.phonePad)
                                .frame(width: 80)
                        }
                    }
                }

                Section {
                    Stepper(value: $trip.checkInSeconds, in: 5...60, step: 5) {
                        HStack {
                            Text("Check-in countdown")
                            Spacer()
                            Text("\(trip.checkInSeconds)s").foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text("Timing")
                } footer: {
                    Text("How long you have to tap \"I'm safe\" before guardians are alerted automatically.")
                }
            }
            .navigationTitle("Safety settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
