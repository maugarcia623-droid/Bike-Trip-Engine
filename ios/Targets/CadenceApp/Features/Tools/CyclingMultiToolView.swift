import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Full 7-calculator interactive Cycling Multi-Tool matching `src/components/tools/FreeWebToolsView.tsx`.
public struct CyclingMultiToolView: View {
    @Environment(CadenceAppState.self) private var appState
    @State private var selectedTab: MultiToolTab?

    // Tyre Pressure Calculator State
    @State private var tyreWidthMm: Double = 38
    @State private var isTubeless: Bool = true
    @State private var gravelSharePct: Double = 40
    @State private var cargoKg: Double = 1.5

    // Wind / Flip Loop Calculator State
    @State private var windDistanceKm: Double = 60
    @State private var windTargetSpeed: Double = 24
    @State private var windSpeedKmH: Double = 18
    @State private var windAngleDeg: Double = 0 // 0 = headwind, 90 = cross, 180 = tailwind

    // Fuel Calculator State
    @State private var fuelHours: Double = 3.0
    @State private var fuelCarbPerHr: Double = 60
    @State private var fuelTempC: Double = 18

    // Outfit Calculator State
    @State private var outfitTempC: Double = 12
    @State private var outfitWindKmH: Double = 15
    @State private var outfitRainPct: Double = 20

    // Leave-By Calculator State
    @State private var leaveDistanceKm: Double = 25
    @State private var leaveSpeedKmH: Double = 24
    @State private var leaveArrivalTime: String = "09:00"
    @State private var leaveShowerMin: Double = 15

    // Stem Sticker Preset
    @State private var stemPresetId: String = "gravel"

    public init(initialTab: MultiToolTab? = nil) {
        _selectedTab = State(initialValue: initialTab)
    }

    private var isFr: Bool { appState.lang == .fr }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Horizontal Tool Switcher Bar
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CadenceChip(isFr ? "Tous" : "All tools", theme: .greyscale, isSelected: selectedTab == nil) {
                            selectedTab = nil
                        }
                        ForEach(MultiToolTab.allCases) { tab in
                            CadenceChip(
                                toolShortLabel(tab),
                                theme: toolTheme(tab),
                                systemImage: toolIcon(tab),
                                isSelected: selectedTab == tab
                            ) {
                                selectedTab = tab
                            }
                        }
                    }
                }

                if let active = selectedTab {
                    activeCalculatorView(active)
                } else {
                    hubQuestionGrid
                }
            }
            .padding(16)
        }
        .background(CadenceColors.canvas)
        .navigationTitle(isFr ? "Boîte à outils vélo" : "Cycling Multi-Tool")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
            tyreWidthMm = activeBike.tireWidthMm ?? 38
            isTubeless = activeBike.isTubeless
        }
    }

    // MARK: - 6-Card Question Hub + Top-Tube Sticker Strip

    private var hubQuestionGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isFr ? "De quoi as-tu besoin aujourd'hui ?" : "What do you need for today's ride?")
                .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3))
                .tracking(-0.3)
                .foregroundStyle(CadenceColors.ink)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                hubCard(
                    tab: .tyrePressure,
                    question: isFr ? "Quelle pression de pneus ?" : "How tight should my tyres be?",
                    caption: isFr ? "Poids, sac et terrain." : "Weight, bags, and terrain."
                )
                hubCard(
                    tab: .flipLoop,
                    question: isFr ? "Quel sens face au vent ?" : "Which way with today's wind?",
                    caption: isFr ? "Col invisible et vent de dos." : "Invisible hill & tailwind check."
                )
                hubCard(
                    tab: .fuelPlan,
                    question: isFr ? "Que manger et boire ?" : "What should I eat & drink?",
                    caption: isFr ? "Glucides, bidons et vrais aliments." : "Carbs, bottles & real food."
                )
                hubCard(
                    tab: .waterBakery,
                    question: isFr ? "Où trouver eau & pain ?" : "Next open bakery & water?",
                    caption: isFr ? "Arrêts ouverts à ton passage." : "Open stops at your ETA."
                )
                hubCard(
                    tab: .whatToWear,
                    question: isFr ? "Quelle tenue porter ?" : "What outfit should I wear?",
                    caption: isFr ? "Ressenti vent & éclairage." : "Wind chill & lumen guide."
                )
                hubCard(
                    tab: .leaveBy,
                    question: isFr ? "À quelle heure partir ?" : "What time do I leave?",
                    caption: isFr ? "Calcul à rebours avec marges." : "Backwards clock with buffers."
                )
            }

            // 7th Tool: Printable Top-Tube Stem Sticker Card
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                selectedTab = .stemSticker
            } label: {
                let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
                HStack(spacing: 12) {
                    CadenceIconBadge(theme: .yellowVest, systemImage: "scissors", size: .md)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Sticker de potence / cadre" : "Top-tube stem sticker")
                            .font(CadenceFonts.font(size: 14.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)
                        Text(isFr ? "Ton mémo cols, eau et ravito prêt à imprimer." : "Your climbs, water, and fuel cheat-sheet ready to print.")
                            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkSecondary)
                    }
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(yellowVest.primary)
                }
                .padding(14)
                .background(yellowVest.surface)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(yellowVest.selectedRing, lineWidth: 1.5)
                )
            }
            .buttonStyle(CadencePressScaleButtonStyle())
        }
    }

    private func hubCard(tab: MultiToolTab, question: String, caption: String) -> some View {
        Button {
            Task { @MainActor in CadenceHaptics.selection() }
            selectedTab = tab
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                CadenceIconBadge(theme: toolTheme(tab), systemImage: toolIcon(tab), size: .md)
                Text(question)
                    .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(caption)
                    .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 146, alignment: .topLeading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - Live Calculators

    @ViewBuilder
    private func activeCalculatorView(_ tab: MultiToolTab) -> some View {
        switch tab {
        case .tyrePressure: tyrePressureCalculator
        case .flipLoop: windImpactCalculator
        case .fuelPlan: fuelPlanCalculator
        case .waterBakery: waterBakeryTool
        case .whatToWear: whatToWearCalculator
        case .leaveBy: leaveByCalculator
        case .stemSticker: stemStickerTool
        }
    }

    // 1. Tyre Pressure Calculator
    private var tyrePressureCalculator: some View {
        let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
        let result = TyrePressureEngine.calculate(TyrePressureInput(
            systemMassKg: appState.riderSpecs.riderWeightKg + activeBike.weightKg + cargoKg,
            tireWidthMm: tyreWidthMm,
            isTubeless: isTubeless,
            pavedPct: 100 - gravelSharePct,
            gravelPct: gravelSharePct,
            singletrackPct: 0,
            gearWeightKg: cargoKg,
            bikeCategory: activeBike.bikeCategory,
            casingType: activeBike.casingType,
            isHookless: activeBike.isHookless,
            bikeName: activeBike.name
        ))

        return CadenceCard(
            title: isFr ? "Calculateur de pression" : "Tyre pressure calculator",
            subtitle: isFr ? "Modèle 15 % d'écrasement calibré sur ton vélo." : "15%-drop model calibrated to your bike."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    MetricPillView(
                        label: isFr ? "Avant (\(result.frontLoadPct)%)" : "Front (\(result.frontLoadPct)%)",
                        value: String(format: "%.1f", result.frontBar),
                        unit: "bar",
                        subValue: "\(result.frontPsi) PSI",
                        variant: .volt
                    )
                    MetricPillView(
                        label: isFr ? "Arrière (\(result.rearLoadPct)%)" : "Rear (\(result.rearLoadPct)%)",
                        value: String(format: "%.1f", result.rearBar),
                        unit: "bar",
                        subValue: "\(result.rearPsi) PSI",
                        variant: .lime
                    )
                }

                toolSlider(title: isFr ? "Largeur pneu" : "Tyre width", valueText: "\(Int(tyreWidthMm)) mm", value: $tyreWidthMm, range: 23...58, step: 1)
                toolSlider(title: isFr ? "Part de gravel / chemins" : "Unpaved / gravel share", valueText: "\(Int(gravelSharePct))%", value: $gravelSharePct, range: 0...100, step: 5)
                toolSlider(title: isFr ? "Bagages" : "Cargo", valueText: String(format: "%.1f kg", cargoKg), value: $cargoKg, range: 0...18, step: 0.5)

                Toggle(isOn: $isTubeless) {
                    Text(isFr ? "Montage Tubeless" : "Tubeless setup")
                        .cadenceFont(.body, voice: .sharp, tabular: false)
                }
                .tint(CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)
            }
        }
    }

    // 2. Wind & Loop Direction Calculator
    private var windImpactCalculator: some View {
        let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
        let res = WindInsightsEngine.calculateHumanWindImpact(HumanWindImpactParams(
            distanceKm: windDistanceKm,
            targetSpeedKmH: windTargetSpeed,
            riderWeightKg: appState.riderSpecs.riderWeightKg,
            bikeWeightKg: activeBike.weightKg,
            cda: activeBike.cda,
            crr: activeBike.crr,
            windSpeedKmH: windSpeedKmH,
            windRelativeAngleDeg: windAngleDeg,
            temperatureC: 16,
            ftpWatts: appState.riderSpecs.ftpWatts,
            lang: appState.lang
        ))

        return CadenceCard(
            title: isFr ? "Impact du vent & sens de boucle" : "Wind impact & loop direction",
            subtitle: isFr ? "Traduit le vent en mètres de col invisible." : "Translates wind into invisible climbing metres."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    MetricPillView(
                        label: isFr ? "Col invisible" : "Invisible hill",
                        value: "\(res.ghostElevationM >= 0 ? "+" : "")\(res.ghostElevationM)",
                        unit: "m",
                        subValue: res.iconicClimbComparison,
                        variant: res.ghostElevationM >= 200 ? .amber : .volt
                    )
                    MetricPillView(
                        label: isFr ? "Même effort" : "Same effort",
                        value: String(format: "%.1f", res.sameEffortSpeedKmH),
                        unit: "km/h",
                        subValue: "\(res.timeDeltaMin >= 0 ? "+" : "")\(res.timeDeltaMin) min",
                        variant: .zinc
                    )
                }

                HStack(spacing: 8) {
                    CadenceChip(isFr ? "Vent de face" : "Headwind", theme: .rose, isSelected: windAngleDeg == 0) { windAngleDeg = 0 }
                    CadenceChip(isFr ? "Travers" : "Crosswind", theme: .amber, isSelected: windAngleDeg == 90) { windAngleDeg = 90 }
                    CadenceChip(isFr ? "Vent de dos" : "Tailwind", theme: .emerald, isSelected: windAngleDeg == 180) { windAngleDeg = 180 }
                }

                toolSlider(title: isFr ? "Vent" : "Wind speed", valueText: "\(Int(windSpeedKmH)) km/h", value: $windSpeedKmH, range: 0...45, step: 1)
                toolSlider(title: isFr ? "Distance" : "Distance", valueText: "\(Int(windDistanceKm)) km", value: $windDistanceKm, range: 10...200, step: 5)
                toolSlider(title: isFr ? "Allure calme" : "Calm pace", valueText: "\(Int(windTargetSpeed)) km/h", value: $windTargetSpeed, range: 15...38, step: 1)
            }
        }
    }

    // 3. Fuel & Bottles Calculator
    private var fuelPlanCalculator: some View {
        let hydration = NutritionEngine.calculateHydrationPlan(HydrationPlanParams(
            rideHours: fuelHours,
            tempC: fuelTempC,
            legWatts: 170,
            bidonSizeMl: Double(appState.riderSpecs.bidonSizeMl ?? 650),
            frameBottleSlots: appState.riderSpecs.frameBottleSlots ?? 2,
            isShortRide: fuelHours < 0.75,
            activeChips: []
        ))
        let totalCarbs = Int((fuelHours * fuelCarbPerHr).rounded())

        return CadenceCard(
            title: isFr ? "Nutrition & bidons" : "Fuel & bottle planner",
            subtitle: isFr ? "Glucides horaires et plan de remplissage." : "Hourly carbs and bottle refill strategy."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    MetricPillView(
                        label: isFr ? "Glucides totaux" : "Total carbs",
                        value: "\(totalCarbs)",
                        unit: "g",
                        subValue: "\(Int(fuelCarbPerHr)) g/h",
                        variant: .volt
                    )
                    MetricPillView(
                        label: isFr ? "Hydratation" : "Hydration",
                        value: "\(hydration.carriedOnFrameBidons)",
                        unit: isFr ? "bidons" : "bottles",
                        subValue: hydration.plannedRefillBidons > 0 ? "+\(hydration.plannedRefillBidons) \(isFr ? "rech." : "refills")" : "\(Int(hydration.targetFluidMlPerHr)) ml/h",
                        variant: .lime
                    )
                }

                toolSlider(title: isFr ? "Durée en selle" : "Ride duration", valueText: String(format: "%.1f h", fuelHours), value: $fuelHours, range: 0.5...10, step: 0.5)
                toolSlider(title: isFr ? "Cible glucides" : "Carb target", valueText: "\(Int(fuelCarbPerHr)) g/h", value: $fuelCarbPerHr, range: 30...90, step: 5)
                toolSlider(title: isFr ? "Température" : "Temperature", valueText: "\(Int(fuelTempC))°C", value: $fuelTempC, range: 0...38, step: 1)
            }
        }
    }

    // 4. Water & Bakeries Tool
    private var waterBakeryTool: some View {
        CadenceCard(
            title: isFr ? "Eau & boulangeries sur la trace" : "Water & bakery finder",
            subtitle: isFr ? "Vérifie les horaires d'ouverture à ton heure de passage." : "Checks live opening hours at your exact arrival ETA."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let active = appState.activeTrip {
                    CadenceInsightText(
                        headline: active.name,
                        detail: isFr
                            ? "Ouvre l'onglet Ravitaillement pour voir tous les points d'eau, boulangeries et horaires sur ta trace."
                            : "Open the Fuel & Resupply tab inside your Ride plan to inspect every water tap, bakery, and ETA status."
                    )
                    YellowVestButton(
                        isFr ? "Ouvrir le radar ravitaillement" : "Open resupply radar",
                        systemImage: "drop.fill",
                        fullWidth: true
                    ) {
                        appState.initialRidePlanTabRaw = RidePlanTab.fuel.rawValue
                        appState.navigationPath.append(.ridePlan(tripId: active.id))
                    }
                } else {
                    CadenceInsightText(
                        headline: isFr ? "Importe une trace pour scanner les arrêts" : "Drop a route to scan stops",
                        detail: isFr ? "Les fontaines et boulangeries apparaîtront automatiquement." : "Water fountains and bakeries will appear automatically."
                    )
                }
            }
        }
    }

    // 5. What to Wear & Lights Calculator
    private var whatToWearCalculator: some View {
        let condition = WeatherCondition(
            baseWindSpeedKmH: outfitWindKmH,
            temperatureC: outfitTempC,
            precipitationRiskPercent: outfitRainPct,
            estuaryGustKmH: outfitWindKmH * 1.4
        )
        let kit = KitAdvisor.getKitRecommendation(
            weather: condition,
            solarPhase: .daylight,
            lang: appState.lang,
            options: KitAdvisorOptions(ridingSpeedKmH: 24)
        )

        return CadenceCard(
            title: isFr ? "Tenue conseillée" : "What to wear today",
            subtitle: "\(isFr ? "Ressenti à vélo" : "Riding wind-chill"): \(kit.feelsLikeC)°C",
            badge: { CadenceBadge(kit.tierBadge, theme: .sky, size: .sm) }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                ConcentricPod(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(kit.upperBody)
                            .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .sharp, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)
                        Text(kit.lowerAndExtremities)
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                        if !kit.opticsAndShield.isEmpty {
                            Text(kit.opticsAndShield)
                                .cadenceFont(.caption, voice: .sharp, tabular: false)
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                toolSlider(title: isFr ? "Température" : "Temperature", valueText: "\(Int(outfitTempC))°C", value: $outfitTempC, range: -4...34, step: 1)
                toolSlider(title: isFr ? "Vent" : "Wind", valueText: "\(Int(outfitWindKmH)) km/h", value: $outfitWindKmH, range: 0...45, step: 1)
                toolSlider(title: isFr ? "Pluie" : "Rain risk", valueText: "\(Int(outfitRainPct))%", value: $outfitRainPct, range: 0...100, step: 5)
            }
        }
    }

    // 6. Leave-By Backwards Clock Calculator
    private var leaveByCalculator: some View {
        let route = RouteParams(distanceKm: leaveDistanceKm, targetSpeedKmH: leaveSpeedKmH)
        let office = OfficeConstraints(
            shiftStartTime: leaveArrivalTime,
            targetGateArrivalTime: leaveArrivalTime,
            lockerRefuelMinutes: 5,
            showerChangeMinutes: leaveShowerMin
        )
        let tl = TimelineEngine.calculateReverseTimeline(
            route: route,
            office: office,
            weather: WeatherCondition(),
            tripTag: "COMMUTE",
            destinationName: isFr ? "Arrivée" : "Destination",
            lang: appState.lang,
            riderSpecs: appState.riderSpecs
        )

        return CadenceCard(
            title: isFr ? "Horloge de départ" : "Leave-by backwards clock",
            subtitle: isFr ? "Calcule ton départ exact pour arriver à l'heure." : "Computes exact rollout time to arrive on time."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    MetricPillView(
                        label: isFr ? "Départ porte" : "Leave by",
                        value: tl.hardDepartureTime,
                        subValue: "\(isFr ? "Arrivée" : "Arrive") \(tl.gateArrivalTime)",
                        variant: .volt
                    )
                    MetricPillView(
                        label: isFr ? "Temps trajet" : "Ride time",
                        value: "\(Int((leaveDistanceKm / max(10, leaveSpeedKmH) * 60).rounded()))",
                        unit: "min",
                        subValue: "+\(Int(leaveShowerMin)) min \(isFr ? "marge" : "buffer")",
                        variant: .zinc
                    )
                }

                toolSlider(title: isFr ? "Distance" : "Distance", valueText: "\(Int(leaveDistanceKm)) km", value: $leaveDistanceKm, range: 5...120, step: 1)
                toolSlider(title: isFr ? "Allure" : "Speed", valueText: "\(Int(leaveSpeedKmH)) km/h", value: $leaveSpeedKmH, range: 14...36, step: 1)
                toolSlider(title: isFr ? "Douche & vestiaire" : "Shower & change", valueText: "\(Int(leaveShowerMin)) min", value: $leaveShowerMin, range: 0...30, step: 5)
            }
        }
    }

    // 7. Top-Tube Stem Sticker Preview Tool
    private var stemStickerTool: some View {
        let activeTrip = appState.activeTrip ?? SampleTrips.gravelLoop
        let sticker = StemStickerEngine.buildStemStickerData(
            trip: activeTrip,
            riderSpecs: appState.riderSpecs,
            presetId: stemPresetId,
            lang: appState.lang
        )

        return CadenceCard(
            title: isFr ? "Sticker de potence" : "Top-tube stem sticker",
            subtitle: "\(sticker.title) · \(Int(sticker.distanceKm.rounded())) km · +\(sticker.elevationGainM) m"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    CadenceChip("Road (28 mm)", theme: .sky, isSelected: stemPresetId == "road") { stemPresetId = "road" }
                    CadenceChip("Gravel (36 mm)", theme: .amber, isSelected: stemPresetId == "gravel") { stemPresetId = "gravel" }
                }

                // Authentic High-Contrast Taped Top-Tube Card Preview
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(sticker.title.uppercased())
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                        Spacer()
                        Text("\(sticker.startTime) → \(sticker.finishHHMM)")
                            .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.ink)
                    }

                    Text("\(sticker.fuelCueLine) · \(sticker.tyrePressureLine)")
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)

                    LaneDivider()

                    ForEach(sticker.rows, id: \.id) { row in
                        HStack(spacing: 8) {
                            Text(String(format: "%4.0f km", row.km))
                                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.ink)
                                .frame(width: 48, alignment: .leading)
                            Text(row.title)
                                .font(CadenceFonts.font(size: 12, weight: row.emphasis == true ? .bold : .medium, voice: .sharp, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.ink)
                                .lineLimit(1)
                            Spacer()
                            if let eta = row.etaHHMM {
                                Text(eta)
                                    .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                    .monospacedDigit()
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                        }
                    }
                }
                .padding(14)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(CadenceColors.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1.2, dash: [5, 3]))
                )
            }
        }
    }

    // MARK: - Helpers

    private func toolSlider(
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

    private func toolShortLabel(_ tab: MultiToolTab) -> String {
        switch tab {
        case .tyrePressure: return isFr ? "Pression" : "Tyres"
        case .flipLoop: return isFr ? "Vent" : "Flip loop"
        case .fuelPlan: return isFr ? "Nutrition" : "Fuel"
        case .waterBakery: return isFr ? "Eau & pain" : "Water"
        case .whatToWear: return isFr ? "Tenue" : "Outfit"
        case .leaveBy: return isFr ? "Départ" : "Leave-by"
        case .stemSticker: return isFr ? "Sticker" : "Stem"
        }
    }

    private func toolIcon(_ tab: MultiToolTab) -> String {
        switch tab {
        case .tyrePressure: return "gauge.with.dots.needle.33percent"
        case .flipLoop: return "wind"
        case .fuelPlan: return "fork.knife"
        case .waterBakery: return "drop.fill"
        case .whatToWear: return "tshirt.fill"
        case .leaveBy: return "alarm.fill"
        case .stemSticker: return "scissors"
        }
    }

    private func toolTheme(_ tab: MultiToolTab) -> LayeredTokenTheme {
        switch tab {
        case .tyrePressure: return .teal
        case .flipLoop: return .sky
        case .fuelPlan: return .emerald
        case .waterBakery: return .amber
        case .whatToWear: return .purple
        case .leaveBy: return .orange
        case .stemSticker: return .yellowVest
        }
    }
}
