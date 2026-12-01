import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RiderBikeSpecsSheet: View {
    private enum GarageTab: String, Identifiable, CaseIterable {
        case bikes = "Bikes"
        case rider = "Rider"
        case pantry = "Pantry"
        case apps = "Apps"
        var id: String { rawValue }
    }

    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: GarageTab = .bikes
    @State private var specs: RiderBikeSpecs = .defaultSpecs
    @State private var newBikeName: String = ""

    public init() {}

    private var isFr: Bool { appState.lang == .fr }

    private var activeBikeIndex: Int {
        specs.bikes.firstIndex(where: { $0.id == specs.activeBikeId }) ?? 0
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    CadenceSegmentedControl(
                        selection: $selectedTab,
                        options: GarageTab.allCases,
                        titleProvider: { tab in
                            switch tab {
                            case .bikes: return isFr ? "Vélos" : "Bikes"
                            case .rider: return isFr ? "Profil" : "Rider"
                            case .pantry: return isFr ? "Cuisine" : "Pantry"
                            case .apps: return isFr ? "Apps" : "Apps"
                            }
                        }
                    )

                    switch selectedTab {
                    case .bikes: bikesSection
                    case .rider: riderSection
                    case .pantry: pantrySection
                    case .apps: appsSection
                    }
                }
                .padding(16)
            }
            .background(CadenceColors.canvas)
            .navigationTitle(isFr ? "Ton vélo & profil" : "Your Bike & Specs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFr ? "Fermer" : "Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isFr ? "Enregistrer" : "Save") {
                        Task {
                            await appState.saveRiderSpecs(specs, profile: appState.userProfile)
                            dismiss()
                        }
                    }
                }
            }
            .onAppear {
                specs = appState.riderSpecs
            }
        }
    }

    private var bikesSection: some View {
        let bike = specs.bikes.indices.contains(activeBikeIndex) ? specs.bikes[activeBikeIndex] : BikeSpecsCatalog.getActiveBike(specs)
        let pressure = TyrePressureEngine.calculate(TyrePressureInput(
            systemMassKg: specs.riderWeightKg + bike.weightKg + 2.0,
            tireWidthMm: bike.tireWidthMm ?? 38,
            isTubeless: bike.isTubeless,
            pavedPct: 60,
            gravelPct: 35,
            singletrackPct: 5,
            bikeCategory: bike.bikeCategory,
            isHookless: bike.isHookless
        ))

        return VStack(spacing: 16) {
            CadenceCard(title: isFr ? "Vélos enregistrés" : "Bike garage") {
                VStack(alignment: .leading, spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(specs.bikes) { b in
                                CadenceChip(b.name, theme: .yellowVest, systemImage: "bicycle", isSelected: b.id == specs.activeBikeId) {
                                    specs.activeBikeId = b.id
                                }
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        ConcentricPod(padding: 10) {
                            TextField(isFr ? "Ajouter un vélo..." : "Add a bike...", text: $newBikeName)
                                .cadenceFont(.body, voice: .sharp, tabular: false)
                        }
                        YellowVestButton(isFr ? "Ajouter" : "Add", isDisabled: newBikeName.trimmingCharacters(in: .whitespaces).isEmpty) {
                            let b = BikeSpec(
                                id: "bike-\(UUID().uuidString.prefix(6).lowercased())",
                                name: newBikeName.trimmingCharacters(in: .whitespaces),
                                weightKg: 9.5,
                                crr: 0.005,
                                cda: 0.34,
                                isTubeless: true,
                                tireWidthMm: 38,
                                bikeCategory: .gravel
                            )
                            specs.bikes.append(b)
                            specs.activeBikeId = b.id
                            newBikeName = ""
                        }
                    }
                }
            }

            if specs.bikes.indices.contains(activeBikeIndex) {
                CadenceCard(title: bike.name) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(isFr ? "Poids du vélo" : "Bike weight")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceColors.inkMuted)
                            Spacer()
                            Text(String(format: "%.1f kg", specs.bikes[activeBikeIndex].weightKg))
                                .cadenceFont(.sectionHeading)
                        }
                        PelotonSlider(value: $specs.bikes[activeBikeIndex].weightKg, in: 6.5...20.0, step: 0.2, label: "Bike weight")

                        HStack {
                            Text(isFr ? "Largeur de pneu" : "Tire width")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceColors.inkMuted)
                            Spacer()
                            Text("\(Int((specs.bikes[activeBikeIndex].tireWidthMm ?? 38).rounded())) mm")
                                .cadenceFont(.sectionHeading)
                        }
                        PelotonSlider(
                            value: Binding(
                                get: { specs.bikes[activeBikeIndex].tireWidthMm ?? 38 },
                                set: { specs.bikes[activeBikeIndex].tireWidthMm = $0 }
                            ),
                            in: 23...60,
                            step: 1,
                            label: "Tire width"
                        )

                        HStack(spacing: 8) {
                            CadenceChip("Tubeless", theme: .emerald, isSelected: specs.bikes[activeBikeIndex].isTubeless) {
                                specs.bikes[activeBikeIndex].isTubeless = true
                            }
                            CadenceChip("Hookless", theme: .amber, isSelected: specs.bikes[activeBikeIndex].isHookless ?? false) {
                                specs.bikes[activeBikeIndex].isHookless = !(specs.bikes[activeBikeIndex].isHookless ?? false)
                            }
                        }

                        HStack(spacing: 10) {
                            MetricPillView(label: isFr ? "Avant" : "Front", value: String(format: "%.1f", pressure.frontBar), unit: "bar", subValue: "\(pressure.frontPsi) PSI", variant: .volt)
                            MetricPillView(label: isFr ? "Arrière" : "Rear", value: String(format: "%.1f", pressure.rearBar), unit: "bar", subValue: "\(pressure.rearPsi) PSI", variant: .zinc)
                        }
                    }
                }
            }
        }
    }

    private var riderSection: some View {
        CadenceCard(title: isFr ? "Physiologie & glucides" : "Rider & fueling") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(isFr ? "Poids" : "Weight")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(Int(specs.riderWeightKg.rounded())) kg")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $specs.riderWeightKg, in: 45...120, step: 1, label: "Rider weight")

                HStack {
                    Text("FTP")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(Int(specs.ftpWatts.rounded())) W")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $specs.ftpWatts, in: 100...450, step: 5, label: "FTP")

                HStack {
                    Text(isFr ? "Cible glucides" : "Carb target")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(Int(specs.carbTargetGPerHr.rounded())) g/h")
                        .cadenceFont(.sectionHeading)
                }
                PelotonSlider(value: $specs.carbTargetGPerHr, in: 30...110, step: 5, label: "Carb target")
            }
        }
    }

    private var pantrySection: some View {
        let activeIds = Set(specs.activePantryIds ?? RiderBikeSpecs.defaultActivePantryIds)
        return CadenceCard(title: isFr ? "Réserve d'aliments (24)" : "24-Item Pantry") {
            VStack(spacing: 8) {
                ForEach(PantryCatalog.defaultItems) { item in
                    let isOn = activeIds.contains(item.id)
                    Button {
                        var current = Set(specs.activePantryIds ?? RiderBikeSpecs.defaultActivePantryIds)
                        if current.contains(item.id) { current.remove(item.id) } else { current.insert(item.id) }
                        specs.activePantryIds = Array(current)
                    } label: {
                        HStack {
                            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isOn ? CadenceColors.beaconGreen : CadenceColors.inkMuted)
                            Text(isFr ? item.nameFr : item.nameEn)
                                .cadenceFont(.body, voice: .sharp, tabular: false)
                                .foregroundStyle(CadenceColors.ink)
                            Spacer()
                            Text("\(Int(item.carbsG.rounded())) g")
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                        .padding(10)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var appsSection: some View {
        CadenceCard(title: isFr ? "Applications connectées" : "Connected apps") {
            VStack(spacing: 10) {
                MetricPillView(label: "Strava", value: isFr ? "Prêt" : "Ready", subValue: "OAuth", variant: .zinc, systemImage: "figure.outdoor.cycle")
                MetricPillView(label: "Wahoo / Hammerhead / Garmin", value: ".FIT", subValue: isFr ? "Export prêt · Push API en attente" : "Export ready · Wireless API pending", variant: .amber, systemImage: "antenna.radiowaves.left.and.right")
            }
        }
    }
}
