import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Section 4: Pacing Strategy, Total System Mass & Advanced Aero/Rolling Physics.
public struct ConfiguratorPhysicsSection: View {
    @Bindable var vm: ConfiguratorViewModel

    private var isFr: Bool { vm.lang == .fr }

    public init(vm: ConfiguratorViewModel) {
        self.vm = vm
    }

    public var body: some View {
        let isEffortMode = vm.draft.route.pacingMode == "effort"
        let systemMass = vm.draft.physics.riderWeightKg + vm.draft.physics.bikeWeightKg + vm.draft.physics.gearWeightKg
        let physics = vm.physics
        let z2Watts = max(75, (physics.ftpWatts * 0.68).rounded())
        let tempoWatts = max(95, (physics.ftpWatts * 0.82).rounded())
        let calmWatts = max(75, physics.baselineLegWatts.rounded())

        CadenceCard {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    withAnimation(CadenceMotion.snappySpring) {
                        vm.isPhysicsOpen.toggle()
                    }
                } label: {
                    HStack {
                        CadenceIconBadge(theme: .sky, icon: .gauge, size: .md, shape: .rounded)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Allure & physique vélo" : "Pacing & advanced physics")
                                .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(CadenceColors.ink)
                            Text("\(String(format: "%.1f", physics.effectiveSpeedKmH)) km/h · \(Int(physics.legWatts.rounded())) W · \(String(format: "%.1f", systemMass)) kg")
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                        Spacer()
                        CadenceKeylineIcon(vm.isPhysicsOpen ? .chevronUp : .chevronDown, size: 16)
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }
                .buttonStyle(.plain)

                if vm.isPhysicsOpen {
                    VStack(alignment: .leading, spacing: 14) {
                        // Pacing Mode Switcher
                        HStack(spacing: 8) {
                            CadenceChip(
                                isFr ? "Vitesse cible" : "Target speed",
                                theme: .yellowVest,
                                isSelected: !isEffortMode
                            ) {
                                vm.draft.route.pacingMode = "speed"
                            }
                            CadenceChip(
                                isFr ? "Effort régulier (W)" : "Steady effort (W)",
                                theme: .yellowVest,
                                isSelected: isEffortMode
                            ) {
                                vm.draft.route.pacingMode = "effort"
                                if (vm.draft.route.targetEffortWatts ?? 0) <= 0 {
                                    vm.draft.route.targetEffortWatts = calmWatts
                                }
                            }
                        }

                        if isEffortMode {
                            let currentWatts = vm.draft.route.targetEffortWatts ?? calmWatts
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(isFr ? "Puissance cible" : "Target leg power")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                    Spacer()
                                    Text("\(Int(currentWatts.rounded())) W")
                                        .cadenceFont(.sectionHeading)
                                }
                                PelotonSlider(
                                    value: Binding(
                                        get: { vm.draft.route.targetEffortWatts ?? calmWatts },
                                        set: { vm.draft.route.targetEffortWatts = $0 }
                                    ),
                                    in: 80...420,
                                    step: 5,
                                    label: "Target watts"
                                )
                                HStack(spacing: 8) {
                                    CadenceChip("Z2 \(Int(z2Watts)) W", theme: .emerald, isSelected: abs(currentWatts - z2Watts) < 5) {
                                        vm.draft.route.targetEffortWatts = z2Watts
                                    }
                                    CadenceChip("Tempo \(Int(tempoWatts)) W", theme: .amber, isSelected: abs(currentWatts - tempoWatts) < 5) {
                                        vm.draft.route.targetEffortWatts = tempoWatts
                                    }
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(isFr ? "Allure cible" : "Target speed")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                    Spacer()
                                    Text(String(format: "%.1f km/h", vm.draft.route.targetSpeedKmH))
                                        .cadenceFont(.sectionHeading)
                                }
                                PelotonSlider(
                                    value: $vm.draft.route.targetSpeedKmH,
                                    in: 14...42,
                                    step: 0.5,
                                    label: "Target speed"
                                )
                            }
                        }

                        // Total System Mass Callout + Garage Autofill
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isFr ? "Poids total en route" : "Total ride weight")
                                    .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                Text("\(Int(vm.draft.physics.riderWeightKg.rounded())) + \(String(format: "%.1f", vm.draft.physics.bikeWeightKg)) + \(String(format: "%.1f", vm.draft.physics.gearWeightKg)) kg")
                                    .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .rounded, relativeTo: .caption2))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            Spacer()
                            Text("\(String(format: "%.1f", systemMass)) kg")
                                .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .title3))
                        }
                        .padding(12)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            vm.autofillFromGarage()
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(vm.autofillFeedback ? .circleCheck : .bike, size: 14)
                                Text(
                                    vm.autofillFeedback
                                        ? (isFr ? "Vélo du garage appliqué !" : "Bike specs applied!")
                                        : (isFr ? "Remplir depuis mon garage" : "Autofill from my bike garage")
                                )
                                .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            }
                            .foregroundStyle(CadenceColors.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        // Advanced Aero & Rolling Disclosure
                        Button {
                            withAnimation(CadenceMotion.snappySpring) {
                                vm.showAdvancedPhysics.toggle()
                            }
                        } label: {
                            HStack {
                                Text(isFr ? "Aéro & roulement avancés" : "Advanced aero & rolling")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                Spacer()
                                CadenceKeylineIcon(vm.showAdvancedPhysics ? .chevronUp : .chevronDown, size: 14)
                            }
                            .foregroundStyle(CadenceColors.inkSecondary)
                        }
                        .buttonStyle(.plain)

                        if vm.showAdvancedPhysics {
                            VStack(alignment: .leading, spacing: 10) {
                                physicsSlider(
                                    title: isFr ? "Poids cycliste" : "Rider weight",
                                    valueText: "\(Int(vm.draft.physics.riderWeightKg.rounded())) kg",
                                    value: $vm.draft.physics.riderWeightKg,
                                    range: 45...125,
                                    step: 1
                                )
                                physicsSlider(
                                    title: isFr ? "Poids vélo" : "Bike weight",
                                    valueText: String(format: "%.1f kg", vm.draft.physics.bikeWeightKg),
                                    value: $vm.draft.physics.bikeWeightKg,
                                    range: 6...25,
                                    step: 0.5
                                )
                                physicsSlider(
                                    title: "CdA (aero drag)",
                                    valueText: String(format: "%.2f m²", vm.draft.physics.cda),
                                    value: $vm.draft.physics.cda,
                                    range: 0.22...0.50,
                                    step: 0.01
                                )
                                physicsSlider(
                                    title: "Crr (rolling)",
                                    valueText: String(format: "%.4f", vm.draft.physics.crr),
                                    value: $vm.draft.physics.crr,
                                    range: 0.0025...0.0120,
                                    step: 0.0005
                                )
                                physicsSlider(
                                    title: isFr ? "Délai feux urbains" : "Urban traffic delay",
                                    valueText: "\(Int(vm.draft.route.urbanTrafficDelayMinutes.rounded())) min",
                                    value: $vm.draft.route.urbanTrafficDelayMinutes,
                                    range: 0...45,
                                    step: 1
                                )
                                physicsSlider(
                                    title: isFr ? "Délai accès / portail" : "Gate security delay",
                                    valueText: "\(Int(vm.draft.route.gateSecurityDelayMinutes.rounded())) min",
                                    value: $vm.draft.route.gateSecurityDelayMinutes,
                                    range: 0...20,
                                    step: 1
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    private func physicsSlider(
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
            }
            PelotonSlider(value: value, in: range, step: step, label: title)
        }
    }
}
