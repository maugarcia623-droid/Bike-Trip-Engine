import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Section 3: Fuel & Packing Rules (pre-ride style, fridge, fuel preference, planned mid-ride stop, cargo load).
public struct ConfiguratorFuelSection: View {
    @Bindable var vm: ConfiguratorViewModel

    private var isFr: Bool { vm.lang == .fr }

    public init(vm: ConfiguratorViewModel) {
        self.vm = vm
    }

    public var body: some View {
        let currentStyle = vm.draft.ruleSettings?.preRideStyle ?? "full-breakfast"
        let styleLabel: String = switch currentStyle {
        case "fasted-rollout": isFr ? "Départ à jeun" : "Fasted start"
        case "light-liquid": isFr ? "Léger / liquide" : "Light / liquid"
        default: isFr ? "Petit-déj complet" : "Full breakfast"
        }

        CadenceCard {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    withAnimation(CadenceMotion.snappySpring) {
                        vm.isFuelOpen.toggle()
                    }
                } label: {
                    HStack {
                        CadenceIconBadge(theme: .emerald, icon: .banana, size: .md, shape: .rounded)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Nutrition & sacoches" : "Fuel & packing")
                                .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(CadenceColors.ink)
                            Text(styleLabel)
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                        Spacer()
                        CadenceKeylineIcon(vm.isFuelOpen ? .chevronUp : .chevronDown, size: 16)
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }
                .buttonStyle(.plain)

                if vm.isFuelOpen {
                    VStack(alignment: .leading, spacing: 14) {
                        // Pre-ride meal style
                        Text(isFr ? "Repas avant le départ" : "Pre-ride meal style")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkSecondary)

                        HStack(spacing: 8) {
                            preRideCard(
                                id: "full-breakfast",
                                title: isFr ? "Complet" : "Full",
                                sub: isFr ? "90 min avant" : "90m prior",
                                selected: currentStyle == "full-breakfast"
                            )
                            preRideCard(
                                id: "light-liquid",
                                title: isFr ? "Léger" : "Light",
                                sub: isFr ? "30–45 min" : "30–45m",
                                selected: currentStyle == "light-liquid"
                            )
                            preRideCard(
                                id: "fasted-rollout",
                                title: isFr ? "À jeun" : "Fasted",
                                sub: isFr ? "Dès km 1" : "From km 1",
                                selected: currentStyle == "fasted-rollout"
                            )
                        }

                        // Fuel preference
                        VStack(alignment: .leading, spacing: 6) {
                            Text(isFr ? "Style de ravitaillement" : "Fuel preference")
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkSecondary)
                            HStack(spacing: 8) {
                                ForEach(
                                    [
                                        ("real-food", isFr ? "Vrai repas" : "Real food"),
                                        ("mixed", isFr ? "Mixte" : "Mixed"),
                                        ("sports-fuel", isFr ? "Sport" : "Sports fuel"),
                                    ],
                                    id: \.0
                                ) { id, label in
                                    CadenceChip(
                                        label,
                                        theme: .yellowVest,
                                        isSelected: vm.riderSpecs.nutritionPreference.rawValue == id
                                    ) {
                                        vm.updateFuelPreference(id)
                                    }
                                }
                            }
                        }

                        // Fridge at destination
                        Toggle(isOn: Binding(
                            get: { vm.draft.ruleSettings?.hasDestinationFridge ?? true },
                            set: { vm.updateRuleSetting(key: "hasDestinationFridge", value: .bool($0)) }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isFr ? "Frigo à l'arrivée" : "Fridge at destination")
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                                Text(isFr ? "Adapte la collation de récupération" : "Tailors recovery snacks (chilled vs packable)")
                                    .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                        }
                        .tint(CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)

                        Divider()

                        // Planned mid-ride stop
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(isFr ? "Pause prévue en route" : "Planned mid-ride stop")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                Text("\(Int((vm.draft.ruleSettings?.plannedLongStopMin ?? 0).rounded())) min")
                                    .cadenceFont(.sectionHeading)
                            }
                            PelotonSlider(
                                value: Binding(
                                    get: { vm.draft.ruleSettings?.plannedLongStopMin ?? 0 },
                                    set: { vm.updateRuleSetting(key: "plannedLongStopMin", value: .number($0)) }
                                ),
                                in: 0...90,
                                step: 5,
                                label: "Mid-ride stop"
                            )
                            TextField(
                                isFr ? "Nom de la pause (ex: Déjeuner, Boulangerie)" : "Stop label (e.g. Lunch, Bakery)",
                                text: Binding(
                                    get: { vm.draft.ruleSettings?.plannedLongStopLabel ?? "" },
                                    set: { vm.updateRuleSetting(key: "plannedLongStopLabel", value: .string($0)) }
                                )
                            )
                            .cadenceFont(.body, voice: .sharp, tabular: false)
                            .padding(10)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Divider()

                        // Cargo & bags load presets + fine slider
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(isFr ? "Bagages & sac" : "Cargo & bags")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                Text(String(format: "%.1f kg", vm.draft.physics.luggageWeightKg ?? vm.draft.physics.gearWeightKg))
                                    .cadenceFont(.sectionHeading)
                            }

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(
                                        [
                                            (isFr ? "Léger 1.5 kg" : "Light 1.5 kg", 1.5),
                                            (isFr ? "Sac 4 kg" : "Daypack 4 kg", 4.0),
                                            ("Bikepacking 8 kg", 8.0),
                                            (isFr ? "Voyage 14 kg" : "Heavy 14 kg", 14.0),
                                        ],
                                        id: \.0
                                    ) { label, kg in
                                        let current = vm.draft.physics.luggageWeightKg ?? vm.draft.physics.gearWeightKg
                                        CadenceChip(label, theme: .yellowVest, isSelected: abs(current - kg) < 0.3) {
                                            vm.draft.physics.gearWeightKg = kg
                                            vm.draft.physics.luggageWeightKg = kg
                                        }
                                    }
                                }
                            }

                            PelotonSlider(
                                value: Binding(
                                    get: { vm.draft.physics.luggageWeightKg ?? vm.draft.physics.gearWeightKg },
                                    set: {
                                        vm.draft.physics.gearWeightKg = $0
                                        vm.draft.physics.luggageWeightKg = $0
                                    }
                                ),
                                in: 0...22,
                                step: 0.5,
                                label: "Cargo weight"
                            )
                        }
                    }
                }
            }
        }
    }

    private func preRideCard(id: String, title: String, sub: String, selected: Bool) -> some View {
        let tokens = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return Button {
            Task { @MainActor in CadenceHaptics.selection() }
            vm.updateRuleSetting(key: "preRideStyle", value: .string(id))
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                Text(sub)
                    .font(CadenceFonts.font(size: 10.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .opacity(0.8)
            }
            .foregroundStyle(selected ? tokens.primary : CadenceColors.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(selected ? tokens.surface : CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? tokens.selectedRing : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }
}
