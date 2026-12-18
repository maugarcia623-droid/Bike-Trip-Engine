import SwiftUI
import CadenceCore
import CadenceServices
import CadenceDesignSystem

public struct RiderBikeSpecsSheet: View {
    private enum GarageTab: String, Identifiable, CaseIterable, Sendable {
        case bikes = "Bikes"
        case rider = "Rider"
        case pantry = "Pantry"
        case apps = "Apps"
        var id: String { rawValue }
    }

    private enum CarbPacingOption: String, Identifiable, CaseIterable, Sendable {
        case auto
        case locked
        var id: String { rawValue }
    }

    private enum BidonSizeOption: Int, Identifiable, CaseIterable, Sendable {
        case ml500 = 500
        case ml650 = 650
        case ml750 = 750
        case ml1000 = 1000
        var id: Int { rawValue }
        var label: String { self == .ml1000 ? "1 L" : "\(rawValue) ml" }
    }

    private enum BottleSlotOption: Int, Identifiable, CaseIterable, Sendable {
        case one = 1
        case two = 2
        case three = 3
        var id: Int { rawValue }
        var label: String { "\(rawValue)" }
    }

    @Environment(CadenceAppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var selectedTab: GarageTab = .bikes
    @State private var specs: RiderBikeSpecs = .defaultSpecs
    @State private var newBikeName: String = ""
    @State private var isConnectingStrava: Bool = false
    @State private var stravaError: String?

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
            CadenceCard(
                title: isFr ? "Vélos enregistrés" : "Bike garage",
                icon: .bike,
                iconTheme: .yellowVest
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(specs.bikes) { b in
                                CadenceChip(b.name, theme: .yellowVest, icon: .bike, isSelected: b.id == specs.activeBikeId) {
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
                CadenceCard(
                    title: bike.name,
                    icon: .slidersHorizontal,
                    iconTheme: .sky
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(BikeCategory.allCases, id: \.self) { category in
                                    CadenceChip(
                                        category.rawValue.capitalized,
                                        theme: .sky,
                                        isSelected: specs.bikes[activeBikeIndex].bikeCategory == category
                                    ) {
                                        if let defaults = BikeSpecsCatalog.categoryDefaults[category] {
                                            specs.bikes[activeBikeIndex].bikeCategory = category
                                            specs.bikes[activeBikeIndex].weightKg = defaults.weightKg
                                            specs.bikes[activeBikeIndex].cda = defaults.cda
                                            specs.bikes[activeBikeIndex].crr = defaults.crr
                                            specs.bikes[activeBikeIndex].tireWidthMm = defaults.tireWidthMm
                                            specs.bikes[activeBikeIndex].casingType = defaults.casingType
                                        }
                                    }
                                }
                            }
                        }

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
                                specs.bikes[activeBikeIndex].isTubeless.toggle()
                            }
                            CadenceChip("Hookless", theme: .amber, isSelected: specs.bikes[activeBikeIndex].isHookless ?? false) {
                                specs.bikes[activeBikeIndex].isHookless = !(specs.bikes[activeBikeIndex].isHookless ?? false)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(CasingType.allCases, id: \.self) { casing in
                                    CadenceChip(
                                        casing.rawValue.capitalized,
                                        theme: .greyscale,
                                        isSelected: (specs.bikes[activeBikeIndex].casingType ?? .standard) == casing
                                    ) {
                                        specs.bikes[activeBikeIndex].casingType = casing
                                    }
                                }
                            }
                        }

                        HStack(spacing: 10) {
                            MetricPillView(label: isFr ? "Avant" : "Front", value: String(format: "%.1f", pressure.frontBar), unit: "bar", subValue: "\(pressure.frontPsi) PSI", variant: .volt)
                            MetricPillView(label: isFr ? "Arrière" : "Rear", value: String(format: "%.1f", pressure.rearBar), unit: "bar", subValue: "\(pressure.rearPsi) PSI", variant: .zinc)
                        }

                        if specs.bikes.count > 1 {
                            CadenceDestructiveButton(
                                isFr ? "Supprimer ce vélo" : "Delete bike",
                                icon: .bin,
                                compact: true
                            ) {
                                let removedId = specs.bikes[activeBikeIndex].id
                                specs.bikes.removeAll { $0.id == removedId }
                                if specs.activeBikeId == removedId {
                                    specs.activeBikeId = specs.bikes.first?.id ?? ""
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var riderSection: some View {
        CadenceCard(
            title: isFr ? "Physiologie & glucides" : "Rider & fueling",
            icon: .gauge,
            iconTheme: .amber
        ) {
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

                VStack(alignment: .leading, spacing: 8) {
                    Text(isFr ? "Niveau" : "Rider level")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    HStack(spacing: 8) {
                        ForEach(RiderLevel.allCases, id: \.self) { level in
                            CadenceChip(
                                level.rawValue.capitalized,
                                theme: .yellowVest,
                                isSelected: specs.riderLevel == level
                            ) {
                                specs.riderLevel = level
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(isFr ? "Mode de dosage glucides" : "Carb pacing mode")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.inkMuted)
                    CadenceSegmentedControl(
                        selection: Binding(
                            get: { CarbPacingOption(rawValue: specs.carbPacingMode ?? "auto") ?? .auto },
                            set: { specs.carbPacingMode = $0.rawValue }
                        ),
                        options: CarbPacingOption.allCases,
                        compact: true,
                        titleProvider: { option in
                            switch option {
                            case .auto: return isFr ? "Auto (selon intensité)" : "Auto (intensity)"
                            case .locked: return isFr ? "Verrouillé" : "Locked target"
                            }
                        }
                    )
                }
            }
        }
    }

    private var pantrySection: some View {
        let activeIds = Set(specs.activePantryIds ?? RiderBikeSpecs.defaultActivePantryIds)
        let activeFilters = Set(specs.dietaryFilters ?? [])
        return VStack(spacing: 14) {
            CadenceCard(
                title: isFr ? "Préférences alimentaires & bidons" : "Dietary guardrails & bottles",
                icon: .bottle,
                iconTheme: .emerald
            ) {
                VStack(alignment: .leading, spacing: 12) {
                    CadenceFlowLayout(spacing: 8, lineSpacing: 8) {
                        ForEach(DietaryFilter.allCases, id: \.self) { filter in
                            let isOn = activeFilters.contains(filter)
                            CadenceChip(
                                dietaryLabel(filter),
                                theme: .emerald,
                                isSelected: isOn
                            ) {
                                withAnimation(CadenceMotion.standardSpring) {
                                    var next = Set(specs.dietaryFilters ?? [])
                                    if next.contains(filter) { next.remove(filter) } else { next.insert(filter) }
                                    specs.dietaryFilters = Array(next)
                                }
                            }
                            .fixedSize(horizontal: true, vertical: false)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(isFr ? "Volume du bidon" : "Bottle size")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceColors.inkMuted)
                        CadenceSegmentedControl(
                            selection: Binding(
                                get: { BidonSizeOption(rawValue: specs.bidonSizeMl ?? 650) ?? .ml650 },
                                set: { specs.bidonSizeMl = $0.rawValue }
                            ),
                            options: BidonSizeOption.allCases,
                            compact: true,
                            titleProvider: \.label
                        )
                    }

                    HStack {
                        Text(isFr ? "Porte-bidons" : "Frame bottle slots")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceColors.inkMuted)
                        Spacer()
                        CadenceSegmentedControl(
                            selection: Binding(
                                get: { BottleSlotOption(rawValue: specs.frameBottleSlots ?? 2) ?? .two },
                                set: { specs.frameBottleSlots = $0.rawValue }
                            ),
                            options: BottleSlotOption.allCases,
                            compact: true,
                            titleProvider: \.label
                        )
                        .frame(width: 156)
                    }
                }
            }

            let filtersList = specs.dietaryFilters ?? []
            let filteredItems = PantryCatalog.defaultItems.filter {
                PantryCatalog.isItemCompliant($0, filters: filtersList)
            }
            let pantryTitle = filtersList.isEmpty
                ? (isFr ? "Réserve d'aliments (\(PantryCatalog.defaultItems.count))" : "\(PantryCatalog.defaultItems.count)-Item Pantry")
                : (isFr ? "Réserve (\(filteredItems.count) sur \(PantryCatalog.defaultItems.count))" : "Pantry (\(filteredItems.count) of \(PantryCatalog.defaultItems.count))")

            CadenceCard(
                title: pantryTitle,
                icon: .utensils,
                iconTheme: .orange
            ) {
                VStack(spacing: 8) {
                    if filteredItems.isEmpty {
                        VStack(spacing: 10) {
                            Text(isFr ? "Aucun aliment ne correspond à tous ces filtres." : "No pantry items match all selected filters.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceColors.inkSecondary)
                            CadenceChip(isFr ? "Réinitialiser les filtres" : "Clear filters", theme: .amber, isSelected: false) {
                                withAnimation(CadenceMotion.standardSpring) {
                                    specs.dietaryFilters = []
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    } else {
                        ForEach(filteredItems) { item in
                            let isOn = activeIds.contains(item.id)
                            Button {
                                var current = Set(specs.activePantryIds ?? RiderBikeSpecs.defaultActivePantryIds)
                                if current.contains(item.id) { current.remove(item.id) } else { current.insert(item.id) }
                                specs.activePantryIds = Array(current)
                            } label: {
                                ConcentricPod(padding: 10) {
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
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func dietaryLabel(_ filter: DietaryFilter) -> String {
        switch filter {
        case .vegan: return isFr ? "Vegan" : "Vegan"
        case .glutenFree: return isFr ? "Sans gluten" : "Gluten-free"
        case .dairyFree: return isFr ? "Sans produits laitiers" : "Dairy-free"
        case .nutFree: return isFr ? "Sans noix" : "Nut-free"
        case .lowFodmap: return isFr ? "Low FODMAP" : "Low-FODMAP"
        }
    }

    private var appsSection: some View {
        CadenceCard(
            title: isFr ? "Applications connectées" : "Connected apps",
            icon: .link2,
            iconTheme: .purple
        ) {
            VStack(alignment: .leading, spacing: 12) {
                MetricPillView(
                    label: "Strava",
                    value: appState.stravaStatus.connected ? (isFr ? "Connecté" : "Connected") : (isFr ? "Déconnecté" : "Not connected"),
                    subValue: appState.stravaStatus.athleteName ?? "OAuth",
                    variant: appState.stravaStatus.connected ? .lime : .zinc,
                    systemImage: "figure.outdoor.cycle"
                )

                if let stravaError {
                    Text(stravaError)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceColors.beaconRed)
                }

                if appState.stravaStatus.connected {
                    CadenceDestructiveButton(
                        isFr ? "Déconnecter Strava" : "Disconnect Strava",
                        fullWidth: true,
                        isDisabled: isConnectingStrava
                    ) {
                        Task {
                            isConnectingStrava = true
                            defer { isConnectingStrava = false }
                            _ = await appState.stravaAuthService.disconnect()
                            appState.stravaStatus = await appState.stravaAuthService.cachedStatus()
                        }
                    }
                } else {
                    YellowVestButton(
                        isConnectingStrava ? (isFr ? "Connexion..." : "Connecting...") : (isFr ? "Connecter Strava" : "Connect Strava"),
                        systemImage: "link",
                        isDisabled: isConnectingStrava,
                        fullWidth: true
                    ) {
                        Task {
                            isConnectingStrava = true
                            stravaError = nil
                            defer { isConnectingStrava = false }
                            do {
                                let url = try await appState.stravaAuthService.requestAuthorizeURL()
                                openURL(url)
                            } catch {
                                stravaError = error.localizedDescription
                            }
                        }
                    }
                }

                LaneDivider()

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CadenceColors.inkSecondary)
                        Text(isFr ? "Compteurs GPS sans fil" : "Wireless bike computers")
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                    }
                    HeadUnitConnectionsListView()
                }
            }
        }
    }
}
