import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Single source of truth for partitioning trips into Upcoming/Planned vs. Past rides
/// across `HomeView` and `TripSwitcherSheet` (matching `HomeScreen.tsx` & `MobileTripsView.tsx`).
public enum TripScheduleClassifier {
    public struct PartitionedTrips: Sendable {
        public let planned: [TripProfile]
        public let past: [TripProfile]
    }

    public static func effectiveDateString(for trip: TripProfile) -> String? {
        if let dep = trip.departureDate?.trimmingCharacters(in: .whitespacesAndNewlines), !dep.isEmpty {
            return dep
        }
        if let stageDep = trip.stages?.first?.departureDate.trimmingCharacters(in: .whitespacesAndNewlines), !stageDep.isEmpty {
            return stageDep
        }
        return nil
    }

    public static func parsedDepartureDay(for trip: TripProfile, calendar: Calendar = .current) -> Date? {
        guard let raw = effectiveDateString(for: trip) else { return nil }
        let prefix = String(raw.prefix(10))
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        guard let date = fmt.date(from: prefix) else { return nil }
        return calendar.startOfDay(for: date)
    }

    /// Splits trips into:
    /// - `planned`: dated upcoming rides (`diffDays >= 0`, sorted soonest → farthest) followed by undated drafts.
    /// - `past`: dated past rides (`diffDays < 0`, sorted most recent → oldest).
    public static func partition(
        _ trips: [TripProfile],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> PartitionedTrips {
        let today = calendar.startOfDay(for: now)
        var datedUpcoming: [(trip: TripProfile, date: Date)] = []
        var undated: [TripProfile] = []
        var datedPast: [(trip: TripProfile, date: Date)] = []

        for trip in trips {
            if let day = parsedDepartureDay(for: trip, calendar: calendar) {
                let diff = calendar.dateComponents([.day], from: today, to: day).day ?? 0
                if diff < 0 {
                    datedPast.append((trip, day))
                } else {
                    datedUpcoming.append((trip, day))
                }
            } else {
                undated.append(trip)
            }
        }

        datedUpcoming.sort { $0.date < $1.date }
        datedPast.sort { $0.date > $1.date }

        return PartitionedTrips(
            planned: datedUpcoming.map(\.trip) + undated,
            past: datedPast.map(\.trip)
        )
    }

    public static func shortDateLabel(for trip: TripProfile, lang: CadenceLang, now: Date = Date()) -> String {
        let isFr = lang == .fr
        let cal = Calendar.current
        guard let day = parsedDepartureDay(for: trip, calendar: cal) else {
            return isFr ? "Planifié" : "Planned"
        }
        let today = cal.startOfDay(for: now)
        let diff = cal.dateComponents([.day], from: today, to: day).day ?? 0
        if diff == 0 { return isFr ? "Aujourd'hui" : "Today" }
        if diff == 1 { return isFr ? "Demain" : "Tomorrow" }
        if diff > 1 && diff <= 14 { return isFr ? "Dans \(diff) j" : "In \(diff)d" }

        let out = DateFormatter()
        out.locale = Locale(identifier: isFr ? "fr_FR" : "en_US")
        out.setLocalizedDateFormatFromTemplate("MMM d")
        return out.string(from: day)
    }
}

public struct TripSwitcherSheet: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var searchQuery: String = ""
    @State private var tripPendingDeletion: TripProfile?

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private var filteredTrips: [TripProfile] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return appState.trips }
        return appState.trips.filter { $0.name.lowercased().contains(q) || $0.tag.lowercased().contains(q) }
    }

    public var body: some View {
        let classified = TripScheduleClassifier.partition(filteredTrips)

        NavigationStack {
            List {
                if !classified.planned.isEmpty {
                    Section {
                        ForEach(classified.planned) { trip in
                            tripRow(trip, isPast: false)
                        }
                    } header: {
                        Text(isFr ? "Prévues & à venir" : "Upcoming & Planned")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    }
                }

                if !classified.past.isEmpty {
                    Section {
                        ForEach(classified.past) { trip in
                            tripRow(trip, isPast: true)
                        }
                    } header: {
                        Text(isFr ? "Sorties passées" : "Past rides")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    }
                }

                if classified.planned.isEmpty && classified.past.isEmpty {
                    ContentUnavailableView(
                        isFr ? "Aucune sortie trouvée" : "No rides found",
                        systemImage: "bicycle",
                        description: Text(
                            isFr
                                ? "Importe une trace ou crée une nouvelle sortie depuis l'accueil."
                                : "Drop a route or create a new ride from Home."
                        )
                    )
                }
            }
            .searchable(text: $searchQuery, prompt: isFr ? "Rechercher une sortie" : "Search rides")
            .navigationTitle(isFr ? "Vos sorties" : "Your Rides")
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
            .confirmationDialog(
                isFr ? "Supprimer cette sortie ?" : "Delete this ride?",
                isPresented: Binding(
                    get: { tripPendingDeletion != nil },
                    set: { if !$0 { tripPendingDeletion = nil } }
                ),
                titleVisibility: .visible,
                presenting: tripPendingDeletion
            ) { trip in
                Button(isFr ? "Supprimer « \(trip.name) »" : "Delete \"\(trip.name)\"", role: .destructive) {
                    Task {
                        CadenceHaptics.warning()
                        await appState.deleteTrip(trip.id)
                        tripPendingDeletion = nil
                    }
                }
                Button(isFr ? "Annuler" : "Cancel", role: .cancel) {
                    tripPendingDeletion = nil
                }
            } message: { _ in
                Text(
                    isFr
                        ? "Cette sortie sera supprimée de cet iPhone et de ton compte cloud."
                        : "This ride will be removed from this iPhone and synced to your cloud account."
                )
            }
        }
    }

    private func tripRow(_ trip: TripProfile, isPast: Bool) -> some View {
        let dateLabel = TripScheduleClassifier.shortDateLabel(for: trip, lang: appState.lang)
        return Button {
            appState.activeTripId = trip.id
            dismiss()
            appState.navigationPath = [.ridePlan(tripId: trip.id)]
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(trip.name)
                        .cadenceFont(.sectionHeading)
                        .foregroundStyle(isPast ? CadenceColors.inkSecondary : CadenceColors.ink)
                    Text("\(Int(trip.route.distanceKm.rounded())) km · \(trip.tag) · \(dateLabel)")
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
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                tripPendingDeletion = trip
            } label: {
                Label(isFr ? "Supprimer" : "Delete", systemImage: "trash")
            }

            Button {
                Task {
                    CadenceHaptics.success()
                    await appState.duplicateTrip(trip)
                }
            } label: {
                Label(isFr ? "Dupliquer" : "Duplicate", systemImage: "doc.on.doc")
            }
            .tint(.indigo)
        }
        .contextMenu {
            Button {
                appState.activeTripId = trip.id
                dismiss()
                appState.navigationPath = [.ridePlan(tripId: trip.id)]
            } label: {
                Label(isFr ? "Ouvrir le plan" : "Open ride plan", systemImage: "map")
            }

            Button {
                appState.activeTripId = trip.id
                appState.activeSheet = .tripSetup
            } label: {
                Label(isFr ? "Configurer" : "Trip setup", systemImage: "slider.horizontal.3")
            }

            Button {
                Task {
                    CadenceHaptics.success()
                    await appState.duplicateTrip(trip)
                }
            } label: {
                Label(isFr ? "Dupliquer" : "Duplicate", systemImage: "doc.on.doc")
            }

            Divider()

            Button(role: .destructive) {
                tripPendingDeletion = trip
            } label: {
                Label(isFr ? "Supprimer la sortie" : "Delete ride", systemImage: "trash")
            }
        }
    }
}
