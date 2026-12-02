import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Full 7-calculator interactive Cycling Multi-Tool traced 1:1 from `src/components/tools/FreeWebToolsView.tsx`.
public struct CyclingMultiToolView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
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
    @State private var windAngleDeg: Double = 0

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
            VStack(alignment: .leading, spacing: 18) {
                if let active = selectedTab {
                    // Focused Tool View: horizontal switcher bar appears ONLY inside a focused tool
                    focusedSwitcherBar(active: active)
                    focusedQuestionHeader(active: active)
                    activeCalculatorView(active)
                } else {
                    // Hub View (/tools): NO top chip bar — exact trace of FreeWebToolsView.tsx:238-340
                    hubView
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .background(CadenceColors.canvas)
        .navigationTitle(isFr ? "Multi-Tool vélo" : "Cycling Multi-Tool")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            let activeBike = BikeSpecsCatalog.getActiveBike(appState.riderSpecs)
            tyreWidthMm = activeBike.tireWidthMm ?? 38
            isTubeless = activeBike.isTubeless
        }
    }

    // MARK: - Hub View (Exact Trace of FreeWebToolsView.tsx:238-340)

    private var hubView: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return VStack(alignment: .leading, spacing: 18) {
            // Hero Header (Left-aligned on mobile, exact copy)
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    Circle()
                        .fill(colorScheme == .dark ? CadenceColors.card : CadenceColors.pod)
                    CadenceKeylineIcon(.briefcase, size: 22)
                        .foregroundStyle(CadenceColors.ink)
                }
                .frame(width: 48, height: 48)

                Text(isFr ? "Une sortie en vue ?" : "Going somewhere?")
                    .font(CadenceFonts.font(size: 30, weight: .bold, voice: .rounded, relativeTo: .largeTitle))
                    .tracking(-0.6)
                    .foregroundStyle(CadenceColors.ink)

                Text(
                    isFr
                        ? "Essaie ce Multi-Tool pour préparer ta prochaine sortie vélo. Sans compte, 100 % privé, pensé pour toi."
                        : "Try this Multi-Tool for your next bike ride so you can be fully prepared. No accounts, 100% private, bespoke to you."
                )
                .font(CadenceFonts.font(size: 13.5, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                .foregroundStyle(CadenceColors.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.bottom, 4)

            // 6-Card 2-Column Question Grid
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                hubCard(
                    tab: .tyrePressure,
                    question: isFr ? "Quelle pression de pneus pour aujourd’hui ?" : "How tight should my tyre pressure be today?",
                    caption: isFr ? "Selon ton poids, tes bagages et le terrain." : "Based on your weight, your luggage, and terrain."
                )
                hubCard(
                    tab: .flipLoop,
                    question: isFr ? "Dans quel sens rouler avec le vent du jour ?" : "Which way should I ride with today’s weather?",
                    caption: isFr ? "Inversez une boucle GPX ou testez le vent en direct." : "Flip a loop GPX or check today’s live wind & invisible hill."
                )
                hubCard(
                    tab: .fuelPlan,
                    question: isFr ? "Que manger et boire sur cette sortie ?" : "What should I eat and drink for this ride?",
                    caption: isFr ? "Selon tes goûts, l’intensité et la météo en direct." : "Based on your preferences, effort, and live forecast."
                )
                hubCard(
                    tab: .waterBakery,
                    question: isFr ? "Où trouver la prochaine boulangerie ouverte ?" : "Where is the upcoming bakery & water stop?",
                    caption: isFr ? "Trajet A → B ou GPX pour voir ce qui sera ouvert à ton passage." : "Plan A → B or drop a GPX to check open stops at arrival."
                )
                hubCard(
                    tab: .whatToWear,
                    question: isFr ? "Quelle tenue porter aujourd’hui ?" : "What outfit should I wear today?",
                    caption: isFr ? "Météo locale en direct, ressenti à vélo et lumière." : "Live local weather, wind chill at speed, and daylight."
                )
                hubCard(
                    tab: .leaveBy,
                    question: isFr ? "À quelle heure partir pour arriver à l’heure ?" : "What time do I need to leave to be on time?",
                    caption: isFr ? "Selon le vent réel, la distance et tes marges." : "Based on live wind, distance, and your arrival buffers."
                )
            }

            // Full-Width Printable Top-Tube Stem Sticker Companion Strip (Clean Card, NO neon border box!)
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                selectedTab = .stemSticker
            } label: {
                HStack(alignment: .center, spacing: 14) {
                    CadenceIconBadge(theme: .yellowVest, icon: .scissors, size: .xl)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(isFr ? "Envie d’un pense-bête scotché sur ton cadre ?" : "Want a cheat sheet taped to your top tube?")
                                .font(CadenceFonts.font(size: 15.5, weight: .bold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(CadenceColors.ink)
                                .multilineTextAlignment(.leading)

                            Text(isFr ? "Imprimable" : "Printable")
                                .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.hex("#111111"))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(CadenceColors.volt)
                                .clipShape(Capsule())
                        }

                        Text(
                            isFr
                                ? "Créez un sticker cadre à taille réelle (cols, points d’eau, boulangeries et rappels) prêt à imprimer et découper."
                                : "Print a real-size top-tube stem sticker with your climbs, chosen bakeries, water taps, and cues."
                        )
                        .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    ZStack {
                        Circle()
                            .fill(CadenceColors.pod)
                        CadenceKeylineIcon(.arrowRight, size: 15)
                            .foregroundStyle(CadenceColors.ink)
                    }
                    .frame(width: 36, height: 36)
                }
                .padding(16)
                .background(CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }
            .buttonStyle(CadencePressScaleButtonStyle())
            .tint(yellowVest.primary)

            // Quiet Local-First Footer Note
            Text(
                isFr
                    ? "Tous les calculs tournent localement sur ton appareil · Météo et cartes en direct gratuites."
                    : "Every calculation runs locally on your iPhone · Free live weather & map engines built in."
            )
            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
            .foregroundStyle(CadenceColors.inkMuted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
        }
    }

    private func hubCard(tab: MultiToolTab, question: String, caption: String) -> some View {
        Button {
            Task { @MainActor in CadenceHaptics.selection() }
            selectedTab = tab
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                CadenceIconBadge(theme: toolTheme(tab), icon: toolIcon(tab), size: .lg)

                Text(question)
                    .font(CadenceFonts.font(size: 15.5, weight: .bold, voice: .rounded, relativeTo: .headline))
                    .tracking(-0.2)
                    .foregroundStyle(CadenceColors.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                HStack(alignment: .bottom, spacing: 8) {
                    Text(caption)
                        .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ZStack {
                        Circle()
                            .fill(colorScheme == .dark ? CadenceColors.chip : CadenceColors.pod)
                        CadenceKeylineIcon(.arrowRight, size: 14)
                            .foregroundStyle(CadenceColors.ink)
                    }
                    .frame(width: 32, height: 32)
                }
            }
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - Focused Tool Switcher & Question Header

    private func focusedSwitcherBar(active: MultiToolTab) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    selectedTab = nil
                } label: {
                    HStack(spacing: 5) {
                        CadenceKeylineIcon(.arrowLeft, size: 13)
                        Text(isFr ? "Tous les outils" : "All tools")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                    }
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 13)
                    .frame(minHeight: 38)
                    .background(CadenceColors.card)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())

                ForEach(MultiToolTab.allCases) { tab in
                    CadenceChip(
                        toolPillLabel(tab),
                        theme: toolTheme(tab),
                        icon: toolIcon(tab),
                        isSelected: active == tab
                    ) {
                        selectedTab = tab
                    }
                }
            }
        }
    }

    private func focusedQuestionHeader(active: MultiToolTab) -> some View {
        HStack(spacing: 12) {
            CadenceIconBadge(theme: toolTheme(active), icon: toolIcon(active), size: .lg)
            Text(toolQuestion(active))
                .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3))
                .tracking(-0.3)
                .foregroundStyle(CadenceColors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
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
                        icon: .droplet,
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

    private var stemStickerTool: some View {
        let activeTrip = appState.activeTrip ?? SampleTrips.gravelLoop
        let sticker = StemStickerEngine.buildStemStickerData(
            trip: activeTrip,
            riderSpecs: appState.riderSpecs,
            presetId: stemPresetId,
            lang: appState.lang
        )

        return CadenceCard(
            title: isFr ? "Sticker cadre" : "Top-tube stem sticker",
            subtitle: "\(sticker.title) · \(Int(sticker.distanceKm.rounded())) km · +\(sticker.elevationGainM) m"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    CadenceChip("Road (28 mm)", theme: .sky, isSelected: stemPresetId == "road") { stemPresetId = "road" }
                    CadenceChip("Gravel (36 mm)", theme: .amber, isSelected: stemPresetId == "gravel") { stemPresetId = "gravel" }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(sticker.title.uppercased())
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                        Spacer()
                        Text("\(sticker.startTime) → \(sticker.finishHHMM)")
                            .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(CadenceColors.ink)
                    }

                    Text("\(sticker.fuelCueLine) · \(sticker.tyrePressureLine)")
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)

                    LaneDivider()

                    ForEach(sticker.rows, id: \.id) { row in
                        HStack(spacing: 8) {
                            Text(String(format: "%4.0f km", row.km))
                                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                .foregroundStyle(CadenceColors.ink)
                                .frame(width: 48, alignment: .leading)
                            Text(row.title)
                                .font(CadenceFonts.font(size: 12, weight: row.emphasis == true ? .bold : .medium, voice: .sharp, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.ink)
                                .lineLimit(1)
                            Spacer()
                            if let eta = row.etaHHMM {
                                Text(eta)
                                    .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2, tabular: true))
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

    // MARK: - Metadata Helpers (Exact Copy from FreeWebToolsView.tsx)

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
                    .cadenceFont(.caption, voice: .sharp)
                    .foregroundStyle(CadenceColors.inkSecondary)
                Spacer()
                Text(valueText)
                    .cadenceFont(.sectionHeading)
                    .foregroundStyle(CadenceColors.ink)
            }
            PelotonSlider(value: value, in: range, step: step, label: title)
        }
    }

    private func toolPillLabel(_ tab: MultiToolTab) -> String {
        switch tab {
        case .tyrePressure: return isFr ? "Pression pneus" : "Tyre pressure"
        case .flipLoop: return isFr ? "Vent & direction" : "Wind & direction"
        case .fuelPlan: return isFr ? "Nutrition & bidons" : "Fuel & bottles"
        case .waterBakery: return isFr ? "Eau & boulangeries" : "Bakeries & water"
        case .whatToWear: return isFr ? "Tenue & feux" : "Outfit & lights"
        case .leaveBy: return isFr ? "Heure de départ" : "Leave-by clock"
        case .stemSticker: return isFr ? "Sticker cadre" : "Top-tube sticker"
        }
    }

    private func toolQuestion(_ tab: MultiToolTab) -> String {
        switch tab {
        case .tyrePressure: return isFr ? "Quelle pression de pneus pour aujourd’hui ?" : "How tight should my tyre pressure be today?"
        case .flipLoop: return isFr ? "Dans quel sens rouler avec le vent du jour ?" : "Which way should I ride with today’s weather?"
        case .fuelPlan: return isFr ? "Que manger et boire sur cette sortie ?" : "What should I eat and drink for this ride?"
        case .waterBakery: return isFr ? "Où trouver la prochaine boulangerie ouverte ?" : "Where is the upcoming bakery & water stop?"
        case .whatToWear: return isFr ? "Quelle tenue porter aujourd’hui ?" : "What outfit should I wear today?"
        case .leaveBy: return isFr ? "À quelle heure partir pour arriver à l’heure ?" : "What time do I need to leave to be on time?"
        case .stemSticker: return isFr ? "Envie d’un pense-bête scotché sur le cadre ?" : "Want a cheat sheet taped to your top tube?"
        }
    }

    private func toolIcon(_ tab: MultiToolTab) -> CadenceIconName {
        switch tab {
        case .tyrePressure: return .gauge
        case .flipLoop: return .compass
        case .fuelPlan: return .banana
        case .waterBakery: return .baguette
        case .whatToWear: return .hanger
        case .leaveBy: return .alarmClock
        case .stemSticker: return .scissors
        }
    }

    private func toolTheme(_ tab: MultiToolTab) -> LayeredTokenTheme {
        switch tab {
        case .tyrePressure: return .teal
        case .flipLoop: return .sky
        case .fuelPlan: return .amber
        case .waterBakery: return .amber
        case .whatToWear: return .purple
        case .leaveBy: return .orange
        case .stemSticker: return .yellowVest
        }
    }
}
