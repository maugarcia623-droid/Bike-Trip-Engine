import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Section 2: Archetype Baseline + All 37 Ride-Style Chips + Active Preset Rule Cards.
public struct ConfiguratorStopsRulesSection: View {
    @Bindable var vm: ConfiguratorViewModel

    private var isFr: Bool { vm.lang == .fr }

    public init(vm: ConfiguratorViewModel) {
        self.vm = vm
    }

    public var body: some View {
        let activeCount = vm.activeChipDefs.count
        let primaryChips = ArchetypeChipsEngine.chips(for: vm.archetype)
        let otherModes = RideArchetype.allCases.filter { $0 != vm.archetype }

        CadenceCard {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    withAnimation(CadenceMotion.snappySpring) {
                        vm.isStopsRulesOpen.toggle()
                    }
                } label: {
                    HStack {
                        CadenceIconBadge(theme: .amber, icon: .slidersHorizontal, size: .md, shape: .rounded)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Arrêts, nuit & styles" : "Stops, overnight & rules")
                                .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(CadenceColors.ink)
                            Text(
                                activeCount > 0
                                    ? (isFr ? "\(activeCount) règle(s) active(s)" : "\(activeCount) active rule(s)")
                                    : (isFr ? "Protocole standard" : "Standard protocol")
                            )
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkMuted)
                        }
                        Spacer()
                        CadenceKeylineIcon(vm.isStopsRulesOpen ? .chevronUp : .chevronDown, size: 16)
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }
                .buttonStyle(.plain)

                if vm.isStopsRulesOpen {
                    VStack(alignment: .leading, spacing: 14) {
                        // Archetype Baseline Controls
                        archetypeBaselineView

                        Divider()

                        // Primary Archetype Chips (9-10)
                        Text(isFr ? "Styles & options (\(vm.archetype.labelFr))" : "Ride styles (\(vm.archetype.labelEn))")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkSecondary)

                        chipGrid(chips: primaryChips)

                        // Other 3 Archetypes Drawer (ensuring all 37 chips are reachable)
                        Button {
                            withAnimation(CadenceMotion.snappySpring) {
                                vm.showMoreArchetypeChips.toggle()
                            }
                        } label: {
                            HStack {
                                Text(isFr ? "Autres styles de sortie (27+)" : "More ride styles (all 37)")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                Spacer()
                                CadenceKeylineIcon(vm.showMoreArchetypeChips ? .chevronUp : .chevronDown, size: 14)
                            }
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)

                        if vm.showMoreArchetypeChips {
                            ForEach(otherModes, id: \.rawValue) { mode in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(isFr ? mode.labelFr : mode.labelEn)
                                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                    chipGrid(chips: ArchetypeChipsEngine.chips(for: mode))
                                }
                            }
                        }

                        // Active Preset Rule Cards
                        if !vm.activeChipDefs.isEmpty {
                            Divider()
                            VStack(alignment: .leading, spacing: 10) {
                                Text(isFr ? "Règles actives" : "Active rule cards")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)

                                ForEach(vm.activeChipDefs) { def in
                                    PresetRuleCardView(def: def, vm: vm)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var archetypeBaselineView: some View {
        VStack(alignment: .leading, spacing: 10) {
            if vm.archetype == .commute {
                Toggle(isOn: $vm.draft.office.strictNoFoodInOpenSpace) {
                    Text(isFr ? "Pas de collation en open space" : "No food in open space")
                        .cadenceFont(.body, voice: .sharp, tabular: false)
                }
                .tint(CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(isFr ? "Lieu d'arrivée / bivouac" : "Checkpoint / camp / finish")
                    .cadenceFont(.caption, voice: .rounded)
                    .foregroundStyle(CadenceColors.inkMuted)
                TextField(
                    isFr ? "Nom du point d'arrivée" : "Finish / camp name",
                    text: $vm.draft.office.gateName
                )
                .cadenceFont(.body, voice: .sharp, tabular: false)
                .padding(10)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack {
                Text(
                    vm.archetype == .commute
                        ? (isFr ? "Transition casier (min)" : "Locker transition (min)")
                        : (isFr ? "Marge installation / check-in (min)" : "Setup / check-in buffer (min)")
                )
                .cadenceFont(.caption, voice: .rounded)
                .foregroundStyle(CadenceColors.inkSecondary)
                Spacer()
                Stepper(
                    "\(Int(vm.draft.office.lockerRefuelMinutes.rounded())) min",
                    value: Binding(
                        get: { vm.draft.office.lockerRefuelMinutes },
                        set: { newVal in
                            vm.draft.office.lockerRefuelMinutes = newVal
                            vm.syncCommuteGateFromShiftIfNeeded()
                        }
                    ),
                    in: 0...60,
                    step: 5
                )
                .labelsHidden()
                Text("\(Int(vm.draft.office.lockerRefuelMinutes.rounded())) min")
                    .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
            }
        }
    }

    private func chipGrid(chips: [ArchetypeChipDef]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 8)], spacing: 8) {
            ForEach(chips) { chip in
                let isSelected = (vm.draft.customChips ?? []).contains(chip.id)
                let (keyline, sfSymbol) = chipIconSpec(chip.iconName)
                CadenceChip(
                    isFr ? chip.labelFr : chip.labelEn,
                    chipTheme: chip.colorTheme,
                    icon: keyline,
                    systemImage: sfSymbol,
                    isSelected: isSelected
                ) {
                    vm.toggleChip(chip.id)
                }
            }
        }
    }

    private func chipIconSpec(_ iconName: String) -> (CadenceIconName?, String?) {
        switch iconName {
        case "Coffee": return (.coffee, nil)
        case "Moon": return (.moon, nil)
        case "Zap": return (.zap, nil)
        case "Mountain": return (.mountain, nil)
        case "Droplets": return (.droplets, nil)
        case "CloudRain": return (.cloudRain, nil)
        case "Clock": return (.clock, nil)
        case "Briefcase": return (.briefcase, nil)
        case "Flashlight": return (.flashlight, nil)
        case "Sun": return (.sun, nil)
        case "Timer": return (.timer, nil)
        case "Compass": return (.compass, nil)
        case "Tent": return (.tent, nil)
        case "UtensilsCrossed", "Utensils": return (.utensils, nil)
        case "Gauge": return (.gauge, nil)
        case "Sparkles": return (.sparkles, nil)
        case "Flame2": return (.flame, nil)
        case "BikeFast": return (.bikeFast, nil)
        case "Shield": return (nil, "shield.checkmark.fill")
        case "Navigation": return (nil, "location.north.fill")
        case "BatteryCharging": return (nil, "battery.100.bolt")
        case "HeartPulse": return (nil, "heart.text.square.fill")
        case "Smile": return (nil, "face.smiling.fill")
        case "Leaf": return (nil, "leaf.fill")
        case "Building2": return (nil, "building.2.fill")
        case "Users": return (nil, "person.2.fill")
        case "Trophy": return (nil, "trophy.fill")
        case "Landmark": return (nil, "building.columns.fill")
        case "Camera": return (nil, "camera.fill")
        case "Wine": return (nil, "wineglass.fill")
        case "Waves": return (nil, "water.waves")
        case "Bed": return (nil, "bed.double.fill")
        case "Headphones": return (nil, "headphones")
        default: return (.sparkles, nil)
        }
    }
}
