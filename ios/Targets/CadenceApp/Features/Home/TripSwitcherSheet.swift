import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct TripSwitcherSheet: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery: String = ""

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private var filteredTrips: [TripProfile] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return appState.trips }
        return appState.trips.filter { $0.name.lowercased().contains(q) || $0.tag.lowercased().contains(q) }
    }

    public var body: some View {
        NavigationStack {
            List {
                ForEach(filteredTrips) { trip in
                    Button {
                        appState.activeTripId = trip.id
                        dismiss()
                        appState.navigationPath = [.ridePlan(tripId: trip.id)]
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(trip.name)
                                    .cadenceFont(.sectionHeading)
                                    .foregroundStyle(CadenceColors.ink)
                                Text("\(Int(trip.route.distanceKm.rounded())) km · \(trip.tag)")
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            Spacer()
                            if trip.id == appState.activeTripId {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(CadenceColors.beaconGreen)
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchQuery, prompt: isFr ? "Rechercher une sortie" : "Search rides")
            .navigationTitle(isFr ? "Changer de sortie" : "Switch Ride")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text(isFr ? "Fermer" : "Close")
                            .foregroundStyle(CadenceColors.ink)
                    }
                }
            }
        }
    }
}
