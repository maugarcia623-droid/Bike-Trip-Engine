import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct WeatherEffortTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            weatherAndDaylightCard
            effortAndSurfaceCard
        }
    }

    // MARK: - Weather, Wind & Daylight

    private var weatherAndDaylightCard: some View {
        let wind = viewModel.windInsight
        let vis = viewModel.visibility
        let kit = viewModel.kitRecommendation

        return CadenceCard(
            title: isFr ? "Météo, vent & lumière" : "Weather, wind & daylight",
            subtitle: "\(Int(viewModel.trip.weather.temperatureC.rounded()))°C · \(Int(viewModel.trip.weather.precipitationRiskPercent.rounded()))% \(isFr ? "pluie" : "rain")",
            headerIcon: { Image(systemName: "wind") }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    MetricPillView(
                        label: isFr ? "Col invisible" : "Invisible hill",
                        value: "\(wind.ghostElevationM)",
                        unit: "m",
                        subValue: wind.iconicClimbComparison,
                        variant: wind.ghostElevationM >= 250 ? .amber : .zinc
                    )
                    MetricPillView(
                        label: isFr ? "Éclairage" : "Lights",
                        value: vis.lightingGear.recommendedLumens,
                        subValue: "\(vis.daylightPercent)% \(isFr ? "jour" : "day")",
                        variant: vis.nightPercent > 0 ? .amber : .lime
                    )
                }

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
                            .cadenceFont(.body, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.ink)
                        Text(kit.lowerAndExtremities)
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                    }
                }
            }
        }
    }

    // MARK: - Effort, Climbs & Surface

    private var effortAndSurfaceCard: some View {
        let physics = viewModel.physics

        return CadenceCard(
            title: isFr ? "Effort & terrain" : "Effort & surface",
            headerIcon: { Image(systemName: "bolt.fill") }
        ) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    CadenceChip(isFr ? "Vue guidée" : "Guided view", theme: .yellowVest, isSelected: viewModel.effortGuidedMode) {
                        viewModel.effortGuidedMode = true
                    }
                    CadenceChip(isFr ? "Vue détaillée" : "Detailed view", theme: .sky, isSelected: !viewModel.effortGuidedMode) {
                        viewModel.effortGuidedMode = false
                    }
                }

                if viewModel.effortGuidedMode {
                    CadenceInsightText(
                        headline: isFr
                            ? "Allure régulière (\(physics.powerZone)) · \(physics.movingTimeFormatted)"
                            : "Steady pace (\(physics.powerZone)) · \(physics.movingTimeFormatted)",
                        detail: physics.goStatusReason
                    )
                } else {
                    HStack(spacing: 10) {
                        MetricPillView(
                            label: isFr ? "Puissance" : "Power",
                            value: "\(Int(physics.legWatts.rounded()))",
                            unit: "W",
                            subValue: "\(String(format: "%.1f", physics.wattsPerKg)) W/kg · \(physics.powerZone)",
                            variant: .volt
                        )
                        MetricPillView(
                            label: isFr ? "Énergie" : "Work",
                            value: "\(Int(physics.totalWorkKj.rounded()))",
                            unit: "kJ",
                            subValue: "\(Int(physics.totalKcalBurn.rounded())) kcal",
                            variant: .zinc
                        )
                    }
                }

                SurfaceProfileBarView(
                    breakdown: viewModel.surfaceBreakdown,
                    lang: viewModel.lang,
                    activeSegmentId: viewModel.selectedSurfaceSegmentId,
                    onSelectSegment: { seg in
                        viewModel.selectedSurfaceSegmentId = seg?.id
                    }
                )

                if !viewModel.detectedClimbs.isEmpty {
                    LaneDivider()
                    Text(isFr ? "CÔTES DÉTECTÉES" : "DETECTED CLIMBS")
                        .cadenceFont(.eyebrow)
                        .foregroundStyle(CadenceColors.inkMuted)
                    ForEach(viewModel.detectedClimbs, id: \.index) { climb in
                        HStack {
                            CadenceBadge(climb.category.rawValue, theme: .amber, size: .sm)
                            Text(climb.name)
                                .cadenceFont(.sectionHeading)
                                .foregroundStyle(CadenceColors.ink)
                            Spacer()
                            Text("\(climb.elevationGainM) m · \(String(format: "%.1f%%", climb.avgGradePct))")
                                .cadenceFont(.caption, voice: .rounded)
                                .foregroundStyle(CadenceColors.inkSecondary)
                        }
                    }
                }
            }
        }
    }
}
