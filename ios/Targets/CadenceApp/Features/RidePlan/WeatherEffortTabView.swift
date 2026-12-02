import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct WeatherEffortTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            weatherGlanceCard
            powerAndResistanceCard
        }
    }

    // MARK: - Weather Conditions (Matches WeatherGlance.tsx & Cockpit Reference)

    private var weatherGlanceCard: some View {
        let weather = viewModel.trip.weather
        let vis = viewModel.visibility
        let kit = viewModel.kitRecommendation
        let physics = viewModel.physics
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let cardinal = PhysicsEngine.degreesToCompassCardinal(weather.windDirectionDegrees, lang: viewModel.lang)
        let roadLabel: String = {
            switch physics.roadCondition {
            case .dry: return isFr ? "Routes sèches" : "Dry roads"
            case .damp: return isFr ? "Routes humides" : "Damp roads"
            case .wet: return isFr ? "Routes mouillées" : "Wet roads"
            }
        }()
        let sourceLabel: String = {
            let src = (weather.source ?? "planned").lowercased()
            if src == "live" { return isFr ? "Direct" : "Live" }
            return isFr ? "Prévu" : "Planned"
        }()

        return CadenceCard(
            title: isFr ? "Conditions météo" : "Weather conditions",
            subtitle: "\(vis.dateStr) · \(viewModel.timeline.hardDepartureTime) · \(isFr ? "Prévision de sortie" : "Ride weather forecast")",
            badge: {
                CadenceBadge(sourceLabel, theme: .teal, systemImage: "cloud.sun.fill", size: .sm)
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                // Hero Weather Glance Pod
                ConcentricPod(padding: 14) {
                    VStack(alignment: .leading, spacing: 14) {
                        // Top Row: 44pt Temp + Sky Condition + Feels Like | Planned Pill
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(Int(weather.temperatureC.rounded()))°")
                                .font(CadenceFonts.font(size: 44, weight: .heavy, voice: .rounded, relativeTo: .largeTitle))
                                .monospacedDigit()
                                .tracking(-1.2)
                                .foregroundStyle(CadenceColors.ink)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(isFr ? vis.weatherDescFr : vis.weatherDescEn)
                                    .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                                    .foregroundStyle(CadenceColors.ink)
                                Text(
                                    isFr
                                        ? "Ressenti \(kit.feelsLikeC)°C"
                                        : "Feels like \(kit.feelsLikeC)°C"
                                )
                                .cadenceFont(.caption, voice: .sharp)
                                .foregroundStyle(CadenceColors.inkSecondary)
                            }
                            .padding(.top, 4)

                            Spacer(minLength: 4)

                            Text("\(sourceLabel) · \(viewModel.timeline.hardDepartureTime)")
                                .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .monospacedDigit()
                                .foregroundStyle(yellowVest.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(CadenceColors.volt)
                                .clipShape(Capsule())
                        }

                        LaneDivider()

                        // 3-Column Strip: Wind | Gusts | Rain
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
                                .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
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
                                        if nightW > 0 {
                                            Color.clear.frame(width: nightW)
                                        }
                                        if twiW > 0 {
                                            CadenceColors.hex("#F59E0B").opacity(0.65).frame(width: twiW)
                                        }
                                        if dayW > 0 {
                                            CadenceColors.hex("#FCD34D").frame(width: dayW)
                                        }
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

                // Kit Recommendation Pod ("What to wear")
                ConcentricPod(padding: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(isFr ? "TENUE CONSEILLÉE" : "WHAT TO WEAR")
                                .cadenceFont(.eyebrow)
                                .foregroundStyle(CadenceColors.inkMuted)
                            Spacer()
                            CadenceBadge(kit.tierBadge, theme: .sky, size: .sm)
                        }
                        Text(kit.upperBody)
                            .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .sharp, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)
                        Text(kit.lowerAndExtremities)
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                    }
                }
            }
        }
    }

    private func weatherMiniStat(label: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
            Text(value)
                .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .headline))
                .monospacedDigit()
                .foregroundStyle(CadenceColors.ink)
            Text(detail)
                .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Power & Resistance Breakdown

    private var powerAndResistanceCard: some View {
        let physics = viewModel.physics
        let surface = viewModel.surfaceBreakdown
        let wind = viewModel.windInsight
        let elevGain = Int((viewModel.trip.route.elevationGainM ?? 0).rounded())

        let aero = max(0, physics.aerodynamicDragWatts)
        let roll = max(0, physics.rollingResistanceWatts)
        let grav = max(0, physics.gravityWatts)
        let sumW = max(1.0, aero + roll + grav)
        let airPct = Int((aero / sumW * 100.0).rounded())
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
            case "Z4": return isFr ? "Z4 · Seuil" : "Z4 · Hard threshold"
            default: return isFr ? "Z5 · VO2max" : "Z5 · VO2max surge"
            }
        }()

        return CadenceCard(
            title: isFr ? "Puissance et résistances" : "Power and resistance breakdown",
            subtitle: isFr
                ? "Mots simples, sensations et équilibre entre air, route et côtes."
                : "Plain words, body sensations, and simple tips.",
            badge: {
                CadenceBadge(zoneSubtitle, theme: zoneTheme, size: .sm)
            }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                // Guided vs Detailed Toggle Chips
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
                        detail: "\(Int(surface.pavedPct.rounded()))% \(isFr ? "Bitume" : "Paved") · \(Int((surface.gravelPct + surface.singletrackPct).rounded()))% \(isFr ? "Gravel" : "Gravel")"
                    )

                    breakdownPod(
                        title: isFr ? "Vent vs route" : "Wind vs road",
                        value: "\(airPct)%",
                        unit: isFr ? "air" : "air",
                        detail: wind.ghostElevationM >= 50
                            ? "+\(wind.ghostElevationM) m \(isFr ? "col invisible" : "invisible hill")"
                            : "\(roadPct)% \(isFr ? "roulement & côtes" : "rolling & hills")"
                    )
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
                                    .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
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

    private func breakdownPod(title: String, value: String, unit: String?, detail: String) -> some View {
        ConcentricPod(padding: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value)
                        .font(CadenceFonts.font(size: 22, weight: .heavy, voice: .rounded, relativeTo: .title3))
                        .monospacedDigit()
                        .tracking(-0.4)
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
