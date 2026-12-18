import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct QuickRideBuilderSheet: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var selectedTag: String = "ESCAPADE"
    @State private var distanceKm: Double = 60
    @State private var targetSpeedKmH: Double = 25
    @State private var arriveAtMode: Bool = false
    @State private var departureTime: Date = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private let tags: [(id: String, labelEn: String, labelFr: String, theme: LayeredTokenTheme, icon: CadenceIconName)] = [
        ("SPORT", "Sport", "Sportive", .sky, .zap),
        ("ESCAPADE", "Escapade", "Escapade", .amber, .compass),
        ("VÉLOTAF", "Commute", "Vélotaf", .emerald, .briefcase),
        ("BIKEPACKING", "Bikepacking", "Bikepacking", .purple, .tent),
    ]

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    CadenceCard(
                        title: isFr ? "Nouvelle sortie" : "Quick ride builder",
                        subtitle: isFr ? "Crée un plan complet en quelques secondes." : "Create a complete ride plan in seconds.",
                        icon: .sparkles,
                        iconTheme: .yellowVest
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            ConcentricPod(padding: 12) {
                                TextField(
                                    isFr ? "Nom de la sortie (optionnel)" : "Ride name (optional)",
                                    text: $name
                                )
                                .cadenceFont(.body, voice: .sharp, tabular: false)
                                .foregroundStyle(CadenceColors.ink)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(tags, id: \.id) { item in
                                        CadenceChip(
                                            isFr ? item.labelFr : item.labelEn,
                                            theme: item.theme,
                                            icon: item.icon,
                                            isSelected: selectedTag == item.id
                                        ) {
                                            selectedTag = item.id
                                            arriveAtMode = (item.id == "VÉLOTAF")
                                        }
                                    }
                                }
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(isFr ? "Distance" : "Distance")
                                        .cadenceFont(.caption)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                    Spacer()
                                    Text("\(Int(distanceKm.rounded())) km")
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                }
                                PelotonSlider(value: $distanceKm, in: 10...250, step: 5, label: "Distance")
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(isFr ? "Allure cible" : "Target speed")
                                        .cadenceFont(.caption)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                    Spacer()
                                    Text(String(format: "%.1f km/h", targetSpeedKmH))
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                }
                                PelotonSlider(value: $targetSpeedKmH, in: 15...40, step: 0.5, label: "Target speed")
                            }

                            Toggle(isOn: $arriveAtMode) {
                                Text(isFr ? "Calculer à rebours depuis l'arrivée" : "Work backwards from arrival")
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            .tint(CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)

                            DatePicker(
                                arriveAtMode
                                    ? (isFr ? "Arrivée cible" : "Target arrival")
                                    : (isFr ? "Heure de départ" : "Leave at"),
                                selection: $departureTime,
                                displayedComponents: .hourAndMinute
                            )
                            .cadenceFont(.sectionHeading)

                            YellowVestButton(
                                isFr ? "Créer et ouvrir le plan" : "Create ride plan",
                                icon: .circleCheck,
                                fullWidth: true
                            ) {
                                createRide()
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(isFr ? "Nouvelle sortie" : "New Ride")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Fermer" : "Close") { dismiss() }
                }
            }
        }
    }

    private func createRide() {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let hhmm = formatter.string(from: departureTime)
        let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
        let archetype = RideArchetype.fromTag(selectedTag)
        let resolvedName = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "\(Int(distanceKm.rounded())) km \(isFr ? archetype.labelFr : archetype.labelEn)"
            : name.trimmingCharacters(in: .whitespacesAndNewlines)

        let office: OfficeConstraints = {
            if arriveAtMode {
                let isCommute = archetype == .commute
                let postGateMin = isCommute ? 30 : 0
                let shiftStr = isCommute ? TimelineEngine.addMinutesToTime(hhmm, postGateMin) : hhmm
                return OfficeConstraints(
                    shiftStartTime: shiftStr,
                    targetGateArrivalTime: hhmm
                )
            }
            return OfficeConstraints()
        }()

        let trip = TripProfile(
            departureDate: ISO8601DateFormatter.string(from: Date().addingTimeInterval(86400), timeZone: .current, formatOptions: [.withFullDate]),
            departureTime: hhmm,
            id: "trip-\(UUID().uuidString.prefix(8).lowercased())",
            name: resolvedName,
            tag: selectedTag,
            physics: PhysicsParams(
                riderWeightKg: appState.riderSpecs.riderWeightKg,
                bikeWeightKg: activeBike.weightKg,
                cda: activeBike.cda,
                crr: activeBike.crr
            ),
            route: RouteParams(
                elevationGainM: distanceKm * 8.0,
                distanceKm: distanceKm,
                targetSpeedKmH: targetSpeedKmH,
                coordinates: SampleTrips.gravelLoop.route.coordinates,
                routeMode: "corridor",
                elevationProfile: SampleTrips.gravelLoop.route.elevationProfile
            ),
            office: office,
            arriveAtMode: arriveAtMode
        )

        Task {
            await appState.saveTrip(trip)
            dismiss()
            appState.navigationPath.append(.ridePlan(tripId: trip.id))
        }
    }
}
