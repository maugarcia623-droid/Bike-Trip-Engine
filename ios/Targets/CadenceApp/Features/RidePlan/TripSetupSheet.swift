import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Interactive Trip Setup sheet opened from Ride Plan top-right sliders & Ride Brief `Trip setup`.
public struct TripSetupSheet: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var draft: TripProfile

    public init(trip: TripProfile) {
        _draft = State(initialValue: trip)
    }

    private var isFr: Bool { appState.lang == .fr }

    private let availableChips: [(id: String, labelEn: String, labelFr: String, theme: LayeredTokenTheme)] = [
        ("gravel-trail-master", "Gravel & trails", "Gravel & chemins", .amber),
        ("coffee-stop", "Coffee stop", "Pause café", .orange),
        ("resupply-points", "Water & bakeries", "Eau & boulangeries", .teal),
        ("shower-locker", "Shower & locker", "Douche & vestiaire", .sky),
        ("night-lights", "Night lights", "Éclairage nuit", .purple),
        ("bivouac-camp", "Bivouac / overnight", "Bivouac", .emerald),
    ]

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // 1. Identity & Ride Style
                    CadenceCard(title: isFr ? "Sortie & style" : "Ride & style") {
                        VStack(alignment: .leading, spacing: 12) {
                            TextField(isFr ? "Nom de la sortie" : "Ride name", text: $draft.name)
                                .cadenceFont(.body, voice: .sharp, tabular: false)
                                .padding(12)
                                .background(CadenceColors.pod)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(
                                        [
                                            ("ESCAPADE", "Escapade"),
                                            ("SPORT", isFr ? "Sportive" : "Sport"),
                                            ("COMMUTE", isFr ? "Vélotaf" : "Commute"),
                                            ("BIKEPACKING", "Bikepacking"),
                                        ],
                                        id: \.0
                                    ) { tag, label in
                                        CadenceChip(label, theme: .yellowVest, isSelected: draft.tag.uppercased() == tag) {
                                            draft.tag = tag
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2. Schedule & Pacing
                    CadenceCard(title: isFr ? "Horaire & allure" : "Timing & pacing") {
                        VStack(alignment: .leading, spacing: 14) {
                            Toggle(isOn: Binding(
                                get: { draft.arriveAtMode ?? false },
                                set: { draft.arriveAtMode = $0 }
                            )) {
                                Text(isFr ? "Calculer à rebours depuis l'arrivée" : "Work backwards from arrival time")
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            .tint(CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)

                            HStack {
                                Text(draft.arriveAtMode == true ? (isFr ? "Arrivée cible" : "Target arrival") : (isFr ? "Départ" : "Leave at"))
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                TextField(
                                    "08:00",
                                    text: Binding(
                                        get: {
                                            draft.arriveAtMode == true
                                                ? draft.office.targetGateArrivalTime
                                                : (draft.departureTime ?? "08:00")
                                        },
                                        set: { val in
                                            if draft.arriveAtMode == true {
                                                draft.office.targetGateArrivalTime = val
                                            } else {
                                                draft.departureTime = val
                                            }
                                        }
                                    )
                                )
                                .multilineTextAlignment(.trailing)
                                .cadenceFont(.sectionHeading)
                                .frame(width: 90)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                            }

                            sliderField(
                                title: isFr ? "Allure cible" : "Target speed",
                                valueText: String(format: "%.1f km/h", draft.route.targetSpeedKmH),
                                value: $draft.route.targetSpeedKmH,
                                range: 14...42,
                                step: 0.5
                            )

                            sliderField(
                                title: isFr ? "Bagages & sac" : "Cargo & bags",
                                valueText: String(format: "%.1f kg", draft.physics.luggageWeightKg ?? draft.physics.gearWeightKg),
                                value: Binding(
                                    get: { draft.physics.luggageWeightKg ?? draft.physics.gearWeightKg },
                                    set: {
                                        draft.physics.gearWeightKg = $0
                                        draft.physics.luggageWeightKg = $0
                                    }
                                ),
                                range: 0...18,
                                step: 0.5
                            )
                        }
                    }

                    // 3. Ride Customizations (Chips)
                    CadenceCard(
                        title: isFr ? "Personnalisations" : "Ride customizations",
                        subtitle: isFr ? "Ajuste la check-list, la nutrition et le terrain." : "Shapes checklist, stops, fuel, and terrain."
                    ) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                            ForEach(availableChips, id: \.id) { chip in
                                let active = (draft.customChips ?? []).contains(chip.id)
                                CadenceChip(
                                    isFr ? chip.labelFr : chip.labelEn,
                                    theme: chip.theme,
                                    isSelected: active
                                ) {
                                    var list = draft.customChips ?? []
                                    if let idx = list.firstIndex(of: chip.id) {
                                        list.remove(at: idx)
                                    } else {
                                        list.append(chip.id)
                                    }
                                    draft.customChips = list
                                }
                            }
                        }
                    }

                    YellowVestButton(isFr ? "Enregistrer les modifications" : "Save ride setup", systemImage: "checkmark", fullWidth: true) {
                        Task {
                            await appState.saveTrip(draft)
                            dismiss()
                        }
                    }
                }
                .padding(16)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(isFr ? "Configuration sortie" : "Trip setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Text(isFr ? "Annuler" : "Cancel")
                            .foregroundStyle(CadenceColors.ink)
                    }
                }
            }
        }
    }

    private func sliderField(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkSecondary)
                Spacer()
                Text(valueText)
                    .cadenceFont(.sectionHeading)
                    .foregroundStyle(CadenceColors.ink)
            }
            PelotonSlider(value: value, in: range, step: step, label: title)
        }
    }
}
