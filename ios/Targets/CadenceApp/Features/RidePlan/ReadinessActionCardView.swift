import SwiftUI
import CadenceCore
import CadenceServices
import CadenceDesignSystem

public struct ReadinessActionAppliedInfo: Equatable, Sendable {
    public var summary: String
    public var previousTrip: TripProfile?
    public var previousBikeId: String?
    public var jumpTab: RidePlanTab?
    public var jumpLabel: String?

    public init(
        summary: String,
        previousTrip: TripProfile? = nil,
        previousBikeId: String? = nil,
        jumpTab: RidePlanTab? = nil,
        jumpLabel: String? = nil
    ) {
        self.summary = summary
        self.previousTrip = previousTrip
        self.previousBikeId = previousBikeId
        self.jumpTab = jumpTab
        self.jumpLabel = jumpLabel
    }
}

public struct ReadinessActionCardView: View {
    let action: String
    @Bindable var viewModel: RidePlanViewModel
    let brief: RideBriefData
    let onOpenSpecs: () -> Void
    let onOpenConfigurator: () -> Void
    let onJumpToTab: (RidePlanTab) -> Void
    let onApplied: (ReadinessActionAppliedInfo) -> Void
    let onClose: () -> Void

    private enum EffortLoadTab: String {
        case stop
        case shorten
    }

    @State private var effortTab: EffortLoadTab = .stop
    @State private var stopMinutes: Int = 45
    @State private var stopLabel: String = ""
    @State private var targetDistKm: Double = 30
    @State private var targetFtpRatio: Double = 0.70
    @State private var shiftDeltaMin: Int = 60
    @State private var isRefreshingWeather: Bool = false

    private var isFr: Bool { viewModel.lang == .fr }
    private var trip: TripProfile { viewModel.trip }
    private var physics: PhysicsCalculationResult { viewModel.physics }
    private var timeline: ReverseTimelineCalculation { viewModel.timeline }
    private var riderSpecs: RiderBikeSpecs { viewModel.riderSpecs }
    private var currentScore: Int { brief.readiness.score }

    private var recoveryRule: StationaryRecoveryRule {
        StationaryRecoveryEngine.getStationaryRecoveryRuleForTrip(
            trip,
            overrideRolloutHHMM: timeline.hardDepartureTime
        )
    }

    private var existingStopMin: Int {
        max(0, Int((trip.ruleSettings?.plannedLongStopMin ?? 0).rounded()))
    }

    private var currentDistKm: Double {
        max(2.0, ((trip.route.distanceKm > 0 ? trip.route.distanceKm : 30.0) * 10.0).rounded() / 10.0)
    }

    private var ftpWatts: Double {
        riderSpecs.ftpWatts > 0 ? riderSpecs.ftpWatts : (physics.ftpWatts > 0 ? physics.ftpWatts : 210.0)
    }

    public init(
        action: String,
        viewModel: RidePlanViewModel,
        brief: RideBriefData,
        onOpenSpecs: @escaping () -> Void,
        onOpenConfigurator: @escaping () -> Void,
        onJumpToTab: @escaping (RidePlanTab) -> Void,
        onApplied: @escaping (ReadinessActionAppliedInfo) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.action = action
        self.viewModel = viewModel
        self.brief = brief
        self.onOpenSpecs = onOpenSpecs
        self.onOpenConfigurator = onOpenConfigurator
        self.onJumpToTab = onJumpToTab
        self.onApplied = onApplied
        self.onClose = onClose
    }

    public var body: some View {
        let meta = headerMeta(for: action)

        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack(alignment: .top, spacing: 10) {
                CadenceKeylineIcon(meta.icon, size: 16)
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .frame(width: 32, height: 32)
                    .background(CadenceColors.volt)
                    .clipShape(Circle())
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 3) {
                    Text(meta.title)
                        .font(CadenceFonts.font(size: 15, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(meta.subtitle)
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    onClose()
                } label: {
                    CadenceKeylineIcon(.x, size: 15)
                        .foregroundStyle(CadenceColors.inkMuted)
                        .frame(width: 32, height: 32)
                        .background(CadenceColors.card)
                        .clipShape(Circle())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .accessibilityLabel(isFr ? "Fermer les suggestions" : "Close guidance")
            }

            // Action-specific interactive body
            switch action {
            case "effort-load":
                effortLoadSection
            case "effort-pace":
                effortPaceSection
            case "checklist":
                checklistSection
            case "weather-window", "daylight-window":
                timeWindowSection
            case "bike-terrain":
                bikeTerrainSection
            case "route-stops":
                routeStopsSection
            default:
                EmptyView()
            }
        }
        .padding(14)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(CadenceColors.ink.opacity(0.08), lineWidth: 1)
        )
        .onAppear {
            syncDefaults()
        }
        .onChange(of: action) { _, _ in
            syncDefaults()
        }
        .onChange(of: trip.id) { _, _ in
            syncDefaults()
        }
        .onChange(of: trip.route.distanceKm) { _, _ in
            targetDistKm = max(2.0, ((currentDistKm * 0.75) * 10.0).rounded() / 10.0)
        }
    }

    // MARK: - 1. Effort Load (Plan Long Stop vs Shorten Route)

    @ViewBuilder
    private var effortLoadSection: some View {
        let rule = recoveryRule
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        VStack(alignment: .leading, spacing: 12) {
            // Mode selector pills
            ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    withAnimation(CadenceMotion.snappySpring) {
                        effortTab = .stop
                    }
                } label: {
                    HStack(spacing: 6) {
                        CadenceKeylineIcon(.coffee, size: 14)
                        Text(
                            rule.isRestricted
                                ? (isFr ? "Arrêt express (5 min max)" : "Quick stop (5 min max)")
                                : (isFr ? "Planifier une pause longue" : "Plan a long stop")
                        )
                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(effortTab == .stop ? CadenceColors.card : CadenceColors.inkSecondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(effortTab == .stop ? CadenceColors.ink : CadenceColors.card)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    withAnimation(CadenceMotion.snappySpring) {
                        effortTab = .shorten
                    }
                } label: {
                    HStack(spacing: 6) {
                        CadenceKeylineIcon(.route, size: 14)
                        Text(isFr ? "Raccourcir la distance" : "Shorten the route")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(effortTab == .shorten ? CadenceColors.card : CadenceColors.inkSecondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(effortTab == .shorten ? CadenceColors.ink : CadenceColors.card)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }

            if effortTab == .stop {
                let candidate = buildLongStopTrip(trip, minutes: stopMinutes, label: stopLabel)
                let preview = evaluateCandidate(candidate, specs: riderSpecs, applySectorPhysics: true)

                VStack(alignment: .leading, spacing: 12) {
                    if rule.isRestricted {
                        Text(
                            isFr
                                ? "Départ hivernal avant l’aube (\(rule.rolloutHHMM), aube \(rule.civilDawnHHMM)) : les pauses sont limitées à 5 min max pour éviter la chute de température corporelle, et les pauses déjeuner (30 min+) sont désactivées."
                                : "Pre-dawn winter start (\(rule.rolloutHHMM), dawn \(rule.civilDawnHHMM)): mid-ride rest stops are capped at 5 min max to prevent core temperature drop, and 30-min+ lunch breaks are disabled."
                        )
                        .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.beaconAmber)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CadenceColors.beaconAmber.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(CadenceColors.beaconAmber.opacity(0.3), lineWidth: 1)
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(isFr ? "Durée de la pause à mi-parcours" : "Mid-ride stop duration")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkSecondary)

                        ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                            if rule.isRestricted {
                                let maxMin = StationaryRecoveryEngine.preDawnWinterMaxRestMin
                                let selected = stopMinutes == maxMin
                                Button {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    stopMinutes = maxMin
                                } label: {
                                    Text("\(maxMin) min max")
                                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                        .foregroundStyle(selected ? CadenceColors.hex("#111111") : CadenceColors.inkSecondary)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(selected ? CadenceColors.volt : CadenceColors.pod)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule().strokeBorder(
                                                selected ? yellowVest.selectedRing.opacity(0.85) : Color.clear,
                                                lineWidth: 1.5
                                            )
                                        )
                                }
                                .buttonStyle(CadencePressScaleButtonStyle())
                            }

                            ForEach([30, 45, 60], id: \.self) { min in
                                let selected = !rule.isRestricted && stopMinutes == min
                                Button {
                                    guard !rule.isRestricted else { return }
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    stopMinutes = min
                                } label: {
                                    Text("\(min) min")
                                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                        .strikethrough(rule.isRestricted)
                                        .foregroundStyle(
                                            rule.isRestricted
                                                ? CadenceColors.inkMuted.opacity(0.55)
                                                : (selected ? CadenceColors.hex("#111111") : CadenceColors.inkSecondary)
                                        )
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(selected ? CadenceColors.volt : CadenceColors.pod)
                                        .clipShape(Capsule())
                                        .overlay(
                                            Capsule().strokeBorder(
                                                selected ? yellowVest.selectedRing.opacity(0.85) : Color.clear,
                                                lineWidth: 1.5
                                            )
                                        )
                                }
                                .disabled(rule.isRestricted)
                                .buttonStyle(CadencePressScaleButtonStyle())
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(isFr ? "Libellé sur la timeline" : "Timeline stop label")
                            .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkSecondary)

                        TextField(
                            isFr ? "Ex. Pause déjeuner & récup" : "e.g. Mid-ride lunch & recovery",
                            text: $stopLabel
                        )
                        .font(CadenceFonts.font(size: 13, weight: .medium, voice: .sharp, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }

                    LaneDivider()

                    // Live cascade summary
                    VStack(alignment: .leading, spacing: 8) {
                        ScoreDeltaPill(
                            currentScore: currentScore,
                            nextScore: preview.readiness.score,
                            nextLevel: preview.readiness.level,
                            isFr: isFr
                        )
                        Text(
                            "\(isFr ? "Départ" : "Leave") \(preview.timeline.hardDepartureTime) → \(isFr ? "Fin" : "Finish") \(preview.timeline.gateArrivalTime) · \(preview.brief.totalDurationFormatted)"
                        )
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption, tabular: true))
                        .foregroundStyle(CadenceColors.inkMuted)
                    }

                    ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        if existingStopMin > 0 {
                            Button {
                                Task { @MainActor in CadenceHaptics.impact(.light) }
                                let previous = trip
                                let cleaned = buildLongStopTrip(trip, minutes: 0, label: "")
                                viewModel.applyUpdatedTrip(cleaned, refreshSectorForecast: false)
                                onApplied(ReadinessActionAppliedInfo(
                                    summary: isFr
                                        ? "Pause longue retirée du plan de route"
                                        : "Removed planned long stop from ride plan",
                                    previousTrip: previous
                                ))
                            } label: {
                                HStack(spacing: 6) {
                                    CadenceKeylineIcon(.bin, size: 13)
                                    Text(isFr ? "Retirer la pause" : "Remove stop")
                                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                        .lineLimit(1)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(CadenceColors.inkSecondary)
                                .padding(.horizontal, 13)
                                .frame(minHeight: 38)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                        }

                        voltApplyButton(
                            icon: .coffee,
                            label: existingStopMin > 0
                                ? (isFr ? "Mettre à jour (\(stopMinutes) min)" : "Update stop (\(stopMinutes) min)")
                                : (isFr ? "Ajouter la pause (\(stopMinutes) min)" : "Add \(stopMinutes) min stop")
                        ) {
                            let previous = trip
                            viewModel.applyUpdatedTrip(candidate, refreshSectorForecast: false)
                            onApplied(ReadinessActionAppliedInfo(
                                summary: isFr
                                    ? "Pause de \(stopMinutes) min ajoutée — horaires, arrivée (\(preview.timeline.gateArrivalTime)) et score mis à jour"
                                    : "Added \(stopMinutes) min stop — timeline, finish (\(preview.timeline.gateArrivalTime)) & readiness updated",
                                previousTrip: previous,
                                jumpTab: .schedule,
                                jumpLabel: isFr ? "Voir la timeline" : "View schedule"
                            ))
                        }
                    }
                }
                .padding(14)
                .background(CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                let candidate = buildShortenedTrip(trip, targetDistanceKm: targetDistKm, isFr: isFr)
                let preview = evaluateCandidate(candidate, specs: riderSpecs, applySectorPhysics: false)
                let minKm = max(2.0, (currentDistKm * 0.35).rounded())
                let maxKm = max(minKm + 1.0, max(5.0, currentDistKm.rounded()))

                VStack(alignment: .leading, spacing: 12) {
                    Text(isFr ? "Nouvelle distance cible" : "Target route distance")
                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(CadenceColors.inkSecondary)

                    ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        ForEach([(0.85, "−15%"), (0.75, "−25%"), (0.65, "−35%")], id: \.1) { pct, pctLabel in
                            let km = max(2.0, ((currentDistKm * pct) * 10.0).rounded() / 10.0)
                            let active = abs(targetDistKm - km) < 0.25
                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                targetDistKm = km
                            } label: {
                                Text("\(pctLabel) (\(formatKm(km)) km)")
                                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                    .foregroundStyle(active ? CadenceColors.hex("#111111") : CadenceColors.inkSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(active ? CadenceColors.volt : CadenceColors.pod)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule().strokeBorder(
                                            active ? yellowVest.selectedRing.opacity(0.85) : Color.clear,
                                            lineWidth: 1.5
                                        )
                                    )
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                        }
                    }

                    HStack(spacing: 12) {
                        PelotonSlider(
                            value: $targetDistKm,
                            in: minKm...maxKm,
                            step: 1.0,
                            accentColor: CadenceColors.volt,
                            label: isFr ? "Distance cible en km" : "Target distance in km",
                            valueFormatter: { "\(Int($0.rounded())) km" }
                        )
                        Text("\(formatKm(targetDistKm)) km")
                            .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                            .foregroundStyle(CadenceColors.ink)
                            .frame(minWidth: 64, alignment: .trailing)
                    }

                    LaneDivider()

                    VStack(alignment: .leading, spacing: 8) {
                        ScoreDeltaPill(
                            currentScore: currentScore,
                            nextScore: preview.readiness.score,
                            nextLevel: preview.readiness.level,
                            isFr: isFr
                        )
                        Text(
                            "\(formatKm(currentDistKm)) km → \(formatKm(targetDistKm)) km · \(preview.physics.movingTimeFormatted)"
                        )
                        .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption, tabular: true))
                        .foregroundStyle(CadenceColors.inkMuted)
                    }

                    ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            onOpenConfigurator()
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(.slidersHorizontal, size: 13)
                                Text(isFr ? "Modifier le tracé" : "Edit in Trip Setup")
                                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 38)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        voltApplyButton(
                            icon: .route,
                            label: isFr
                                ? "Passer à \(formatKm(targetDistKm)) km"
                                : "Set route to \(formatKm(targetDistKm)) km"
                        ) {
                            let previous = trip
                            viewModel.applyUpdatedTrip(candidate, refreshSectorForecast: true)
                            onApplied(ReadinessActionAppliedInfo(
                                summary: isFr
                                    ? "Distance ajustée à \(formatKm(targetDistKm)) km — temps de selle (\(preview.physics.movingTimeFormatted)), ravito et score mis à jour"
                                    : "Route adjusted to \(formatKm(targetDistKm)) km — saddle time (\(preview.physics.movingTimeFormatted)), fueling & readiness updated",
                                previousTrip: previous,
                                jumpTab: .schedule,
                                jumpLabel: isFr ? "Voir le planning" : "View schedule"
                            ))
                        }
                    }
                }
                .padding(14)
                .background(CadenceColors.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: - 2. Effort Pace (Dial Back by One Zone)

    @ViewBuilder
    private var effortPaceSection: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let targetWatts = max(85.0, (ftpWatts * targetFtpRatio).rounded())
        let candidate = buildEffortPaceTrip(trip, targetWatts: targetWatts)
        let preview = evaluateCandidate(candidate, specs: riderSpecs, applySectorPhysics: false)

        let options: [(Double, String)] = [
            (0.65, isFr ? "Endurance cool (Z2 · 65% FTP)" : "Easy endurance (Z2 · 65% FTP)"),
            (0.72, isFr ? "Endurance active (Z2 · 72% FTP)" : "Steady endurance (Z2 · 72% FTP)"),
            (0.80, isFr ? "Tempo maîtrisé (Z3 · 80% FTP)" : "Controlled tempo (Z3 · 80% FTP)"),
        ]

        VStack(alignment: .leading, spacing: 12) {
            ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(options, id: \.0) { ratio, label in
                    let selected = abs(targetFtpRatio - ratio) < 0.01
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        targetFtpRatio = ratio
                    } label: {
                        Text(label)
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(selected ? CadenceColors.hex("#111111") : CadenceColors.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(selected ? CadenceColors.volt : CadenceColors.pod)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().strokeBorder(
                                    selected ? yellowVest.selectedRing.opacity(0.85) : Color.clear,
                                    lineWidth: 1.5
                                )
                            )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }

            LaneDivider()

            VStack(alignment: .leading, spacing: 8) {
                ScoreDeltaPill(
                    currentScore: currentScore,
                    nextScore: preview.readiness.score,
                    nextLevel: preview.readiness.level,
                    isFr: isFr
                )
                Text(
                    "\(Int(physics.legWatts.rounded())) W (\(physics.powerZone)) → \(Int(targetWatts)) W (\(preview.physics.powerZone)) · \(String(format: "%.1f", preview.physics.effectiveSpeedKmH)) km/h · \(preview.physics.movingTimeFormatted)"
                )
                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption, tabular: true))
                .foregroundStyle(CadenceColors.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            }

            voltApplyButton(
                icon: .gauge,
                label: isFr ? "Appliquer cette allure" : "Apply steadier pace"
            ) {
                let previous = trip
                viewModel.applyUpdatedTrip(candidate, refreshSectorForecast: true)
                onApplied(ReadinessActionAppliedInfo(
                    summary: isFr
                        ? "Allure réglée en effort régulier (\(preview.physics.powerZone) · \(Int(targetWatts)) W) — horaires et score mis à jour"
                        : "Switched to steady effort (\(preview.physics.powerZone) · \(Int(targetWatts)) W) — timeline & readiness updated",
                    previousTrip: previous,
                    jumpTab: .weather,
                    jumpLabel: isFr ? "Voir l’effort" : "View effort"
                ))
            }
        }
        .padding(14)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 3. Checklist (Inline Ticking)

    @ViewBuilder
    private var checklistSection: some View {
        let state = viewModel.checklistState
        let items = state.items
        let unchecked = items
            .filter { !$0.checked }
            .sorted { ($0.critical ? 1 : 0) > ($1.critical ? 1 : 0) }
        let checkedCount = items.count - unchecked.count

        VStack(alignment: .leading, spacing: 12) {
            if unchecked.isEmpty {
                HStack(spacing: 8) {
                    CadenceKeylineIcon(.circleCheck, size: 16)
                        .foregroundStyle(CadenceColors.beaconGreen)
                    Text(isFr ? "Tous les éléments sont cochés !" : "Every item is checked off!")
                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.beaconGreen)
                }
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(unchecked.prefix(6)), id: \.id) { item in
                        HStack(spacing: 8) {
                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                withAnimation(CadenceMotion.snappySpring) {
                                    viewModel.toggleChecklistItem(item.id)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Circle()
                                        .strokeBorder(CadenceColors.ink.opacity(0.28), lineWidth: 1.8)
                                        .frame(width: 20, height: 20)

                                    Text(item.label)
                                        .font(CadenceFonts.font(size: 12.5, weight: .medium, voice: .sharp, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                    if item.critical {
                                        Text(isFr ? "Essentiel" : "Essential")
                                            .font(CadenceFonts.font(size: 10.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                            .foregroundStyle(CadenceColors.beaconAmber)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(CadenceColors.beaconAmber.opacity(0.14))
                                            .clipShape(Capsule())
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())

                            Menu {
                                if (item.isCustom ?? false) || (item.isShoppingItem ?? false) || item.id.hasPrefix("shop-") {
                                    Button(role: .destructive) {
                                        Task { @MainActor in CadenceHaptics.impact(.light) }
                                        withAnimation(CadenceMotion.snappySpring) {
                                            viewModel.removeCustomChecklistItem(item)
                                        }
                                    } label: {
                                        Label(isFr ? "Supprimer l’élément" : "Remove item", systemImage: "trash")
                                    }
                                } else {
                                    Button {
                                        Task { @MainActor in CadenceHaptics.impact(.light) }
                                        withAnimation(CadenceMotion.snappySpring) {
                                            viewModel.skipChecklistItemForTrip(item.id)
                                        }
                                    } label: {
                                        Label(isFr ? "Ignorer pour cette sortie" : "Skip for this ride", systemImage: "eye.slash")
                                    }

                                    Button {
                                        Task { @MainActor in CadenceHaptics.impact(.light) }
                                        withAnimation(CadenceMotion.snappySpring) {
                                            viewModel.markChecklistItemUnowned(item.id)
                                        }
                                    } label: {
                                        Label(isFr ? "Je n’ai pas cet équipement" : "I don't own this", systemImage: "trash")
                                    }
                                }
                            } label: {
                                CadenceKeylineIcon(.moreHorizontal, size: 15)
                                    .foregroundStyle(CadenceColors.inkMuted)
                                    .frame(width: 28, height: 28)
                                    .contentShape(Rectangle())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }

            if !state.safetyNotes.isEmpty {
                VStack(spacing: 6) {
                    ForEach(state.safetyNotes) { note in
                        HStack(alignment: .top, spacing: 8) {
                            CadenceKeylineIcon(.triangleAlert, size: 13)
                                .foregroundStyle(CadenceColors.beaconAmber)
                                .padding(.top, 1)
                            Text(note.message)
                                .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                                .foregroundStyle(CadenceColors.beaconAmber)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(10)
                        .background(CadenceColors.beaconAmber.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(CadenceColors.beaconAmber.opacity(0.28), lineWidth: 1)
                        )
                    }
                }
            }

            LaneDivider()

            HStack(spacing: 10) {
                Text(
                    unchecked.count > 6
                        ? (isFr ? "+\(unchecked.count - 6) autres éléments dans la check-list" : "+\(unchecked.count - 6) more items in full checklist")
                        : (isFr ? "\(checkedCount) sur \(items.count) cochés" : "\(checkedCount) of \(items.count) checked")
                )
                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption, tabular: true))
                .foregroundStyle(CadenceColors.inkMuted)
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    onClose()
                    onJumpToTab(.schedule)
                } label: {
                    HStack(spacing: 5) {
                        Text(isFr ? "Toute la check-list" : "Full checklist")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .lineLimit(1)
                        CadenceKeylineIcon(.arrowRight, size: 12)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        }
        .padding(14)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 4 & 6. Weather Window / Daylight Window

    @ViewBuilder
    private var timeWindowSection: some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let candidate = buildShiftedTimeTrip(trip, deltaMinutes: shiftDeltaMin, currentTimeline: timeline)
        let preview = evaluateCandidate(candidate, specs: riderSpecs, applySectorPhysics: false)
        let vis = SolarVisibilityEngine.calculateRideVisibility(
            trip: candidate,
            customDate: activeStageDepartureDate(for: candidate),
            customRolloutTime: preview.timeline.hardDepartureTime,
            effectiveSpeedOverrideKmH: preview.physics.effectiveSpeedKmH
        )
        let activeChips = trip.customChips ?? []
        let deltas = [-120, -60, -30, 30, 60, 120]

        VStack(alignment: .leading, spacing: 12) {
            ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(deltas, id: \.self) { delta in
                    let selected = shiftDeltaMin == delta
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        shiftDeltaMin = delta
                    } label: {
                        Text(formatDeltaLabel(delta))
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(selected ? CadenceColors.hex("#111111") : CadenceColors.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(selected ? CadenceColors.volt : CadenceColors.pod)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().strokeBorder(
                                    selected ? yellowVest.selectedRing.opacity(0.85) : Color.clear,
                                    lineWidth: 1.5
                                )
                            )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }

            LaneDivider()

            VStack(alignment: .leading, spacing: 8) {
                if action == "daylight-window" {
                    ScoreDeltaPill(
                        currentScore: currentScore,
                        nextScore: preview.readiness.score,
                        nextLevel: preview.readiness.level,
                        isFr: isFr
                    )
                }

                (Text("\(isFr ? "Départ" : "Leave") \(timeline.hardDepartureTime) → ")
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption, tabular: true))
                    .foregroundStyle(CadenceColors.inkMuted)
                 + Text(preview.timeline.hardDepartureTime)
                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                    .foregroundStyle(CadenceColors.ink)
                 + Text(
                    action == "daylight-window"
                        ? " · \(vis.daylightPercent)% \(isFr ? "de jour" : "daylight")"
                        : ""
                 )
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption, tabular: true))
                    .foregroundStyle(CadenceColors.inkMuted))
            }

            ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                if action == "weather-window" && !activeChips.contains("bad-weather-prep") {
                    Button {
                        Task { @MainActor in CadenceHaptics.impact(.light) }
                        applyPrepChip("bad-weather-prep")
                    } label: {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(.cloudRain, size: 13)
                            Text(isFr ? "Ajouter kit pluie" : "Add rain prep")
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 38)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                if action == "daylight-window" && !activeChips.contains("night-ride") {
                    Button {
                        Task { @MainActor in CadenceHaptics.impact(.light) }
                        applyPrepChip("night-ride")
                    } label: {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(.moon, size: 13)
                            Text(isFr ? "Activer prépa nuit" : "Add night-ride prep")
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .lineLimit(1)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 13)
                        .frame(minHeight: 38)
                        .background(CadenceColors.pod)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }

                Button {
                    Task { @MainActor in
                        CadenceHaptics.impact(.light)
                        await applyTimeShift(candidate: candidate, shiftedRolloutHHMM: preview.timeline.hardDepartureTime)
                    }
                } label: {
                    HStack(spacing: 6) {
                        if isRefreshingWeather {
                            ProgressView()
                                .controlSize(.small)
                                .tint(CadenceColors.hex("#111111"))
                        } else {
                            CadenceKeylineIcon(.clock, size: 13)
                        }
                        Text(
                            isFr
                                ? "Décaler à \(preview.timeline.hardDepartureTime)"
                                : "Shift to \(preview.timeline.hardDepartureTime)"
                        )
                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                        .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .padding(.horizontal, 15)
                    .frame(minHeight: 38)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().strokeBorder(yellowVest.selectedRing.opacity(0.85), lineWidth: 1.5)
                    )
                }
                .disabled(isRefreshingWeather)
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        }
        .padding(14)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 5. Bike & Terrain

    @ViewBuilder
    private var bikeTerrainSection: some View {
        let bikes = riderSpecs.bikes

        VStack(alignment: .leading, spacing: 12) {
            if bikes.count > 1 {
                VStack(spacing: 8) {
                    ForEach(bikes, id: \.id) { bike in
                        let isActive = bike.id == riderSpecs.activeBikeId
                        let eval = evaluateBikeOption(bike)
                        let diff = eval.score - currentScore

                        Button {
                            guard !isActive else { return }
                            Task { @MainActor in CadenceHaptics.impact(.light) }
                            let previousBikeId = riderSpecs.activeBikeId
                            let previousTrip = trip
                            viewModel.selectActiveBike(bike.id)
                            onApplied(ReadinessActionAppliedInfo(
                                summary: isFr
                                    ? "Vélo changé pour \(bike.name) — pression, physique et score mis à jour"
                                    : "Switched bike to \(bike.name) — pressure, physics & readiness updated",
                                previousTrip: previousTrip,
                                previousBikeId: previousBikeId
                            ))
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Text(bike.name)
                                        .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                        .foregroundStyle(CadenceColors.ink)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(levelColor(eval.level))
                                            .frame(width: 7, height: 7)
                                        Text("\(eval.score)")
                                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                                            .foregroundStyle(CadenceColors.ink)
                                        if !isActive && diff > 0 {
                                            Text("+\(diff)")
                                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                                .foregroundStyle(CadenceColors.beaconGreen)
                                        }
                                    }
                                }

                                let tireMm = Int(BikeSpecsCatalog.resolveBikeTireWidthMm(bike).rounded())
                                let setupStr = bike.isTubeless ? "TL" : (isFr ? "chambre" : "tubes")
                                let activeSuffix = isActive ? (isFr ? " · Actuel" : " · Active") : ""
                                Text("\(tireMm) mm \(setupStr) · Terrain \(eval.terrainScore)/100\(activeSuffix)")
                                    .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption2, tabular: true))
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(
                                        isActive ? CadenceColors.ink.opacity(0.18) : Color.clear,
                                        lineWidth: 1.5
                                    )
                            )
                            .opacity(isActive ? 0.78 : 1.0)
                        }
                        .disabled(isActive)
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            } else {
                Text(
                    isFr
                        ? "Ajustez la largeur de pneus ou ajoutez un deuxième vélo dans vos réglages vélo."
                        : "Update tyre width / tubeless setup or add another bike in your bike specs."
                )
                .font(CadenceFonts.font(size: 12.5, weight: .medium, voice: .sharp, relativeTo: .caption))
                .foregroundStyle(CadenceColors.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            LaneDivider()

            HStack {
                Spacer(minLength: 0)
                voltApplyButton(
                    icon: .bike,
                    label: isFr ? "Réglages vélo & pneus" : "Edit bike & tyres"
                ) {
                    onClose()
                    onOpenSpecs()
                }
            }
        }
        .padding(14)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - 7. Route & Stops

    @ViewBuilder
    private var routeStopsSection: some View {
        let problem = brief.firstProblem
        let alreadyPinned: Bool = {
            guard let alt = problem.alternativeStop else { return false }
            return (trip.pinnedAmenities ?? []).contains(where: { $0.id == alt.id })
        }()

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(problem.headline)
                    .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                    .fixedSize(horizontal: false, vertical: true)

                Text(problem.detail)
                    .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LaneDivider()

            ReadinessPillFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    onClose()
                    onJumpToTab(.fuel)
                } label: {
                    HStack(spacing: 6) {
                        CadenceKeylineIcon(.mapPin, size: 13)
                        Text(isFr ? "Voir ravitos & arrêts" : "Inspect fuel & stops")
                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                            .lineLimit(1)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .foregroundStyle(CadenceColors.ink)
                    .padding(.horizontal, 13)
                    .frame(minHeight: 38)
                    .background(CadenceColors.pod)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())

                if let alt = problem.alternativeStop, !alreadyPinned {
                    voltApplyButton(
                        icon: .mapPin,
                        label: isFr ? "Épingler \(alt.name)" : "Pin \(alt.name)"
                    ) {
                        let previous = trip
                        var nextTrip = trip
                        var pinned = nextTrip.pinnedAmenities ?? []
                        var copy = alt
                        copy.isPinned = true
                        pinned.append(copy)
                        nextTrip.pinnedAmenities = pinned
                        nextTrip = mirrorStageUpdate(original: trip, updated: nextTrip)
                        viewModel.applyUpdatedTrip(nextTrip, refreshSectorForecast: false)
                        onApplied(ReadinessActionAppliedInfo(
                            summary: isFr
                                ? "\(alt.name) épinglé sur la trace (km \(formatKm(alt.routeKm))) — carte et timeline mises à jour"
                                : "Pinned \(alt.name) at km \(formatKm(alt.routeKm)) — map, timeline & brief updated",
                            previousTrip: previous,
                            jumpTab: .schedule,
                            jumpLabel: isFr ? "Voir la timeline" : "View schedule"
                        ))
                    }
                }
            }
        }
        .padding(14)
        .background(CadenceColors.card)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Shared UI Builders

    private func voltApplyButton(
        icon: CadenceIconName,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return Button {
            Task { @MainActor in CadenceHaptics.impact(.light) }
            action()
        } label: {
            HStack(spacing: 6) {
                CadenceKeylineIcon(icon, size: 13)
                Text(label)
                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(CadenceColors.hex("#111111"))
            .padding(.horizontal, 15)
            .frame(minHeight: 38)
            .background(CadenceColors.volt)
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(yellowVest.selectedRing.opacity(0.85), lineWidth: 1.5)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }

    private func headerMeta(for kind: String) -> (icon: CadenceIconName, title: String, subtitle: String) {
        switch kind {
        case "effort-load":
            return (
                .coffee,
                isFr ? "Alléger la charge de la sortie" : "Ease the overall ride load",
                isFr
                    ? "Planifie une pause longue ou ajuste la distance — horaires, arrivée, nutrition et score se mettent à jour partout."
                    : "Add a planned recovery stop or trim the distance — your timeline, finish time, nutrition windows, and readiness score update everywhere."
            )
        case "effort-pace":
            return (
                .gauge,
                isFr ? "Passer à une allure plus soutenable" : "Dial back the pace",
                isFr
                    ? "Passe en mode effort régulier une zone plus bas pour préserver tes jambes sur toute la distance."
                    : "Switch to steady effort one zone lower to keep the ride comfortable from start to finish."
            )
        case "checklist":
            return (
                .circleCheck,
                isFr ? "Finaliser les essentiels avant le départ" : "Finish essential pre-ride checks",
                isFr
                    ? "Coche les éléments restants ici — ta check-list et ton score de préparation se mettent à jour en direct."
                    : "Tick remaining items right here — your checklist and readiness score update live."
            )
        case "weather-window":
            return (
                .cloudRain,
                isFr ? "Ajuster le créneau météo" : "Adjust your weather window",
                isFr
                    ? "Décale l’horaire pour actualiser la météo heure par heure, ou ajoute le kit pluie à ta check-list et tes marges."
                    : "Shift your schedule to pull a fresh hourly forecast, or add wet-weather prep to your checklist and timeline."
            )
        case "bike-terrain":
            return (
                .bike,
                isFr ? "Adapter le vélo au terrain" : "Match your bike to the surface",
                isFr
                    ? "Choisis un vélo mieux adapté au revêtement de cette trace, ou ajuste tes pneus dans tes réglages."
                    : "Pick a bike better suited to this route’s surface, or adjust tyre width in your bike setup."
            )
        case "daylight-window":
            return (
                .sun,
                isFr ? "Gagner en visibilité de jour" : "Improve daylight visibility",
                isFr
                    ? "Décale le départ vers le jour ou active la préparation nuit (phares 800+ lm et marge de prudence)."
                    : "Shift your rollout toward daylight, or turn on night-ride prep (lights check and safety buffer)."
            )
        default:
            return (
                .mapPin,
                isFr ? "Régler le point signalé sur la trace" : "Resolve the flagged route stop",
                isFr
                    ? "Épingle une alternative ouverte ou consulte les ravitos pour vérifier l’eau et les horaires."
                    : "Pin an open alternative stop or inspect the corridor stops."
            )
        }
    }

    // MARK: - State Sync & Async Mutations

    private func syncDefaults() {
        let rule = recoveryRule
        let curStop = existingStopMin
        stopMinutes = rule.isRestricted
            ? StationaryRecoveryEngine.preDawnWinterMaxRestMin
            : (curStop > 0 ? curStop : 45)
        stopLabel = trip.ruleSettings?.plannedLongStopLabel
            ?? (rule.isRestricted
                ? (isFr ? "Arrêt express (5 min max)" : "Quick stop (5 min max)")
                : (isFr ? "Pause déjeuner & récupération" : "Mid-ride lunch & recovery"))
        effortTab = (rule.isRestricted || curStop >= 45) ? .shorten : .stop
        targetDistKm = max(2.0, ((currentDistKm * 0.75) * 10.0).rounded() / 10.0)
        targetFtpRatio = 0.70
        shiftDeltaMin = 60
    }

    private func applyPrepChip(_ chipId: String) {
        let previous = trip
        let updated = ArchetypeChipsEngine.applyChipToggle(trip: trip, chipId: chipId)
        let mirrored = mirrorStageUpdate(original: trip, updated: updated)
        viewModel.applyUpdatedTrip(mirrored, refreshSectorForecast: false)
        let summary: String
        if chipId == "bad-weather-prep" {
            summary = isFr
                ? "Kit pluie & marge chaussée humide ajoutés"
                : "Wet-weather gear & safety buffer added"
        } else {
            summary = isFr
                ? "Contrôle éclairage & marge nuit ajoutés"
                : "Night-ride lights check & buffer added"
        }
        onApplied(ReadinessActionAppliedInfo(
            summary: summary,
            previousTrip: previous,
            jumpTab: .schedule,
            jumpLabel: isFr ? "Voir la check-list" : "View checklist"
        ))
    }

    private func applyTimeShift(candidate: TripProfile, shiftedRolloutHHMM: String) async {
        guard !isRefreshingWeather else { return }
        isRefreshingWeather = true
        defer { isRefreshingWeather = false }

        let previous = trip
        var nextTrip = candidate

        let dateStr = activeStageDepartureDate(for: nextTrip) ?? ISO8601DateFormatter.string(
            from: Date(),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )

        if let live = await viewModel.fetchHourlyWeatherForShift(
            targetDate: dateStr,
            targetTimeHHMM: shiftedRolloutHHMM
        ) {
            nextTrip.weather = live.toWeatherCondition(
                precipitationRiskPercent: nextTrip.weather.precipitationRiskPercent
            )
            nextTrip.weather.source = live.source.rawValue
            nextTrip.physics.rho = live.airDensityRho
            nextTrip = mirrorStageUpdate(original: nextTrip, updated: nextTrip)
        }

        viewModel.applyUpdatedTrip(nextTrip, refreshSectorForecast: true)
        onApplied(ReadinessActionAppliedInfo(
            summary: isFr
                ? "Départ décalé à \(shiftedRolloutHHMM) — météo, luminosité et timeline actualisées"
                : "Shifted rollout to \(shiftedRolloutHHMM) — weather, daylight & timeline refreshed",
            previousTrip: previous,
            jumpTab: action == "weather-window" ? .weather : .schedule,
            jumpLabel: action == "weather-window"
                ? (isFr ? "Voir la météo" : "View weather")
                : (isFr ? "Voir la timeline" : "View schedule")
        ))
    }

    // MARK: - Candidate Trip Builders & Live Evaluator

    private struct CandidateEvaluation {
        let physics: PhysicsCalculationResult
        let timeline: ReverseTimelineCalculation
        let brief: RideBriefData
        let readiness: RideReadinessResult
    }

    private func evaluateCandidate(
        _ candidateTrip: TripProfile,
        specs: RiderBikeSpecs,
        applySectorPhysics: Bool,
        overrideSurface: SurfaceBreakdown? = nil
    ) -> CandidateEvaluation {
        var enriched = candidateTrip
        let surface = overrideSurface ?? viewModel.surfaceBreakdown
        enriched.route.surfaceBreakdown = surface
        if overrideSurface != nil {
            enriched.route.terrainSummary?.surfaceBreakdown = surface
        }

        let checkedIds = Set(enriched.checklist.filter(\.checked).map(\.id))
        var effectiveChecklist = RideReadinessEngine.buildEffectiveChecklist(
            enriched,
            riderSpecs: specs,
            lang: viewModel.lang
        )
        for idx in effectiveChecklist.indices where checkedIds.contains(effectiveChecklist[idx].id) {
            effectiveChecklist[idx].checked = true
        }
        enriched.checklist = effectiveChecklist

        let basePhys = PhysicsEngine.calculatePhysics(
            physics: enriched.physics,
            route: enriched.route,
            weather: enriched.weather,
            lang: viewModel.lang,
            ftpOverride: specs.ftpWatts,
            riderSpecs: specs
        )
        let phys: PhysicsCalculationResult
        if applySectorPhysics && viewModel.hasFreshSectorConditions {
            phys = RouteConditionsEngine.applySectorConditionsEstimate(
                base: basePhys,
                summary: viewModel.sectorForecast?.conditionsSummary
            )
        } else {
            phys = basePhys
        }

        let extraBuf = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: enriched).rounded())
        let depDate = activeStageDepartureDate(for: enriched)
        let tl = TimelineEngine.calculateReverseTimeline(
            route: enriched.route,
            office: enriched.office,
            weather: enriched.weather,
            tripTag: enriched.tag,
            destinationName: enriched.route.destination ?? "",
            lang: viewModel.lang,
            extraBufferMinutes: extraBuf,
            customChips: enriched.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: phys.effectiveSpeedKmH,
                calmSpeedKmH: phys.calmSpeedKmH,
                arriveAtMode: enriched.arriveAtMode,
                departureTime: enriched.departureTime,
                movingTimeSeconds: phys.movingTimeSeconds,
                logistics: enriched.ruleSettings,
                pinnedAmenities: enriched.pinnedAmenities,
                departureDate: depDate,
                isMultiDayTour: (enriched.stages?.count ?? 0) > 1
            ),
            riderSpecs: specs
        )

        let candidateBrief = RideBriefEngine.buildRideBrief(
            trip: enriched,
            physics: phys,
            timeline: tl,
            riderSpecs: specs,
            sectorForecast: viewModel.sectorForecast,
            amenities: viewModel.combinedAmenities,
            hasWaterScan: !viewModel.resupplyAmenities.isEmpty,
            lang: viewModel.lang
        )

        return CandidateEvaluation(
            physics: phys,
            timeline: tl,
            brief: candidateBrief,
            readiness: candidateBrief.readiness
        )
    }

    private func evaluateBikeOption(_ bike: BikeSpec) -> (score: Int, level: ReadinessLevel, terrainScore: Int) {
        var altSpecs = riderSpecs
        altSpecs.activeBikeId = bike.id

        var altTrip = trip
        altTrip.physics.bikeWeightKg = bike.weightKg
        altTrip.physics.crr = bike.crr
        altTrip.physics.cda = bike.cda

        let altSurface = SurfaceProfileEngine.computeSurfaceBreakdown(
            origin: altTrip.route.origin,
            destination: altTrip.route.destination,
            gpxFileName: altTrip.route.gpxFileName,
            distanceKm: altTrip.route.distanceKm,
            elevationGainM: altTrip.route.elevationGainM,
            elevationProfile: altTrip.route.elevationProfile,
            coordinates: altTrip.route.coordinates,
            waypoints: altTrip.route.waypoints,
            crr: bike.crr,
            tireWidthMm: bike.tireWidthMm,
            isTubeless: bike.isTubeless,
            riderWeightKg: altSpecs.riderWeightKg,
            bikeWeightKg: bike.weightKg,
            luggageWeightKg: altTrip.physics.luggageWeightKg ?? altTrip.physics.gearWeightKg,
            customChips: altTrip.customChips ?? [],
            riderSpecs: altSpecs
        )

        let res = evaluateCandidate(
            altTrip,
            specs: altSpecs,
            applySectorPhysics: false,
            overrideSurface: altSurface
        )
        let terrainScore = res.readiness.factors.first(where: { $0.id == "terrain" })?.score ?? 100
        return (res.readiness.score, res.readiness.level, terrainScore)
    }

    private func mirrorStageUpdate(original: TripProfile, updated: TripProfile) -> TripProfile {
        guard let stages = original.stages, !stages.isEmpty else { return updated }
        let idx = max(0, min(original.activeStageIndex ?? 0, stages.count - 1))
        var copy = updated
        var nextStages = stages
        var st = nextStages[idx]
        st.route = updated.route
        st.office = updated.office
        st.weather = updated.weather
        if let dep = updated.departureTime {
            st.departureTime = dep
        }
        if let chips = updated.customChips {
            st.customChips = chips
        }
        if let pinned = updated.pinnedAmenities {
            st.pinnedAmenities = pinned
        }
        nextStages[idx] = st
        copy.stages = nextStages
        return copy
    }

    private func buildLongStopTrip(_ base: TripProfile, minutes: Int, label: String) -> TripProfile {
        var next = base
        var rules = next.ruleSettings ?? LogisticsSettings()
        if minutes > 0 {
            rules.plannedLongStopMin = Double(minutes)
            let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
            rules.plannedLongStopLabel = trimmed.isEmpty ? nil : trimmed
        } else {
            rules.plannedLongStopMin = nil
            rules.plannedLongStopLabel = nil
        }
        next.ruleSettings = rules
        next.updatedAt = ISO8601DateFormatter().string(from: Date())
        return mirrorStageUpdate(original: base, updated: next)
    }

    private func buildShortenedTrip(_ base: TripProfile, targetDistanceKm: Double, isFr: Bool) -> TripProfile {
        let clampedKm = max(2.0, min(350.0, (targetDistanceKm * 10.0).rounded() / 10.0))
        let oldKm = max(1.0, base.route.distanceKm > 0 ? base.route.distanceKm : 1.0)
        let oldElev = base.route.elevationGainM ?? (oldKm * 6.6).rounded()
        let scaledElev = max(0.0, (oldElev * (clampedKm / oldKm)).rounded())
        let isRadiusMode = base.route.routeMode == "manual-radius" || ((base.route.radiusMeters ?? 0) > 0)
        let nextLoopKm = ((clampedKm / 2.0) * 10.0).rounded() / 10.0

        var next = base
        next.route.distanceKm = clampedKm
        next.route.elevationGainM = scaledElev
        if isRadiusMode {
            next.route.radiusMeters = max(1000.0, ((clampedKm / 2.0) * 1000.0).rounded())
            next.route.destination = isFr
                ? "Rayon boucle \(formatKm(nextLoopKm)) km"
                : "\(formatKm(nextLoopKm)) km loop radius"
        }
        next.updatedAt = ISO8601DateFormatter().string(from: Date())
        return mirrorStageUpdate(original: base, updated: next)
    }

    private func buildEffortPaceTrip(_ base: TripProfile, targetWatts: Double) -> TripProfile {
        var next = base
        next.route.pacingMode = "effort"
        next.route.targetEffortWatts = targetWatts
        next.updatedAt = ISO8601DateFormatter().string(from: Date())
        return mirrorStageUpdate(original: base, updated: next)
    }

    private func buildShiftedTimeTrip(
        _ base: TripProfile,
        deltaMinutes: Int,
        currentTimeline: ReverseTimelineCalculation
    ) -> TripProfile {
        var next = base
        let isDepartAt = base.arriveAtMode == false && (base.departureTime?.isEmpty == false)
        if isDepartAt {
            let baseDep = (base.departureTime?.isEmpty == false)
                ? base.departureTime!
                : (currentTimeline.hardDepartureTime.isEmpty ? "08:00" : currentTimeline.hardDepartureTime)
            next.departureTime = TimelineEngine.addMinutesToTime(baseDep, deltaMinutes)
        } else {
            let baseGate = !base.office.targetGateArrivalTime.isEmpty
                ? base.office.targetGateArrivalTime
                : (!base.office.shiftStartTime.isEmpty ? base.office.shiftStartTime : "08:30")
            let baseShift = !base.office.shiftStartTime.isEmpty ? base.office.shiftStartTime : baseGate
            next.office.targetGateArrivalTime = TimelineEngine.addMinutesToTime(baseGate, deltaMinutes)
            next.office.shiftStartTime = TimelineEngine.addMinutesToTime(baseShift, deltaMinutes)
        }
        next.updatedAt = ISO8601DateFormatter().string(from: Date())
        return mirrorStageUpdate(original: base, updated: next)
    }

    private func activeStageDepartureDate(for profile: TripProfile) -> String? {
        guard let stages = profile.stages, !stages.isEmpty else { return profile.departureDate }
        let idx = max(0, min(profile.activeStageIndex ?? 0, stages.count - 1))
        return stages[idx].departureDate.isEmpty ? profile.departureDate : stages[idx].departureDate
    }

    private func formatKm(_ km: Double) -> String {
        let rounded = (km * 10.0).rounded() / 10.0
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }

    private func formatDeltaLabel(_ delta: Int) -> String {
        if delta < 0 {
            let absVal = abs(delta)
            return absVal % 60 == 0 ? "−\(absVal / 60)h" : "−\(absVal) min"
        }
        return delta % 60 == 0 ? "+\(delta / 60)h" : "+\(delta) min"
    }

    private func levelColor(_ level: ReadinessLevel) -> Color {
        switch level {
        case "good-to-go": return CadenceColors.beaconGreen
        case "worth-tweak": return CadenceColors.beaconAmber
        default: return CadenceColors.beaconRed
        }
    }
}

// MARK: - Projected Score Delta Pill

private struct ScoreDeltaPill: View {
    let currentScore: Int
    let nextScore: Int
    let nextLevel: ReadinessLevel
    let isFr: Bool

    private var diff: Int { nextScore - currentScore }

    private var dotColor: Color {
        switch nextLevel {
        case "good-to-go": return CadenceColors.beaconGreen
        case "worth-tweak": return CadenceColors.beaconAmber
        default: return CadenceColors.beaconRed
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(isFr ? "Score prévu" : "Projected")
                .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)

            Text("\(currentScore)")
                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                .foregroundStyle(CadenceColors.inkSecondary)

            CadenceKeylineIcon(.arrowRight, size: 12)
                .foregroundStyle(CadenceColors.inkMuted)

            HStack(spacing: 4) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 7, height: 7)
                Text("\(nextScore)")
                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                    .foregroundStyle(CadenceColors.ink)
            }

            if diff > 0 {
                Text("+\(diff)")
                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                    .foregroundStyle(CadenceColors.beaconGreen)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(CadenceColors.pod)
        .clipShape(Capsule())
        .overlay(
            Capsule().strokeBorder(CadenceColors.ink.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Wrapping Pill Layout

private struct ReadinessPillFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            totalWidth = max(totalWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
        }

        return CGSize(width: proposal.width ?? totalWidth, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(size)
            )
            rowHeight = max(rowHeight, size.height)
            currentX += size.width + horizontalSpacing
        }
    }
}
