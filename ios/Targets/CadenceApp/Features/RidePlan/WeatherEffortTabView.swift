import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct WeatherEffortTabView: View {
    @Bindable var viewModel: RidePlanViewModel

    @State private var weatherSubTab: String = "wind" // "wind" | "visibility"
    @State private var showWindSimulator: Bool = false
    @State private var showSectorBreakdown: Bool = false
    @State private var showKitDetails: Bool = true
    @State private var showWattsExplainer: Bool = false
    @State private var showWattBudget: Bool = true

    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            atmosphereWeatherCard
            powerAndResistanceCard
        }
    }

    // MARK: - Atmosphere & Weather Conditions Card (Full AtmosphereCard.tsx Parity)

    private var atmosphereWeatherCard: some View {
        let weather = viewModel.trip.weather
        let vis = viewModel.visibility
        let kit = viewModel.kitRecommendation
        let physics = viewModel.physics
        let wind = viewModel.windInsight
        let cardinal = PhysicsEngine.degreesToCompassCardinal(weather.windDirectionDegrees, lang: viewModel.lang)
        let roadLabel: String = {
            switch physics.roadCondition {
            case .dry: return isFr ? "Routes sèches" : "Dry roads"
            case .damp: return isFr ? "Routes humides" : "Damp roads"
            case .wet: return isFr ? "Routes mouillées" : "Wet roads"
            }
        }()
        let sourceLabel: String = {
            switch (weather.source ?? "planned").lowercased() {
            case "live": return isFr ? "Direct" : "Live"
            case "simulated": return isFr ? "Simulé" : "Simulated"
            default: return isFr ? "Prévu" : "Planned"
            }
        }()

        return CadenceCard(
            title: isFr ? "Conditions météo" : "Weather conditions",
            subtitle: "\(vis.dateStr) · \(viewModel.timeline.hardDepartureTime) · \(sourceLabel)",
            icon: .cloudSun,
            iconTheme: .sky,
            badge: {
                CadenceBadge(
                    sourceLabel,
                    theme: weather.source == "simulated" ? .amber : .teal,
                    icon: .cloudSun,
                    size: .sm
                )
            },
            action: {
                Button {
                    Task { await viewModel.syncLiveWeather() }
                } label: {
                    HStack(spacing: 4) {
                        if viewModel.isSyncingWeather {
                            ProgressView().controlSize(.mini)
                        } else {
                            CadenceKeylineIcon(.refreshCw, size: 11.5)
                        }
                        Text(isFr ? "Sync" : "Sync")
                            .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                    }
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                // 1. WeatherGlance Hero Pod
                ConcentricPod(padding: 14) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(Int(weather.temperatureC.rounded()))°")
                                .font(CadenceFonts.font(size: 40, weight: .bold, voice: .rounded, relativeTo: .largeTitle))
                                .monospacedDigit()
                                .tracking(-1.0)
                                .foregroundStyle(CadenceColors.ink)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(isFr ? vis.weatherDescFr : vis.weatherDescEn)
                                    .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .headline))
                                    .foregroundStyle(CadenceColors.ink)
                                Text(isFr ? "Ressenti \(kit.feelsLikeC)°C" : "Feels like \(kit.feelsLikeC)°C")
                                    .cadenceFont(.caption, voice: .sharp)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                            .padding(.top, 4)

                            Spacer(minLength: 4)

                            Text("\(sourceLabel) · \(viewModel.timeline.hardDepartureTime)")
                                .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                .foregroundStyle(CadenceColors.hex("#111111"))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(CadenceColors.volt)
                                .clipShape(Capsule())
                        }

                        LaneDivider()

                        HStack(alignment: .top, spacing: 10) {
                            weatherMiniStat(
                                label: isFr ? "Vent" : "Wind",
                                value: "\(Int(weather.baseWindSpeedKmH.rounded())) km/h",
                                detail: isFr ? "Secteur \(cardinal)" : "From \(cardinal)"
                            )
                            weatherMiniStat(
                                label: isFr ? "Rafales" : "Gusts",
                                value: "\(Int(weather.estuaryGustKmH.rounded())) km/h",
                                detail: isFr ? "Pointe" : "Peak wind"
                            )
                            weatherMiniStat(
                                label: isFr ? "Pluie" : "Rain",
                                value: "\(Int(weather.precipitationRiskPercent.rounded()))%",
                                detail: roadLabel
                            )
                        }

                        LaneDivider()

                        // Light on the Road Hatched Daylight Bar
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(isFr ? "Lumière sur la route" : "Light on the road")
                                    .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                Text(
                                    vis.nightPercent > 0
                                        ? "\(vis.daylightPercent)% \(isFr ? "jour" : "daylight") · \(vis.lightingGear.recommendedLumens)"
                                        : "\(vis.daylightPercent)% \(isFr ? "de jour" : "daylight")"
                                )
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.ink)
                            }

                            GeometryReader { geo in
                                let w = geo.size.width
                                let nightW = w * CGFloat(max(0, min(100, vis.nightPercent))) / 100.0
                                let twiW = w * CGFloat(max(0, min(100, vis.twilightPercent))) / 100.0
                                let dayW = max(0, w - nightW - twiW)

                                ZStack(alignment: .leading) {
                                    TarmacHatch(cornerRadius: 5)
                                    HStack(spacing: 0) {
                                        if nightW > 0 { Color.clear.frame(width: nightW) }
                                        if twiW > 0 { CadenceColors.hex("#F59E0B").opacity(0.65).frame(width: twiW) }
                                        if dayW > 0 { CadenceColors.hex("#FCD34D").frame(width: dayW) }
                                    }
                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                            }
                            .frame(height: 10)

                            HStack {
                                Text("\(vis.rolloutTime) \(isFr ? "départ" : "start")")
                                Spacer()
                                Text("\(isFr ? "Lever" : "Sunrise") \(vis.solar.sunrise)")
                                Spacer()
                                Text("\(vis.arrivalTime) \(isFr ? "fin" : "finish")")
                            }
                            .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                            .monospacedDigit()
                            .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                }

                // 2. Sub-Tab Switcher: Wind & Aero vs Visibility & Lights
                HStack(spacing: 8) {
                    CadenceChip(
                        isFr ? "Vent & Allure" : "Wind & Aero",
                        theme: .teal,
                        systemImage: "wind",
                        isSelected: weatherSubTab == "wind"
                    ) {
                        weatherSubTab = "wind"
                    }

                    CadenceChip(
                        isFr ? "Lumière & Phares" : "Visibility & Lights",
                        theme: .amber,
                        systemImage: "sun.horizon.fill",
                        isSelected: weatherSubTab == "visibility"
                    ) {
                        weatherSubTab = "visibility"
                    }
                }

                if weatherSubTab == "wind" {
                    windAndAeroPanel(wind: wind, physics: physics, weather: weather)
                } else {
                    visibilityAndLightsPanel(vis: vis)
                }

                // 3. Collapsible Full Kit Advisor ("What to wear")
                ConcentricPod(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            showKitDetails.toggle()
                        } label: {
                            HStack {
                                Text(isFr ? "TENUE CONSEILLÉE" : "WHAT TO WEAR")
                                    .cadenceFont(.eyebrow)
                                    .foregroundStyle(CadenceColors.inkMuted)
                                Spacer()
                                CadenceBadge(kit.tierBadge, theme: .sky, size: .sm)
                                Image(systemName: showKitDetails ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                        }
                        .buttonStyle(.plain)

                        if showKitDetails {
                            VStack(alignment: .leading, spacing: 6) {
                                kitRow(label: isFr ? "Haut" : "Upper", text: kit.upperBody)
                                kitRow(label: isFr ? "Bas & extrémités" : "Lower", text: kit.lowerAndExtremities)
                                if !kit.opticsAndShield.isEmpty {
                                    kitRow(label: isFr ? "Optique & pluie" : "Optics", text: kit.opticsAndShield)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func kitRow(label: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(CadenceFonts.font(size: 10.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
            Text(text)
                .font(CadenceFonts.font(size: 13, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                .foregroundStyle(CadenceColors.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func windAndAeroPanel(
        wind: HumanWindImpactResult,
        physics: PhysicsCalculationResult,
        weather: WeatherCondition
    ) -> some View {
        let isEffortMode = viewModel.trip.route.pacingMode == "effort"
        return VStack(alignment: .leading, spacing: 10) {
            // Invisible Hill + Pacing Mode Row
            ConcentricPod(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "IMPACT DU VENT" : "WIND IMPACT")
                                .cadenceFont(.eyebrow)
                                .foregroundStyle(CadenceColors.inkMuted)
                            Text(
                                wind.ghostElevationM > 20
                                    ? (isFr ? "Col invisible : +\(wind.ghostElevationM) m" : "Invisible hill: +\(wind.ghostElevationM) m")
                                    : (wind.ghostElevationM < -20
                                        ? (isFr ? "Vent de dos : \(abs(wind.ghostElevationM)) m gratuits" : "Free tailwind: \(abs(wind.ghostElevationM)) m boost")
                                        : (isFr ? "Conditions calmes" : "Calm wind profile"))
                            )
                            .font(CadenceFonts.font(size: 14.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)

                            if let climb = wind.iconicClimbComparison, !climb.isEmpty {
                                Text(climb)
                                    .cadenceFont(.caption, voice: .sharp, tabular: false)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                        }
                        Spacer()
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            viewModel.flipLoopDirection()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrow.left.arrow.right")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(isFr ? "Inverser" : "Flip loop")
                                    .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                            }
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CadenceColors.card)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }

                    LaneDivider()

                    // Pacing Mode Toggle: Steady Speed vs Steady Effort
                    HStack(spacing: 8) {
                        Text(isFr ? "Stratégie" : "Pacing")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkMuted)
                        Spacer()
                        CadenceChip(isFr ? "Vitesse fixe" : "Steady speed", theme: .sky, isSelected: !isEffortMode) {
                            viewModel.setPacingMode("speed")
                        }
                        CadenceChip(isFr ? "Effort fixe" : "Steady effort", theme: .emerald, isSelected: isEffortMode) {
                            viewModel.setPacingMode("effort")
                        }
                    }
                }
            }

            // Effort-Colored Elevation Profile + Dedicated Wind Ribbon
            if let sectors = viewModel.sectorForecast?.sectors, !sectors.isEmpty {
                ConcentricPod(padding: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(isFr ? "EFFORT & VENT SUR LE PARCOURS" : "EFFORT & WIND ALONG ROUTE")
                                .cadenceFont(.eyebrow)
                                .foregroundStyle(CadenceColors.inkMuted)
                            Spacer()
                            if let summary = viewModel.sectorForecast?.conditionsSummary {
                                Text("~\(String(format: "%.1f", summary.estimatedAvgSpeedKmH)) km/h \(isFr ? "est." : "est.")")
                                    .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2, tabular: true))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                        }

                        if let profile = viewModel.trip.route.elevationProfile, profile.count >= 2 {
                            ElevationTerrainStripView(
                                profile: profile,
                                totalDistanceKm: viewModel.trip.route.distanceKm,
                                compact: false,
                                scrubDistanceKm: viewModel.scrubDistanceKm,
                                onScrubDistanceKm: { km in
                                    viewModel.scrubDistanceKm = km
                                },
                                windSectors: sectors,
                                lang: viewModel.lang
                            )
                        } else {
                            RouteWindRibbonView(
                                sectors: sectors,
                                lang: viewModel.lang,
                                activeDistanceKm: viewModel.scrubDistanceKm,
                                compact: false
                            )
                        }

                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            showSectorBreakdown.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Text(isFr ? "Détail par secteur (allure estimée)" : "Section-by-section pace estimate")
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .foregroundStyle(CadenceColors.ink)
                                Spacer()
                                Image(systemName: showSectorBreakdown ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            .padding(.top, 2)
                        }
                        .buttonStyle(.plain)

                        CadenceCollapsible(isOpen: showSectorBreakdown) {
                            VStack(spacing: 6) {
                                ForEach(sectors, id: \.index) { sec in
                                    let estSpeed = Int((sec.estimatedSpeedKmH ?? sec.effectiveSpeedKmH).rounded())
                                    let estMin = sec.estimatedDurationMin ?? sec.durationMin
                                    let gradeStr: String = {
                                        guard let g = sec.gradePct, abs(g) >= 0.3 else { return "" }
                                        return String(format: " · %+.1f%%", g)
                                    }()
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text("KM \(Int(sec.startKm.rounded()))–\(Int(sec.endKm.rounded())) · \(sec.etaHHMM)\(gradeStr)")
                                                .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption, tabular: true))
                                                .foregroundStyle(CadenceColors.ink)
                                            Text("\(Int(sec.temperatureC.rounded()))°C · \(RouteWindRibbonView.shortWindLabel(for: sec, lang: viewModel.lang))")
                                                .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                                .foregroundStyle(CadenceColors.inkSecondary)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 1) {
                                            Text("~\(estSpeed) km/h")
                                                .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                                .foregroundStyle(CadenceColors.ink)
                                            Text("\(estMin) min · \(sec.legWatts) W")
                                                .font(CadenceFonts.font(size: 10.5, weight: .medium, voice: .rounded, relativeTo: .caption2, tabular: true))
                                                .foregroundStyle(CadenceColors.inkMuted)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 7)
                                    .background(CadenceColors.card)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }

                                Text(
                                    isFr
                                        ? "Estimation indicative basée sur le relief et le vent prévu en terrain dégagé."
                                        : "Estimate based on route hills and open-air wind forecast — actual pace varies with shelter."
                                )
                                .font(CadenceFonts.font(size: 10.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.inkMuted)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 2)
                            }
                            .padding(.top, 4)
                        }
                    }
                }
            }

            // Interactive Wind & Weather Simulator Toggle
            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                showWindSimulator.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(CadenceChipTokens.tokens(for: LayeredTokenTheme.teal).primary)
                    Text(isFr ? "Simuler vent, pluie ou température" : "Simulate wind, rain or temperature")
                        .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.ink)
                    Spacer()
                    Image(systemName: showWindSimulator ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(CadenceColors.inkMuted)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(CadenceColors.pod)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            CadenceCollapsible(isOpen: showWindSimulator) {
                ConcentricPod(padding: 12) {
                    VStack(alignment: .leading, spacing: 12) {
                        // Wind Direction Chips
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(
                                    [
                                        ("calm", isFr ? "Calme" : "Calm"),
                                        ("tailwind", isFr ? "Dos" : "Tailwind"),
                                        ("cross-headwind", isFr ? "3/4 face" : "Cross"),
                                        ("headwind", isFr ? "Face" : "Headwind"),
                                    ],
                                    id: \.0
                                ) { code, label in
                                    CadenceChip(label, theme: .teal, isSelected: weather.windDirection == code) {
                                        viewModel.updateWeatherSimulation(windDirection: code)
                                    }
                                }
                            }
                        }

                        // Wind Speed Slider
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(isFr ? "Vitesse du vent" : "Wind speed")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                Text("\(Int(weather.baseWindSpeedKmH.rounded())) km/h")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.ink)
                            }
                            PelotonSlider(
                                value: Binding(
                                    get: { viewModel.trip.weather.baseWindSpeedKmH },
                                    set: { viewModel.updateWeatherSimulation(windSpeedKmH: $0) }
                                ),
                                in: 0...45,
                                step: 1,
                                label: "Wind speed"
                            )
                        }

                        // Temperature Slider
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(isFr ? "Température" : "Temperature")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                Text("\(Int(weather.temperatureC.rounded()))°C")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.ink)
                            }
                            PelotonSlider(
                                value: Binding(
                                    get: { viewModel.trip.weather.temperatureC },
                                    set: { viewModel.updateWeatherSimulation(tempC: $0) }
                                ),
                                in: -2...34,
                                step: 1,
                                label: "Temperature"
                            )
                        }

                        // Rain Risk Slider
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(isFr ? "Risque de pluie" : "Rain risk")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                Spacer()
                                Text("\(Int(weather.precipitationRiskPercent.rounded()))%")
                                    .cadenceFont(.caption, voice: .rounded)
                                    .foregroundStyle(CadenceColors.ink)
                            }
                            PelotonSlider(
                                value: Binding(
                                    get: { viewModel.trip.weather.precipitationRiskPercent },
                                    set: { viewModel.updateWeatherSimulation(rainRiskPct: $0) }
                                ),
                                in: 0...100,
                                step: 5,
                                label: "Rain risk"
                            )
                        }
                    }
                }
            }
        }
    }

    private func visibilityAndLightsPanel(vis: RideVisibilityAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Solar Ephemeris Pod
            ConcentricPod(padding: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(isFr ? "ÉPHÉMÉRIDES SOLAIRES" : "SOLAR WINDOWS")
                        .cadenceFont(.eyebrow)
                        .foregroundStyle(CadenceColors.inkMuted)

                    HStack(spacing: 10) {
                        weatherMiniStat(label: isFr ? "Aube" : "Dawn", value: vis.solar.civilDawn, detail: isFr ? "Civile" : "Civil")
                        weatherMiniStat(label: isFr ? "Lever" : "Sunrise", value: vis.solar.sunrise, detail: vis.solar.daylightHoursFormatted)
                        weatherMiniStat(label: isFr ? "Coucher" : "Sunset", value: vis.solar.sunset, detail: "\(isFr ? "Crépusc." : "Dusk") \(vis.solar.civilDusk)")
                    }
                }
            }

            // Lighting Gear Pod
            ConcentricPod(padding: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(isFr ? "ÉCLAIRAGE RECOMMANDÉ" : "LIGHTING SPEC")
                            .cadenceFont(.eyebrow)
                            .foregroundStyle(CadenceColors.inkMuted)
                        Spacer()
                        CadenceBadge(vis.lightingGear.recommendedLumens, theme: vis.nightPercent > 0 ? .amber : .emerald, systemImage: "flashlight.on.fill", size: .sm)
                    }
                    Text(isFr ? vis.lightingGear.beamModeFr : vis.lightingGear.beamModeEn)
                        .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .sharp, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                    Text(isFr ? vis.lightingGear.rearBeaconFr : vis.lightingGear.rearBeaconEn)
                        .cadenceFont(.caption, voice: .sharp, tabular: false)
                        .foregroundStyle(CadenceColors.inkSecondary)
                    Text(isFr ? vis.passiveGear.eyewearFr : vis.passiveGear.eyewearEn)
                        .cadenceFont(.caption, voice: .sharp, tabular: false)
                        .foregroundStyle(CadenceColors.inkMuted)
                }
            }

            if vis.surfaceCaution.isBlackIceRisk,
               let msg = isFr ? vis.surfaceCaution.messageFr : vis.surfaceCaution.messageEn {
                ConcentricPod(padding: 12, backgroundColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.rose).surface) {
                    CadenceInsightText(
                        headline: isFr ? "Alerte verglas possible" : "Black ice caution",
                        detail: msg,
                        compact: true
                    )
                }
            }
        }
    }

    private func weatherMiniStat(label: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
            Text(value)
                .font(CadenceFonts.font(size: 14.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                .monospacedDigit()
                .foregroundStyle(CadenceColors.ink)
            Text(detail)
                .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Power & Resistance Breakdown (Full PhysicsEngineCard.tsx Parity)

    private var powerAndResistanceCard: some View {
        let physics = viewModel.physics
        let surface = viewModel.surfaceBreakdown
        let wind = viewModel.windInsight
        let brief = viewModel.rideBrief
        let elevGain = Int((viewModel.trip.route.elevationGainM ?? 0).rounded())

        let aero = max(0, physics.aerodynamicDragWatts)
        let roll = max(0, physics.rollingResistanceWatts)
        let grav = max(0, physics.gravityWatts)
        let loss = max(0, physics.legWatts - physics.wheelWatts)
        let sumW = max(1.0, aero + roll + grav + loss)
        let airPct = Int((aero / sumW * 100.0).rounded())
        let rollPct = Int((roll / sumW * 100.0).rounded())
        let gravPct = Int((grav / sumW * 100.0).rounded())
        let roadPct = max(0, 100 - airPct)

        let zoneTheme: LayeredTokenTheme = {
            switch physics.powerZone {
            case "Z1", "Z2": return .emerald
            case "Z3": return .amber
            default: return .rose
            }
        }()

        let zoneSubtitle: String = {
            switch physics.powerZone {
            case "Z1": return isFr ? "Z1 · Récupération" : "Z1 · Easy spin"
            case "Z2": return isFr ? "Z2 · Endurance" : "Z2 · All-day steady"
            case "Z3": return isFr ? "Z3 · Tempo" : "Z3 · Brisk tempo"
            case "Z4": return isFr ? "Z4 · Seuil" : "Z4 · Threshold"
            default: return isFr ? "Z5 · VO2max" : "Z5 · VO2max surge"
            }
        }()

        return CadenceCard(
            title: isFr ? "Puissance et résistances" : "Power and resistance breakdown",
            subtitle: isFr
                ? "Mots simples, sensations et équilibre air / route / côtes."
                : "Plain words, body sensations, and simple tips.",
            icon: .gauge,
            iconTheme: .amber,
            badge: {
                CadenceBadge(zoneSubtitle, theme: zoneTheme, size: .sm)
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                // Guided vs Detailed + Explain Zones Popover
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        CadenceChip(
                            isFr ? "Vue guidée" : "Guided view",
                            theme: .teal,
                            systemImage: "circle.inset.filled",
                            isSelected: viewModel.effortGuidedMode
                        ) {
                            viewModel.effortGuidedMode = true
                        }

                        CadenceChip(
                            isFr ? "Vue détaillée" : "Detailed view",
                            theme: .greyscale,
                            systemImage: "slider.horizontal.3",
                            isSelected: !viewModel.effortGuidedMode
                        ) {
                            viewModel.effortGuidedMode = false
                        }

                        CadenceChip(
                            isFr ? "Zones FTP ?" : "Explain Zones",
                            theme: .purple,
                            systemImage: "info.circle",
                            isSelected: showWattsExplainer
                        ) {
                            showWattsExplainer.toggle()
                        }
                    }
                }

                CadenceCollapsible(isOpen: showWattsExplainer) {
                    ConcentricPod(padding: 12, backgroundColor: CadenceChipTokens.tokens(for: LayeredTokenTheme.purple).surface.opacity(0.6)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(isFr ? "Z1–Z5 en termes simples" : "Zones in plain words")
                                .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.ink)
                            Text(
                                isFr
                                    ? "Z1–Z2 : tu peux discuter facilement toute la journée. Z3 : souffle soutenu, phrases courtes. Z4–Z5 : effort intense réservé aux bosses."
                                    : "Z1–Z2: conversational all-day rhythm. Z3: steady brisk effort, short sentences. Z4–Z5: hard climbs and surges."
                            )
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                        }
                    }
                }

                // 2x2 Signature Breakdown Pods
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    breakdownPod(
                        title: isFr ? "Allure cible" : "Target pace",
                        value: String(format: "%.1f", physics.effectiveSpeedKmH),
                        unit: "km/h",
                        detail: isFr ? "Ajustée vent & terrain" : "Wind & terrain adjusted"
                    )

                    if viewModel.effortGuidedMode {
                        breakdownPod(
                            title: isFr ? "Sensation d'effort" : "Effort feel",
                            value: physics.powerZone,
                            unit: nil,
                            detail: zoneSubtitle
                        )
                    } else {
                        breakdownPod(
                            title: isFr ? "Puissance moy." : "Avg power",
                            value: "\(Int(physics.legWatts.rounded()))",
                            unit: "W",
                            detail: String(format: "%.1f W/kg · %d%% FTP", physics.wattsPerKg, Int(physics.ftpPercent.rounded()))
                        )
                    }

                    breakdownPod(
                        title: isFr ? "Côtes & surface" : "Hills & surface",
                        value: "+\(elevGain)",
                        unit: "m",
                        detail: "\(Int(surface.pavedPct.rounded()))% \(isFr ? "Bitume" : "Paved") · \(Int((surface.gravelPct + surface.singletrackPct).rounded()))% \(isFr ? "Chemins" : "Gravel")"
                    )

                    breakdownPod(
                        title: isFr ? "Vent vs route" : "Wind vs road",
                        value: "\(airPct)%",
                        unit: "air",
                        detail: wind.ghostElevationM >= 50
                            ? "+\(wind.ghostElevationM) m \(isFr ? "col invisible" : "invisible hill")"
                            : "\(roadPct)% \(isFr ? "roulement & côtes" : "rolling & hills")"
                    )
                }

                // Stacked Watt Budget Bar (Aero · Rolling · Hills)
                ConcentricPod(padding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(isFr ? "RÉPARTITION DE L'EFFORT" : "WHERE YOUR WATTS GO")
                                .cadenceFont(.eyebrow)
                                .foregroundStyle(CadenceColors.inkMuted)
                            Spacer()
                            Text("\(Int(physics.legWatts.rounded())) W · \(Int(physics.totalWorkKj.rounded())) kJ")
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.inkSecondary)
                        }

                        GeometryReader { geo in
                            let w = geo.size.width
                            let aeroW = w * CGFloat(aero / sumW)
                            let rollW = w * CGFloat(roll / sumW)
                            let gravW = w * CGFloat(grav / sumW)
                            let lossW = max(0, w - aeroW - rollW - gravW)
                            HStack(spacing: 2) {
                                if aeroW > 2 { RoundedRectangle(cornerRadius: 4).fill(CadenceColors.hex("#0284C7")).frame(width: aeroW) }
                                if rollW > 2 { RoundedRectangle(cornerRadius: 4).fill(CadenceColors.hex("#D97706")).frame(width: rollW) }
                                if gravW > 2 { RoundedRectangle(cornerRadius: 4).fill(CadenceColors.hex("#E11D48")).frame(width: gravW) }
                                if lossW > 2 { RoundedRectangle(cornerRadius: 4).fill(CadenceColors.inkMuted.opacity(0.4)).frame(width: lossW) }
                            }
                        }
                        .frame(height: 8)

                        HStack(spacing: 12) {
                            budgetLegendDot(color: "#0284C7", text: "\(isFr ? "Air" : "Aero") \(airPct)%")
                            budgetLegendDot(color: "#D97706", text: "\(isFr ? "Pneus" : "Rolling") \(rollPct)%")
                            if gravPct > 0 {
                                budgetLegendDot(color: "#E11D48", text: "\(isFr ? "Côtes" : "Hills") \(gravPct)%")
                            }
                        }
                    }
                }

                // Tyre Pressure Pod (15%-drop Silca/SRAM model)
                ConcentricPod(padding: 12) {
                    let tp = brief.tyrePressure
                    HStack(spacing: 12) {
                        CadenceIconBadge(theme: .teal, systemImage: "gauge.with.dots.needle.33percent", size: .md)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Pression pneus conseillée" : "Recommended tyre pressure")
                                .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.ink)
                            Text(
                                "\(brief.tireWidthMm) mm · \(brief.isTubeless ? "Tubeless" : (isFr ? "Chambres" : "Tubes")) · \(tp.frontLoadPct)/\(tp.rearLoadPct)% \(isFr ? "charge" : "load")"
                            )
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkSecondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(TyrePressureEngine.formatPair(frontBar: tp.frontBar, rearBar: tp.rearBar, unit: .bar, lang: viewModel.lang))
                                .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.ink)
                            Text("\(tp.frontPsi)/\(tp.rearPsi) PSI")
                                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                }

                // Interactive Surface Profile Bar
                SurfaceProfileBarView(
                    breakdown: viewModel.surfaceBreakdown,
                    lang: viewModel.lang,
                    activeSegmentId: viewModel.selectedSurfaceSegmentId,
                    onSelectSegment: { seg in
                        viewModel.selectedSurfaceSegmentId = seg?.id
                    }
                )

                // Detected Climbs List
                if !viewModel.detectedClimbs.isEmpty {
                    LaneDivider()
                    VStack(alignment: .leading, spacing: 8) {
                        Text(isFr ? "CÔTES DÉTECTÉES" : "DETECTED CLIMBS")
                            .cadenceFont(.eyebrow)
                            .foregroundStyle(CadenceColors.inkMuted)
                        ForEach(viewModel.detectedClimbs, id: \.index) { climb in
                            HStack(spacing: 10) {
                                CadenceBadge(climb.category.rawValue, theme: .amber, size: .sm)
                                Text(climb.name)
                                    .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                    .foregroundStyle(CadenceColors.ink)
                                    .lineLimit(1)
                                Spacer()
                                Text("\(climb.elevationGainM) m · \(String(format: "%.1f%%", climb.avgGradePct))")
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .monospacedDigit()
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private func budgetLegendDot(color: String, text: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(CadenceColors.hex(color))
                .frame(width: 7, height: 7)
            Text(text)
                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                .monospacedDigit()
                .foregroundStyle(CadenceColors.inkSecondary)
        }
    }

    private func breakdownPod(title: String, value: String, unit: String?, detail: String) -> some View {
        ConcentricPod(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(CadenceFonts.font(size: 21, weight: .bold, voice: .rounded, relativeTo: .title3))
                        .monospacedDigit()
                        .tracking(-0.35)
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(1)
                    if let unit {
                        Text(unit)
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                }

                Text(detail)
                    .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
