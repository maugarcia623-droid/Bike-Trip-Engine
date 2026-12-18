import SwiftUI
import UniformTypeIdentifiers
import CadenceCore
import CadenceServices
import CadenceDesignSystem

private enum WaterSourceMode: String, CaseIterable, Identifiable {
    case active
    case gpx
    case originDest
    var id: String { rawValue }
}

/// Full 7-calculator interactive Cycling Multi-Tool traced 1:1 from `src/components/tools/FreeWebToolsView.tsx`.
public struct CyclingMultiToolView: View {
    @Environment(CadenceAppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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

    // Stem Sticker Preset & Print Sheet
    @State private var stemPresetId: String = "gravel"
    @State private var showStemPrintSheet: Bool = false

    // Shared GPX / TCX / FIT Import State
    @State private var showFileImporter: Bool = false
    @State private var importedMultiToolTrip: TripProfile?
    @State private var importError: String?

    // Flip My Loop State
    @State private var loopAnalysis: RouteWeatherAnalysis?
    @State private var isAnalyzingLoop: Bool = false
    @State private var loopSavedNotice: String?

    // Standalone Water & Bakery Finder State
    @State private var waterSourceMode: WaterSourceMode = .active
    @State private var originQuery: String = ""
    @State private var destQuery: String = ""
    @State private var originResults: [LocationSuggestion] = []
    @State private var destResults: [LocationSuggestion] = []
    @State private var selectedOrigin: LocationSuggestion?
    @State private var selectedDest: LocationSuggestion?
    @State private var scannedAmenities: [StageAmenity] = []
    @State private var selectedAmenityCategory: AmenityCategory?
    @State private var isScanningAmenities: Bool = false
    @State private var waterScanError: String?
    @State private var waterScanTrip: TripProfile?

    public init(initialTab: MultiToolTab? = nil) {
        _selectedTab = State(initialValue: initialTab)
    }

    private var isFr: Bool { appState.lang == .fr }

    private func selectTab(_ tab: MultiToolTab?) {
        guard selectedTab != tab else { return }
        let isHubTransition = (selectedTab == nil) != (tab == nil)
        if reduceMotion || !isHubTransition {
            selectedTab = tab
        } else {
            withAnimation(CadenceMotion.snappySpring) {
                selectedTab = tab
            }
        }
    }

    public var body: some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                if let active = selectedTab {
                    VStack(alignment: .leading, spacing: 18) {
                        // Stable full-bleed switcher bar — never destroyed on tab switch
                        focusedSwitcherBar(active: active)

                        // Focused tool header + active calculator
                        VStack(alignment: .leading, spacing: 18) {
                            focusedQuestionHeader(active: active)
                            activeCalculatorView(active)
                        }
                        .padding(.horizontal, 16)
                    }
                    .transition(.opacity)
                } else {
                    // Hub View (/tools): NO top chip bar — exact trace of FreeWebToolsView.tsx:238-340
                    hubView
                        .padding(.horizontal, 16)
                        .transition(.opacity)
                }
            }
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
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.xml, .data, .item]
        ) { result in
            if case .success(let url) = result {
                Task { await handleImportedRouteFile(url) }
            }
        }
        .sheet(isPresented: $showStemPrintSheet) {
            let trip = importedMultiToolTrip ?? appState.activeTrip ?? SampleTrips.gravelLoop
            PrintPreviewSheet(
                trip: trip,
                riderSpecs: appState.riderSpecs,
                amenities: scannedAmenities.isEmpty ? appState.activeTripAmenities : scannedAmenities,
                lang: appState.lang,
                initialMode: .stemSticker
            )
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
                selectTab(.stemSticker)
            } label: {
                HStack(alignment: .center, spacing: 14) {
                    CadenceIconBadge(theme: .yellowVest, icon: .scissors, size: .xl)

                    VStack(alignment: .leading, spacing: 5) {
                        Text(isFr ? "Imprimable" : "Printable")
                            .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.hex("#111111"))
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(CadenceColors.volt)
                            .clipShape(Capsule())

                        Text(isFr ? "Envie d’un pense-bête scotché sur ton cadre ?" : "Want a cheat sheet taped to your top tube?")
                            .font(CadenceFonts.font(size: 15.5, weight: .bold, voice: .rounded, relativeTo: .headline))
                            .foregroundStyle(CadenceColors.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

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
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                )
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
            selectTab(tab)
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
            .frame(maxWidth: .infinity, minHeight: 216, maxHeight: .infinity, alignment: .topLeading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(CadenceColors.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    // MARK: - Focused Tool Switcher & Question Header

    private func focusedSwitcherBar(active: MultiToolTab) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        selectTab(nil)
                    } label: {
                        HStack(spacing: 5) {
                            CadenceKeylineIcon(.arrowLeft, size: 13)
                            Text(isFr ? "Tous les outils" : "All tools")
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .lineLimit(1)
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 36)
                        .background(CadenceColors.card)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .fixedSize(horizontal: true, vertical: false)
                    .id("all-tools")

                    ForEach(MultiToolTab.allCases) { tab in
                        CadenceChip(
                            toolPillLabel(tab),
                            theme: toolTheme(tab),
                            icon: toolIcon(tab),
                            isSelected: active == tab
                        ) {
                            selectTab(tab)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .id(tab)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 2)
            }
            .onAppear {
                proxy.scrollTo(active, anchor: .center)
            }
            .onChange(of: active) { _, newTab in
                if reduceMotion {
                    proxy.scrollTo(newTab, anchor: .center)
                } else {
                    withAnimation(CadenceMotion.snappySpring) {
                        proxy.scrollTo(newTab, anchor: .center)
                    }
                }
            }
        }
    }

    private func focusedQuestionHeader(active: MultiToolTab) -> some View {
        HStack(alignment: .center, spacing: 12) {
            CadenceIconBadge(theme: toolTheme(active), icon: toolIcon(active), size: .lg)
            Text(toolQuestion(active))
                .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3))
                .tracking(-0.3)
                .foregroundStyle(CadenceColors.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.88)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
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
                        subValue: res.iconicClimbComparison ?? (res.ghostElevationM < 0 ? (isFr ? "Aide du vent" : "Tailwind assist") : (isFr ? "Effet négligeable" : "Minimal wind drag")),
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

                CadenceFlowLayout(spacing: 8, lineSpacing: 8) {
                    CadenceChip(isFr ? "Vent de face" : "Headwind", theme: .rose, isSelected: windAngleDeg == 0) { windAngleDeg = 0 }
                        .fixedSize(horizontal: true, vertical: false)
                    CadenceChip(isFr ? "Travers" : "Crosswind", theme: .amber, isSelected: windAngleDeg == 90) { windAngleDeg = 90 }
                        .fixedSize(horizontal: true, vertical: false)
                    CadenceChip(isFr ? "Vent de dos" : "Tailwind", theme: .emerald, isSelected: windAngleDeg == 180) { windAngleDeg = 180 }
                        .fixedSize(horizontal: true, vertical: false)
                }

                toolSlider(title: isFr ? "Vent" : "Wind speed", valueText: "\(Int(windSpeedKmH)) km/h", value: $windSpeedKmH, range: 0...45, step: 1)
                toolSlider(title: isFr ? "Distance" : "Distance", valueText: "\(Int(windDistanceKm)) km", value: $windDistanceKm, range: 10...200, step: 5)
                toolSlider(title: isFr ? "Allure calme" : "Calm pace", valueText: "\(Int(windTargetSpeed)) km/h", value: $windTargetSpeed, range: 15...38, step: 1)

                LaneDivider()

                VStack(alignment: .leading, spacing: 10) {
                    Text(isFr ? "Comparer sens horaire vs anti-horaire (GPX / sortie active)" : "Flip My Loop (CW vs CCW on GPX or active ride)")
                        .cadenceFont(.sectionHeading)
                        .foregroundStyle(CadenceColors.ink)

                    let targetTrip = importedMultiToolTrip ?? appState.activeTrip
                    if let targetTrip {
                        Text("\(targetTrip.name) · \(String(format: "%.1f km", targetTrip.route.distanceKm))")
                            .cadenceFont(.caption, voice: .sharp)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 8) {
                        CadenceSecondaryButton(
                            isFr ? "Importer GPX" : "Import GPX",
                            systemImage: "doc.badge.plus",
                            compact: true
                        ) {
                            showFileImporter = true
                        }
                        .fixedSize(horizontal: true, vertical: false)

                        Button {
                            Task { await analyzeFlipMyLoop() }
                        } label: {
                            HStack(spacing: 6) {
                                if isAnalyzingLoop {
                                    ProgressView()
                                        .controlSize(.small)
                                        .tint(CadenceColors.hex("#111111"))
                                }
                                Text(isFr ? "Comparer CW vs CCW" : "Compare CW vs CCW")
                                    .cadenceFont(.chip)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                                    .foregroundStyle(CadenceColors.hex("#111111"))
                            }
                            .padding(.horizontal, 14)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(CadenceColors.volt)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                        .disabled(isAnalyzingLoop || (importedMultiToolTrip ?? appState.activeTrip) == nil)
                    }

                    if let cmp = loopAnalysis?.loopComparison {
                        ConcentricPod(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack(spacing: 10) {
                                    MetricPillView(
                                        label: cmp.forwardOrientation == .clockwise ? "CW" : "CCW",
                                        value: "\(cmp.forwardTotalMin)",
                                        unit: "min",
                                        subValue: "\(cmp.forwardAvgWatts) W",
                                        variant: cmp.recommendedDirection == .forward ? .volt : .zinc
                                    )
                                    MetricPillView(
                                        label: cmp.forwardOrientation == .clockwise ? "CCW" : "CW",
                                        value: "\(cmp.reverseTotalMin)",
                                        unit: "min",
                                        subValue: "\(cmp.reverseAvgWatts) W",
                                        variant: cmp.recommendedDirection == .reverse ? .volt : .zinc
                                    )
                                }

                                let verdictText: String = {
                                    switch cmp.recommendedDirection {
                                    case .forward:
                                        return isFr
                                            ? "Sens actuel conseillé : économise \(cmp.minutesSaved) min (\(cmp.wattsSaved) W)."
                                            : "Keep current direction: saves \(cmp.minutesSaved) min (\(cmp.wattsSaved) W)."
                                    case .reverse:
                                        return isFr
                                            ? "Inverser la boucle conseillé : économise \(cmp.minutesSaved) min (\(cmp.wattsSaved) W)."
                                            : "Flip your loop: saves \(cmp.minutesSaved) min (\(cmp.wattsSaved) W)."
                                    case .neutral:
                                        return isFr ? "Effort quasi identique dans les deux sens." : "Nearly identical wind impact in both directions."
                                    }
                                }()

                                Text(verdictText)
                                    .cadenceFont(.caption, voice: .sharp, tabular: false)
                                    .foregroundStyle(CadenceColors.ink)
                                    .fixedSize(horizontal: false, vertical: true)

                                if cmp.recommendedDirection == .reverse {
                                    YellowVestButton(
                                        isFr ? "Enregistrer le sens inversé dans Mes sorties" : "Save Flipped Direction to Trips",
                                        icon: .refreshCw,
                                        fullWidth: true
                                    ) {
                                        Task { await savePreferredLoopDirection(flip: true) }
                                    }
                                }
                            }
                        }
                    }

                    if let loopSavedNotice {
                        Text(loopSavedNotice)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CadenceColors.beaconGreen)
                    }
                }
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
        let activeTrip = waterScanTrip ?? importedMultiToolTrip ?? appState.activeTrip
        let gaps = activeTrip.map {
            OverpassWaterGapEngine.calculateWaterGaps(
                amenities: scannedAmenities,
                totalDistanceKm: $0.route.distanceKm
            )
        }
        let filteredAmenities = scannedAmenities.filter { item in
            if let selectedAmenityCategory { return item.category == selectedAmenityCategory }
            return true
        }

        return CadenceCard(
            title: isFr ? "Eau & boulangeries sur la trace" : "Water & bakery finder",
            subtitle: isFr ? "Vérifie les horaires d'ouverture à ton heure de passage." : "Checks live opening hours at your exact arrival ETA."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                CadenceSegmentedControl(
                    selection: $waterSourceMode,
                    options: WaterSourceMode.allCases,
                    compact: true,
                    titleProvider: { mode in
                        switch mode {
                        case .active: return isFr ? "Sortie active" : "Active Ride"
                        case .gpx: return "GPX / FIT"
                        case .originDest: return "A → B"
                        }
                    }
                )

                if waterSourceMode == .gpx {
                    HStack {
                        CadenceSecondaryButton(
                            importedMultiToolTrip == nil ? (isFr ? "Importer GPX / TCX / FIT" : "Import GPX / TCX / FIT") : importedMultiToolTrip!.name,
                            systemImage: "doc.badge.plus",
                            compact: true
                        ) {
                            showFileImporter = true
                        }
                        Spacer()
                    }
                } else if waterSourceMode == .originDest {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            ConcentricPod(padding: 10) {
                                TextField(isFr ? "Départ (ville, adresse)" : "Origin (city, address)", text: $originQuery)
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            CadenceSecondaryButton(
                                isFr ? "Chercher" : "Find",
                                compact: true
                            ) {
                                Task { await searchLocations(query: originQuery, isOrigin: true) }
                            }
                        }
                        if !originResults.isEmpty && selectedOrigin == nil {
                            ForEach(originResults.prefix(3)) { item in
                                Button {
                                    selectedOrigin = item
                                    originQuery = item.name
                                    originResults = []
                                } label: {
                                    Text(item.fullDisplayName)
                                        .font(.caption)
                                        .lineLimit(1)
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            ConcentricPod(padding: 10) {
                                TextField(isFr ? "Arrivée (ville, adresse)" : "Destination (city, address)", text: $destQuery)
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                            }
                            CadenceSecondaryButton(
                                isFr ? "Chercher" : "Find",
                                compact: true
                            ) {
                                Task { await searchLocations(query: destQuery, isOrigin: false) }
                            }
                        }
                        if !destResults.isEmpty && selectedDest == nil {
                            ForEach(destResults.prefix(3)) { item in
                                Button {
                                    selectedDest = item
                                    destQuery = item.name
                                    destResults = []
                                } label: {
                                    Text(item.fullDisplayName)
                                        .font(.caption)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                }

                Button {
                    Task { await scanWaterAndBakeries() }
                } label: {
                    HStack(spacing: 6) {
                        if isScanningAmenities {
                            ProgressView().controlSize(.small)
                        }
                        Text(isScanningAmenities
                             ? (isFr ? "Recherche sur la trace…" : "Scanning corridor…")
                             : (isFr ? "Scanner eau & boulangeries" : "Scan Water & Bakeries"))
                            .cadenceFont(.sectionHeading)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .foregroundStyle(CadenceColors.inkInverse)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(CadenceColors.ink)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .disabled(isScanningAmenities)

                if let waterScanError {
                    Text(waterScanError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if let gaps, gaps.status != .clear, !scannedAmenities.isEmpty {
                    ConcentricPod(
                        padding: 10,
                        backgroundColor: CadenceChipTokens.tokens(for: gaps.status == .critical ? LayeredTokenTheme.rose : LayeredTokenTheme.amber).surface
                    ) {
                        CadenceInsightText(
                            headline: isFr
                                ? "Écart sans eau max : \(Int(gaps.maxGapKm.rounded())) km"
                                : "Longest water gap: \(Int(gaps.maxGapKm.rounded())) km",
                            detail: isFr ? "Remplis tes bidons avant ce secteur." : "Top up bottles before this stretch.",
                            compact: true
                        )
                    }
                }

                if !scannedAmenities.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            CadenceChip(isFr ? "Tous" : "All", theme: .greyscale, isSelected: selectedAmenityCategory == nil) {
                                selectedAmenityCategory = nil
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            ForEach(AmenityCategory.allCases, id: \.self) { cat in
                                CadenceChip(cat.rawValue.capitalized, theme: .sky, isSelected: selectedAmenityCategory == cat) {
                                    selectedAmenityCategory = cat
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                        .padding(.vertical, 2)
                    }

                    ForEach(filteredAmenities.prefix(20)) { amenity in
                        let depTime = activeTrip?.departureTime ?? "08:30"
                        let etaDetails = OverpassWaterGapEngine.calculateAmenityEtaDetails(
                            departureTime: depTime,
                            routeKm: amenity.routeKm,
                            effectiveSpeedKmH: 22.0
                        )
                        let verdict = OpeningHoursParser.evaluateOpeningHoursAtArrival(
                            openingHours: amenity.openingHours,
                            targetDateStr: activeTrip?.departureDate,
                            arrivalTimeHHMM: etaDetails.etaHHMM,
                            lang: appState.lang
                        )

                        ConcentricPod(padding: 12) {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(amenity.name)
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(1)
                                    Text("km \(String(format: "%.1f", amenity.routeKm)) · ETA \(etaDetails.etaHHMM) · \(amenity.category.rawValue)")
                                        .cadenceFont(.caption, voice: .sharp)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                if let status = verdict?.status, status != .unknown {
                                    CadenceBadge(
                                        status == .open ? (isFr ? "Ouvert" : "Open")
                                            : (status == .closingSoon ? (isFr ? "Ferme tôt" : "Closing") : (isFr ? "Fermé" : "Closed")),
                                        theme: status == .open ? .emerald : (status == .closingSoon ? .amber : .rose),
                                        size: .sm
                                    )
                                    .fixedSize(horizontal: true, vertical: false)
                                }
                            }
                        }
                    }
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

        let tierBadgeTheme: LayeredTokenTheme = {
            switch kit.tierTheme {
            case .sky: return .sky
            case .teal: return .teal
            case .emerald: return .emerald
            case .amber: return .amber
            }
        }()

        return CadenceCard(
            title: isFr ? "Tenue conseillée" : "What to wear today",
            subtitle: "\(isFr ? "Ressenti à vélo" : "Riding wind-chill"): \(kit.feelsLikeC)°C",
            badge: { CadenceBadge(kit.tierBadge, theme: tierBadgeTheme, size: .sm) }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                ConcentricPod(padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(kit.upperBody)
                            .font(CadenceFonts.font(size: 14, weight: .semibold, voice: .sharp, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(kit.lowerAndExtremities)
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !kit.opticsAndShield.isEmpty {
                            Text(kit.opticsAndShield)
                                .cadenceFont(.caption, voice: .sharp, tabular: false)
                                .foregroundStyle(CadenceColors.inkMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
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
            lockerRefuelMinutes: 0,
            showerChangeMinutes: leaveShowerMin,
            breakRoomBreakfastMinutes: 0
        )
        let tl = TimelineEngine.calculateReverseTimeline(
            route: route,
            office: office,
            weather: WeatherCondition(),
            tripTag: "COMMUTE",
            destinationName: isFr ? "Arrivée" : "Destination",
            lang: appState.lang,
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: leaveSpeedKmH,
                calmSpeedKmH: leaveSpeedKmH,
                arriveAtMode: true
            ),
            riderSpecs: appState.riderSpecs
        )

        let arrivalDateBinding = Binding<Date>(
            get: {
                let parts = leaveArrivalTime.split(separator: ":").compactMap { Int($0) }
                var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                comps.hour = parts.count >= 1 ? parts[0] : 9
                comps.minute = parts.count >= 2 ? parts[1] : 0
                return Calendar.current.date(from: comps) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                leaveArrivalTime = String(format: "%02d:%02d", comps.hour ?? 9, comps.minute ?? 0)
            }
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
                        subValue: "\(isFr ? "Arrivée" : "Arrive") \(tl.shiftStartTime)",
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

                ConcentricPod(padding: 12) {
                    HStack {
                        Text(isFr ? "Arrivée souhaitée" : "Target arrival time")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        DatePicker(
                            "",
                            selection: arrivalDateBinding,
                            displayedComponents: .hourAndMinute
                        )
                        .labelsHidden()
                    }
                }

                toolSlider(title: isFr ? "Distance" : "Distance", valueText: "\(Int(leaveDistanceKm)) km", value: $leaveDistanceKm, range: 5...120, step: 1)
                toolSlider(title: isFr ? "Allure" : "Speed", valueText: "\(Int(leaveSpeedKmH)) km/h", value: $leaveSpeedKmH, range: 14...36, step: 1)
                toolSlider(title: isFr ? "Douche & vestiaire" : "Shower & change", valueText: "\(Int(leaveShowerMin)) min", value: $leaveShowerMin, range: 0...30, step: 5)
            }
        }
    }

    private var stemStickerTool: some View {
        let activeTrip = importedMultiToolTrip ?? appState.activeTrip ?? SampleTrips.gravelLoop
        let sticker = StemStickerEngine.buildStemStickerData(
            trip: activeTrip,
            riderSpecs: appState.riderSpecs,
            amenities: scannedAmenities.isEmpty ? appState.activeTripAmenities : scannedAmenities,
            presetId: stemPresetId,
            lang: appState.lang
        )

        return CadenceCard(
            title: isFr ? "Sticker cadre" : "Top-tube stem sticker",
            subtitle: "\(sticker.title) · \(Int(sticker.distanceKm.rounded())) km · +\(sticker.elevationGainM) m"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                CadenceFlowLayout(spacing: 8, lineSpacing: 8) {
                    CadenceChip("Road 36mm", theme: .sky, isSelected: stemPresetId == "road") { stemPresetId = "road" }
                        .fixedSize(horizontal: true, vertical: false)
                    CadenceChip("Gravel 46mm", theme: .amber, isSelected: stemPresetId == "gravel") { stemPresetId = "gravel" }
                        .fixedSize(horizontal: true, vertical: false)
                    CadenceSecondaryButton(
                        "GPX",
                        systemImage: "doc.badge.plus",
                        compact: true
                    ) {
                        showFileImporter = true
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }

                Button {
                    showStemPrintSheet = true
                } label: {
                    Label(
                        isFr ? "Imprimer le PDF échelle 1:1" : "Print Real-Scale PDF",
                        systemImage: "printer.fill"
                    )
                    .cadenceFont(.sectionHeading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
                    .foregroundStyle(CadenceColors.inkInverse)
                    .padding(.horizontal, 16)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(CadenceColors.ink)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(sticker.title.uppercased())
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.ink)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text("\(sticker.startTime) → \(sticker.finishHHMM)")
                            .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(CadenceColors.ink)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    Text("\(sticker.fuelCueLine) · \(sticker.tyrePressureLine)")
                        .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.inkSecondary)

                    LaneDivider()

                    ForEach(sticker.rows, id: \.id) { row in
                        HStack(spacing: 8) {
                            Text(String(format: "%.0f km", row.km))
                                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                .foregroundStyle(CadenceColors.ink)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .frame(minWidth: 52, alignment: .leading)
                            Text(row.title)
                                .font(CadenceFonts.font(size: 12, weight: row.emphasis == true ? .bold : .medium, voice: .sharp, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.ink)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            if let eta = row.etaHHMM {
                                Text(eta)
                                    .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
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
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(valueText)
                    .cadenceFont(.sectionHeading)
                    .foregroundStyle(CadenceColors.ink)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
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

    // MARK: - Standalone Multi-Tool Actions

    private func handleImportedRouteFile(_ url: URL) async {
        importError = nil
        if let imported = await appState.importRouteFromFileURL(url) {
            importedMultiToolTrip = imported
            loopAnalysis = nil
            loopSavedNotice = nil
        } else {
            importError = appState.importError ?? (isFr ? "Fichier illisible." : "Could not parse route file.")
        }
    }

    private func analyzeFlipMyLoop() async {
        guard let targetTrip = importedMultiToolTrip ?? appState.activeTrip else { return }
        isAnalyzingLoop = true
        loopSavedNotice = nil
        defer { isAnalyzingLoop = false }

        let targetDate = targetTrip.departureDate ?? ISO8601DateFormatter.string(
            from: Date(),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )
        loopAnalysis = await appState.routeWeatherService.analyzeRouteWeather(
            trip: targetTrip,
            targetDate: targetDate,
            departureTime: targetTrip.departureTime ?? "08:30",
            lang: appState.lang,
            ftpWatts: appState.riderSpecs.ftpWatts
        )
    }

    private func savePreferredLoopDirection(flip: Bool) async {
        guard var target = importedMultiToolTrip ?? appState.activeTrip else { return }
        if flip, let coords = target.route.coordinates, coords.count >= 2 {
            target.route.coordinates = Array(coords.reversed())
            if let profile = target.route.elevationProfile, !profile.isEmpty {
                let total = target.route.distanceKm
                target.route.elevationProfile = profile.reversed().map { pt in
                    var copy = pt
                    copy.distKm = max(0, total - pt.distKm)
                    return copy
                }
            }
        }
        await appState.saveTrip(target)
        importedMultiToolTrip = target
        loopSavedNotice = isFr ? "Sens inversé enregistré dans tes sorties." : "Saved flipped loop to your trips."
    }

    private func searchLocations(query: String, isOrigin: Bool) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return }
        if let results = try? await appState.locationSearchService.searchLocationSuggestions(
            trimmed,
            options: SearchLocationOptions(lang: appState.lang, limit: 5)
        ) {
            if isOrigin {
                selectedOrigin = nil
                originResults = results
            } else {
                selectedDest = nil
                destResults = results
            }
        }
    }

    private func scanWaterAndBakeries() async {
        isScanningAmenities = true
        waterScanError = nil
        defer { isScanningAmenities = false }

        var tripToScan: TripProfile?
        switch waterSourceMode {
        case .active:
            tripToScan = appState.activeTrip
            if tripToScan == nil {
                waterScanError = isFr ? "Aucune sortie active." : "No active ride selected."
                return
            }
        case .gpx:
            tripToScan = importedMultiToolTrip
            if tripToScan == nil {
                waterScanError = isFr ? "Importe d'abord un fichier GPX." : "Import a GPX / TCX / FIT file first."
                return
            }
        case .originDest:
            let origText = selectedOrigin?.fullDisplayName ?? originQuery
            let destText = selectedDest?.fullDisplayName ?? destQuery
            guard !origText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !destText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                waterScanError = isFr ? "Renseigne un départ et une arrivée." : "Enter both an origin and destination."
                return
            }
            do {
                let calculated = try await appState.routingService.calculateAutoBikeRoute(
                    originText: origText,
                    destText: destText,
                    originCoordsOverride: selectedOrigin?.coordinates,
                    destCoordsOverride: selectedDest?.coordinates,
                    lang: appState.lang
                )
                var draft = SampleTrips.gravelLoop
                draft.id = "water-scan-\(UUID().uuidString.prefix(6))"
                draft.name = "\(originQuery) → \(destQuery)"
                draft.route.origin = origText
                draft.route.destination = destText
                draft.route.distanceKm = calculated.distanceKm
                draft.route.elevationGainM = calculated.elevationGainM
                draft.route.coordinates = calculated.coordinates
                draft.route.elevationProfile = calculated.elevationProfile
                tripToScan = draft
            } catch {
                waterScanError = error.localizedDescription
                return
            }
        }

        guard let target = tripToScan,
              let coords = target.route.coordinates,
              coords.count >= 2 else {
            waterScanError = isFr ? "Tracé sans coordonnées GPS." : "Route has no GPS coordinates."
            return
        }

        waterScanTrip = target
        do {
            let found = try await appState.overpassService.scanCorridorAmenities(
                coordinates: coords,
                totalDistanceKm: target.route.distanceKm,
                stageId: target.id,
                elevationProfile: target.route.elevationProfile,
                lang: appState.lang
            )
            scannedAmenities = found
        } catch {
            waterScanError = error.localizedDescription
        }
    }
}
