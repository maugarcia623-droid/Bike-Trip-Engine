import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct ScheduleChecklistTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    @State private var crucialOnly: Bool = true
    @State private var expandedStepIds: Set<String> = []
    @State private var selectedChecklistFilter: String = "all"
    @State private var hideChecked: Bool = false
    @State private var showHiddenDrawer: Bool = false
    @State private var isAddingCustom: Bool = false
    @State private var customLabel: String = ""
    @State private var customAllRides: Bool = true
    @State private var customCritical: Bool = false
    @State private var dismissedNoteIds: Set<String> = []

    private var isFr: Bool { viewModel.lang == .fr }

    private enum TimelinePhase: String {
        case preRide = "pre-ride"
        case ride = "ride"
        case postRide = "post-ride"

        var theme: LayeredTokenTheme {
            switch self {
            case .preRide: return .amber
            case .ride: return .yellowVest
            case .postRide: return .emerald
            }
        }
    }

    private static let rolloutStepIds: Set<String> = [
        "hard-departure",
        "sport-rollout",
        "bp-departure",
    ]

    private static let arrivalStepIds: Set<String> = [
        "gate-security",
        "destination-arrival",
        "bp-destination-arrive",
        "sport-session-finish",
    ]

    private static let postArrivalStepIds: Set<String> = [
        "locker-refuel",
        "shower-groom",
        "shift-start",
        "sport-post-recovery",
        "bp-camp-settle",
        "hotel-checkin",
        "freshen-up",
        "town-explore",
    ]

    public var body: some View {
        VStack(spacing: 16) {
            reverseTimelineCard
            checklistCard
        }
    }

    // MARK: - Reverse Timeline ("Your ride, step by step")

    private func computeStepPhases(_ steps: [TimelineStep]) -> [String: TimelinePhase] {
        let rolloutIdx = steps.firstIndex { Self.rolloutStepIds.contains($0.id) }
        let arrivalIdx = steps.firstIndex { Self.arrivalStepIds.contains($0.id) }

        var map: [String: TimelinePhase] = [:]
        for (idx, step) in steps.enumerated() {
            if Self.postArrivalStepIds.contains(step.id) {
                map[step.id] = .postRide
            } else if let rIdx = rolloutIdx, idx < rIdx {
                map[step.id] = .preRide
            } else if let aIdx = arrivalIdx, idx > aIdx {
                map[step.id] = .postRide
            } else if rolloutIdx != nil && (arrivalIdx == nil || idx <= arrivalIdx!) {
                map[step.id] = .ride
            } else if step.category == "ride" || step.category == "transit" {
                map[step.id] = .ride
            } else if step.category == "office" {
                map[step.id] = .postRide
            } else {
                map[step.id] = .preRide
            }
        }
        return map
    }

    private var timelineCardTitle: String {
        switch RideArchetype.fromTag(viewModel.trip.tag, name: viewModel.trip.name) {
        case .sport:
            return isFr ? "Chrono de sortie" : "Session timeline"
        case .bikepacking:
            return isFr ? "Déroulé de l'étape" : "Stage timeline"
        case .escapade:
            return isFr ? "Ta journée, étape par étape" : "Day plan, step by step"
        case .commute:
            return isFr ? "Ta sortie, étape par étape" : "Your ride, step by step"
        }
    }

    private var timelineCardSubtitle: String {
        if viewModel.isArriveAtMode {
            return isFr
                ? "Calculé à rebours depuis ton arrivée : petit-déj, préparation et départ."
                : "Working backwards from your finish through breakfast, bike check, and departure."
        }
        return isFr
            ? "Calculé depuis ton heure de départ : préparation, ravitos et arrivée estimée."
            : "Built from your rollout time through prep, on-bike fueling, and estimated finish."
    }

    private struct TimelineInsightBanner {
        let theme: LayeredTokenTheme
        let icon: CadenceIconName
        let headline: String
        let detail: String
    }

    private func buildTimelineInsight(for timeline: ReverseTimelineCalculation) -> TimelineInsightBanner? {
        guard !timeline.severeHeadwindWarning else { return nil }
        let movingMin = max(1, timeline.pureMovingMinutes)
        let windImpactMin = max(0, timeline.weatherHeadwindImpactMinutes)
        let departHour = Int(timeline.hardDepartureTime.split(separator: ":").first ?? "8") ?? 8
        let durStr = movingMin >= 60
            ? "\(movingMin / 60)h \(String(format: "%02d", movingMin % 60))m"
            : "\(movingMin) min"

        if windImpactMin >= 6 {
            return TimelineInsightBanner(
                theme: .amber,
                icon: .wind,
                headline: isFr
                    ? "Le vent ajoute ~\(windImpactMin) min aujourd’hui — ton départ est calé à \(timeline.hardDepartureTime)."
                    : "Wind adds ~\(windImpactMin) min today, so we nudged roll-out earlier to \(timeline.hardDepartureTime).",
                detail: isFr
                    ? "Tu arrives quand même vers \(timeline.gateArrivalTime) sans courir après le chrono."
                    : "You still reach your finish around \(timeline.gateArrivalTime) without chasing speed."
            )
        }

        if departHour < 7 || timeline.stationaryRecoveryRule?.isRestricted == true {
            return TimelineInsightBanner(
                theme: .sky,
                icon: .moon,
                headline: isFr
                    ? "Départ matinal à \(timeline.hardDepartureTime) — prépare tes feux et ta tenue la veille."
                    : "Early \(timeline.hardDepartureTime) roll-out — lay your lights and kit out tonight.",
                detail: isFr
                    ? "Ton matin reste fluide et tes \(durStr) de vélo démarrent sans stress."
                    : "Keeps the morning effortless so your \(durStr) ride starts calm."
            )
        }

        return nil
    }

    private var reverseTimelineCard: some View {
        let timeline = viewModel.timeline
        let allSteps = timeline.steps
        let phaseMap = computeStepPhases(allSteps)
        let displayedSteps = crucialOnly
            ? allSteps.filter { $0.isCrucialCheckpoint || Self.rolloutStepIds.contains($0.id) }
            : allSteps
        let hiddenCount = max(0, allSteps.count - displayedSteps.count)

        let beforeSteps = displayedSteps.filter { (phaseMap[$0.id] ?? .preRide) == .preRide }
        let roadSteps = displayedSteps.filter { phaseMap[$0.id] == .ride }
        let afterSteps = displayedSteps.filter { phaseMap[$0.id] == .postRide }
        let insight = buildTimelineInsight(for: timeline)

        return CadenceCard(
            title: timelineCardTitle,
            subtitle: timelineCardSubtitle,
            icon: .clock,
            iconTheme: .amber
        ) {
            VStack(alignment: .leading, spacing: 14) {
                // Top Filter Pills + Leave By Yellow-Vest Pill + Optional Winter Pre-Dawn Cap Badge
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if timeline.stationaryRecoveryRule?.isRestricted == true {
                            CadenceBadge(
                                isFr ? "Pauses ≤ 5 min · Déjeuner désactivé" : "Stops ≤ 5 min · Lunch disabled",
                                theme: .sky,
                                size: .md
                            )
                        }

                        CadenceChip(
                            isFr ? "Essentiels" : "Crucial Only",
                            theme: .emerald,
                            isSelected: crucialOnly
                        ) {
                            crucialOnly = true
                        }

                        CadenceChip(
                            isFr ? "Toutes (\(allSteps.count))" : "All Steps (\(allSteps.count))",
                            theme: .greyscale,
                            isSelected: !crucialOnly
                        ) {
                            crucialOnly = false
                        }

                        CadenceBadge(
                            "• \(viewModel.isArriveAtMode ? (isFr ? "Départ" : "Leave by") : (isFr ? "Départ" : "Depart")) \(timeline.hardDepartureTime)",
                            theme: .yellowVest,
                            size: .md
                        )
                    }
                }

                // Severe Headwind Alert Card (1:1 with ReverseTimelineBento.tsx)
                if timeline.severeHeadwindWarning {
                    let roseTokens = CadenceChipTokens.tokens(for: LayeredTokenTheme.rose)
                    HStack(alignment: .top, spacing: 11) {
                        CadenceIconBadge(theme: .rose, icon: .triangleAlert, size: .md)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(
                                isFr
                                    ? "Vent de face sévère (+\(timeline.weatherHeadwindImpactMinutes) min sur \(Int(viewModel.trip.route.distanceKm.rounded())) km)"
                                    : "Severe headwind (+\(timeline.weatherHeadwindImpactMinutes) min on \(Int(viewModel.trip.route.distanceKm.rounded())) km)"
                            )
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                            .foregroundStyle(roseTokens.primary)
                            .fixedSize(horizontal: false, vertical: true)

                            Text(
                                isFr
                                    ? "Envisage un itinéraire plus abrité, un départ décalé ou le train."
                                    : "Consider a more sheltered route, shifting your start, or taking the train."
                            )
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(12)
                    .background(roseTokens.surface)
                    .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                            .strokeBorder(roseTokens.selectedRing.opacity(0.45), lineWidth: 1)
                    )
                } else if let insight {
                    let tokens = CadenceChipTokens.tokens(for: insight.theme)
                    HStack(alignment: .top, spacing: 10) {
                        CadenceIconBadge(theme: insight.theme, icon: insight.icon, size: .sm)
                        CadenceInsightText(
                            headline: insight.headline,
                            detail: insight.detail,
                            compact: true
                        )
                    }
                    .padding(11)
                    .background(tokens.surface.opacity(0.65))
                    .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                }

                // Phase 1: Before you ride
                if !beforeSteps.isEmpty {
                    timelinePhaseGroup(
                        title: isFr ? "Avant de partir" : "Before you ride",
                        phase: .preRide,
                        steps: beforeSteps
                    )
                }

                // Phase 2: On the road
                if !roadSteps.isEmpty {
                    timelinePhaseGroup(
                        title: isFr ? "Sur la route" : "On the road",
                        phase: .ride,
                        steps: roadSteps
                    )
                }

                // Phase 3: After your ride
                if !afterSteps.isEmpty {
                    timelinePhaseGroup(
                        title: isFr ? "Après la sortie" : "After your ride",
                        phase: .postRide,
                        steps: afterSteps
                    )
                }

                // Collapsed secondary steps expander
                if hiddenCount > 0 {
                    HStack(spacing: 10) {
                        Text("+\(hiddenCount)")
                            .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .frame(width: 28, height: 24)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())

                        Text(
                            isFr
                                ? "\(hiddenCount) étape\(hiddenCount > 1 ? "s" : "") secondaire\(hiddenCount > 1 ? "s" : "") masquée\(hiddenCount > 1 ? "s" : "")"
                                : "\(hiddenCount) secondary step\(hiddenCount == 1 ? "" : "s") hidden"
                        )
                        .cadenceFont(.caption, voice: .sharp)
                        .foregroundStyle(CadenceColors.inkMuted)

                        Spacer()

                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            withAnimation(CadenceMotion.snappySpring) {
                                crucialOnly = false
                            }
                        } label: {
                            Text(isFr ? "Tout afficher" : "Show all")
                                .cadenceFont(.chip)
                                .foregroundStyle(CadenceColors.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(CadenceColors.pod)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private func timelinePhaseGroup(
        title: String,
        phase: TimelinePhase,
        steps: [TimelineStep]
    ) -> some View {
        let tokens = CadenceChipTokens.tokens(for: phase.theme)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(tokens.dot)
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(tokens.primary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(tokens.surface)
            .clipShape(Capsule())

            VStack(spacing: 6) {
                ForEach(steps) { step in
                    timelineRow(
                        step: step,
                        phase: phase,
                        isDepartureHighlight: Self.rolloutStepIds.contains(step.id)
                    )
                }
            }
        }
    }

    private func timelineRow(
        step: TimelineStep,
        phase: TimelinePhase,
        isDepartureHighlight: Bool
    ) -> some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        let phaseTokens = CadenceChipTokens.tokens(for: phase.theme)
        let isExpanded = expandedStepIds.contains(step.id)
        let hasDescription = !step.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let showCheckpointDot = !crucialOnly && step.isCrucialCheckpoint && !isDepartureHighlight
        let metaText: String? = {
            let loc = step.location.trimmingCharacters(in: .whitespacesAndNewlines)
            let dur = (step.formattedDuration ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !loc.isEmpty && !dur.isEmpty { return "\(loc) · \(dur)" }
            if !loc.isEmpty { return loc }
            if !dur.isEmpty { return dur }
            return nil
        }()

        return Button {
            guard hasDescription else { return }
            Task { @MainActor in CadenceHaptics.selection() }
            withAnimation(CadenceMotion.snappySpring) {
                if isExpanded {
                    expandedStepIds.remove(step.id)
                } else {
                    expandedStepIds.insert(step.id)
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 11) {
                    stepIconBadge(step: step, isHardDeparture: isDepartureHighlight)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(step.title)
                                .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)

                            if showCheckpointDot {
                                Circle()
                                    .fill(phaseTokens.dot)
                                    .frame(width: 6, height: 6)
                            }
                        }

                        if let metaText {
                            Text(metaText)
                                .cadenceFont(.caption, voice: .sharp, tabular: false)
                                .foregroundStyle(CadenceColors.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 6) {
                        if isDepartureHighlight {
                            Text(viewModel.isArriveAtMode ? (isFr ? "Départ" : "Leave by") : (isFr ? "Départ" : "Rollout"))
                                .font(CadenceFonts.font(size: 10.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .foregroundStyle(yellowVest.primary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(CadenceColors.volt.opacity(0.6))
                                .clipShape(Capsule())
                        }

                        Text(step.time)
                            .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                            .monospacedDigit()
                            .foregroundStyle(isDepartureHighlight ? yellowVest.primary : CadenceColors.ink)

                        if hasDescription {
                            CadenceKeylineIcon(isExpanded ? .chevronUp : .chevronDown, size: 12)
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                }

                if isExpanded && hasDescription {
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                            .fill(phaseTokens.dot.opacity(0.7))
                            .frame(width: 2.5)
                        Text(step.description)
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.leading, 43)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isDepartureHighlight ? yellowVest.surface : CadenceColors.pod.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                    .strokeBorder(isDepartureHighlight ? yellowVest.selectedRing : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func stepIconBadge(step: TimelineStep, isHardDeparture: Bool) -> some View {
        let spec = stepVisualSpec(iconName: step.iconName, isHardDeparture: isHardDeparture)
        CadenceIconBadge(
            theme: spec.theme,
            icon: spec.icon,
            size: .md,
            isSelected: isHardDeparture
        )
    }

    private func stepVisualSpec(
        iconName: String,
        isHardDeparture: Bool
    ) -> (icon: CadenceIconName, theme: LayeredTokenTheme) {
        let base: (CadenceIconName, LayeredTokenTheme) = {
            switch iconName {
            case "AlarmClock": return (.alarmClock, .purple)
            case "Utensils", "UtensilsCrossed": return (.utensils, .orange)
            case "CheckCircle2": return (.circleCheck, .emerald)
            case "Navigation": return (.navigation, .yellowVest)
            case "Wind": return (.wind, .sky)
            case "AlertTriangle": return (.triangleAlert, .rose)
            case "ShieldCheck": return (.shieldCheck, .teal)
            case "Zap": return (.zap, .lime)
            case "ShowerHead": return (.showerHead, .sky)
            case "Coffee": return (.coffee, .amber)
            case "Briefcase": return (.briefcase, .blue)
            case "Backpack": return (.luggage, .orange)
            case "Compass": return (.compass, .teal)
            case "Trophy": return (.trophy, .amber)
            case "Flame": return (.flame, .rose)
            case "Users": return (.users, .blue)
            case "Mountain": return (.mountains, .emerald)
            case "Landmark": return (.banknote, .amber)
            case "Wine": return (.bottle, .rose)
            case "Camera": return (.camera, .purple)
            case "Moon": return (.moon, .purple)
            case "Droplets": return (.droplets, .sky)
            case "Cemetery": return (.skull, .teal)
            case "Baguette": return (.baguette, .amber)
            case "Wrench": return (.wrench, .orange)
            case "MapPin": return (.mapPin, .emerald)
            case "Flag": return (.flag, .emerald)
            case "Shield": return (.shield, .teal)
            case "TrainSimple": return (.train, .blue)
            default: return (.clock, .amber)
            }
        }()
        return (base.0, isHardDeparture ? .yellowVest : base.1)
    }

    // MARK: - Before You Leave Checklist

    private var checklistCard: some View {
        let state = viewModel.checklistState
        let items = state.items
        let hiddenSkipped = state.hiddenSkipped
        let hiddenUnowned = state.hiddenUnowned
        let hiddenTotal = hiddenSkipped.count + hiddenUnowned.count
        let visibleSafetyNotes = state.safetyNotes.filter { !dismissedNoteIds.contains($0.id) }

        let checkedCount = items.filter(\.checked).count
        let remainingCount = max(0, items.count - checkedCount)
        let criticalCount = items.filter(\.critical).count
        let progressFrac = items.isEmpty ? 0.0 : Double(checkedCount) / Double(items.count)

        let filtered = items.filter { item in
            if hideChecked && item.checked { return false }
            switch selectedChecklistFilter {
            case "critical": return item.critical
            case "mechanics": return item.category == "mechanics" || item.id.hasPrefix("tire-setup-")
            case "gear": return item.category == "gear" || item.category == "logistics"
            case "nutrition": return item.category == "nutrition"
            default: return true
            }
        }

        return CadenceCard(
            title: isFr ? "Avant de partir" : "Before you leave",
            subtitle: isFr
                ? "\(checkedCount) sur \(items.count) cochés · \(viewModel.trip.tag.capitalized)"
                : "\(checkedCount) of \(items.count) checked · \(viewModel.trip.tag.capitalized)",
            icon: .clipboardCheck,
            iconTheme: .emerald,
            badge: {
                CadenceBadge(
                    remainingCount == 0
                        ? (isFr ? "Prêt !" : "All set!")
                        : (isFr ? "• \(remainingCount) rest." : "• \(remainingCount) left"),
                    theme: remainingCount == 0 ? .emerald : .yellowVest,
                    size: .sm
                )
            },
            action: {
                if checkedCount > 0 {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        viewModel.resetChecklist()
                    } label: {
                        CadenceKeylineIcon(.rotateCcw, size: 13)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .frame(width: 32, height: 32)
                            .background(CadenceColors.pod)
                            .clipShape(Circle())
                            .overlay(Circle().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .accessibilityLabel(isFr ? "Réinitialiser" : "Reset checklist")
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                // Smooth progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(CadenceColors.pod)
                        Capsule()
                            .fill(remainingCount == 0 ? CadenceColors.beaconGreen : CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing)
                            .frame(width: max(progressFrac > 0 ? 10 : 0, geo.size.width * CGFloat(progressFrac)))
                    }
                }
                .frame(height: 6)
                .cadenceAnimation(CadenceMotion.standardSpring, value: checkedCount)

                // Category Filter Pills + Hide Checked Toggle
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        CadenceChip(
                            isFr ? "Tous (\(items.count))" : "All (\(items.count))",
                            theme: .yellowVest,
                            isSelected: selectedChecklistFilter == "all"
                        ) {
                            selectedChecklistFilter = "all"
                        }

                        CadenceChip(
                            isFr ? "Clés (\(criticalCount))" : "Critical (\(criticalCount))",
                            theme: .amber,
                            isSelected: selectedChecklistFilter == "critical"
                        ) {
                            selectedChecklistFilter = "critical"
                        }

                        CadenceChip(
                            isFr ? "Mécanique" : "Mechanics",
                            theme: .greyscale,
                            isSelected: selectedChecklistFilter == "mechanics"
                        ) {
                            selectedChecklistFilter = "mechanics"
                        }

                        CadenceChip(
                            isFr ? "Équipement" : "Gear",
                            theme: .sky,
                            isSelected: selectedChecklistFilter == "gear"
                        ) {
                            selectedChecklistFilter = "gear"
                        }

                        CadenceChip(
                            isFr ? "Nutrition" : "Food",
                            theme: .orange,
                            isSelected: selectedChecklistFilter == "nutrition"
                        ) {
                            selectedChecklistFilter = "nutrition"
                        }

                        CadenceChip(
                            isFr ? "Masquer cochés" : "Hide checked",
                            theme: .teal,
                            isSelected: hideChecked
                        ) {
                            hideChecked.toggle()
                        }
                    }
                }

                // Quiet Safety Notes (never dock readiness score)
                if !visibleSafetyNotes.isEmpty {
                    VStack(spacing: 6) {
                        ForEach(visibleSafetyNotes) { note in
                            HStack(alignment: .top, spacing: 8) {
                                CadenceKeylineIcon(.triangleAlert, size: 14)
                                    .foregroundStyle(CadenceColors.beaconAmber)
                                    .padding(.top, 1)

                                Text(note.message)
                                    .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                                    .foregroundStyle(CadenceColors.beaconAmber)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                Button {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    withAnimation(CadenceMotion.snappySpring) {
                                        _ = dismissedNoteIds.insert(note.id)
                                    }
                                } label: {
                                    CadenceKeylineIcon(.x, size: 12)
                                        .foregroundStyle(CadenceColors.beaconAmber.opacity(0.8))
                                        .frame(width: 22, height: 22)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(isFr ? "Masquer la note" : "Dismiss note")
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

                // Checklist Items with swipe-left + ••• menu
                VStack(spacing: 7) {
                    ForEach(filtered) { item in
                        SwipeableChecklistRow(
                            item: item,
                            isFr: isFr,
                            onToggle: {
                                Task { @MainActor in CadenceHaptics.selection() }
                                viewModel.toggleChecklistItem(item.id)
                            },
                            onSkipForTrip: {
                                Task { @MainActor in CadenceHaptics.impact(.light) }
                                withAnimation(CadenceMotion.snappySpring) {
                                    viewModel.skipChecklistItemForTrip(item.id)
                                }
                            },
                            onMarkUnowned: {
                                Task { @MainActor in CadenceHaptics.impact(.light) }
                                withAnimation(CadenceMotion.snappySpring) {
                                    viewModel.markChecklistItemUnowned(item.id)
                                }
                            },
                            onRemoveCustom: {
                                Task { @MainActor in CadenceHaptics.impact(.light) }
                                withAnimation(CadenceMotion.snappySpring) {
                                    viewModel.removeCustomChecklistItem(item)
                                }
                            }
                        )
                    }
                }

                // Inline + Add custom gear item
                VStack(alignment: .leading, spacing: 8) {
                    if !isAddingCustom {
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            withAnimation(CadenceMotion.snappySpring) {
                                isAddingCustom = true
                            }
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(.plus, size: 13)
                                Text(isFr ? "Ajouter un équipement" : "Add item")
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            }
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            TextField(
                                isFr ? "Ex. Pompe CO2, antivol léger…" : "e.g. Mini pump, frame bag…",
                                text: $customLabel
                            )
                            .font(CadenceFonts.font(size: 13, weight: .medium, voice: .sharp, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(CadenceColors.card)
                            .clipShape(Capsule())

                            HStack(spacing: 6) {
                                Button {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    customAllRides = false
                                } label: {
                                    Text(isFr ? "Cette sortie" : "This ride")
                                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(!customAllRides ? CadenceColors.card : CadenceColors.inkSecondary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(!customAllRides ? CadenceColors.ink : CadenceColors.card)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    customAllRides = true
                                } label: {
                                    Text(isFr ? "Toutes mes sorties" : "All rides")
                                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(customAllRides ? CadenceColors.card : CadenceColors.inkSecondary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(customAllRides ? CadenceColors.ink : CadenceColors.card)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    Task { @MainActor in CadenceHaptics.selection() }
                                    customCritical.toggle()
                                } label: {
                                    Text(isFr ? "Essentiel" : "Essential")
                                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(customCritical ? CadenceColors.beaconAmber : CadenceColors.inkSecondary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(customCritical ? CadenceColors.beaconAmber.opacity(0.16) : CadenceColors.card)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Spacer(minLength: 4)

                                Button {
                                    withAnimation(CadenceMotion.snappySpring) {
                                        isAddingCustom = false
                                        customLabel = ""
                                    }
                                } label: {
                                    Text(isFr ? "Annuler" : "Cancel")
                                        .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    Task { @MainActor in CadenceHaptics.impact(.light) }
                                    viewModel.addCustomChecklistItem(
                                        label: customLabel,
                                        critical: customCritical,
                                        allRides: customAllRides
                                    )
                                    withAnimation(CadenceMotion.snappySpring) {
                                        customLabel = ""
                                        customCritical = false
                                        isAddingCustom = false
                                    }
                                } label: {
                                    Text(isFr ? "Ajouter" : "Add")
                                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .foregroundStyle(CadenceColors.hex("#111111"))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(CadenceColors.volt)
                                        .clipShape(Capsule())
                                }
                                .disabled(customLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .opacity(customLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
                                .buttonStyle(CadencePressScaleButtonStyle())
                            }
                        }
                        .padding(12)
                        .background(CadenceColors.pod)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }

                // Collapsible Hidden Items Drawer
                if hiddenTotal > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        LaneDivider()

                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            withAnimation(CadenceMotion.standardSpring) {
                                showHiddenDrawer.toggle()
                            }
                        } label: {
                            HStack {
                                Text(isFr ? "Éléments masqués (\(hiddenTotal))" : "Hidden items (\(hiddenTotal))")
                                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption, tabular: true))
                                    .foregroundStyle(CadenceColors.inkMuted)
                                Spacer()
                                CadenceKeylineIcon(showHiddenDrawer ? .chevronUp : .chevronDown, size: 13)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                        }
                        .buttonStyle(.plain)

                        CadenceCollapsible(isOpen: showHiddenDrawer) {
                            VStack(alignment: .leading, spacing: 10) {
                                if !hiddenSkipped.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(isFr ? "Ignorés pour cette sortie" : "Skipped for this ride")
                                            .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                            .foregroundStyle(CadenceColors.inkMuted)
                                            .textCase(.uppercase)

                                        ForEach(hiddenSkipped) { item in
                                            hiddenRestoreRow(label: item.label) {
                                                viewModel.restoreSkippedChecklistItem(item.id)
                                            }
                                        }
                                    }
                                }

                                if !hiddenUnowned.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(isFr ? "Marqués comme non possédés" : "Marked as don't own")
                                            .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                            .foregroundStyle(CadenceColors.inkMuted)
                                            .textCase(.uppercase)

                                        ForEach(hiddenUnowned) { item in
                                            hiddenRestoreRow(label: item.label) {
                                                viewModel.restoreUnownedChecklistItem(item.id)
                                            }
                                        }
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                HStack {
                    Text(isFr ? "Coche chaque élément en préparant ton sac" : "Tap each item as you pack it")
                        .cadenceFont(.caption, voice: .sharp)
                        .foregroundStyle(CadenceColors.inkMuted)
                    Spacer()
                    Text("\(checkedCount)/\(items.count)")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.inkSecondary)
                }
            }
        }
    }

    private func hiddenRestoreRow(label: String, onRestore: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                .foregroundStyle(CadenceColors.inkSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                Task { @MainActor in CadenceHaptics.selection() }
                withAnimation(CadenceMotion.snappySpring) {
                    onRestore()
                }
            } label: {
                HStack(spacing: 4) {
                    CadenceKeylineIcon(.rotateCcw, size: 11)
                    Text(isFr ? "Rétablir" : "Restore")
                        .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                }
                .foregroundStyle(CadenceColors.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(CadenceColors.card)
                .clipShape(Capsule())
            }
            .buttonStyle(CadencePressScaleButtonStyle())
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct SwipeableChecklistRow: View {
    let item: ChecklistItem
    let isFr: Bool
    let onToggle: () -> Void
    let onSkipForTrip: () -> Void
    let onMarkUnowned: () -> Void
    let onRemoveCustom: () -> Void

    @State private var dragOffset: CGFloat = 0
    @State private var isRevealed: Bool = false

    private var isCustomOrShopping: Bool {
        (item.isCustom ?? false) || (item.isShoppingItem ?? false) || item.id.hasPrefix("shop-")
    }

    private var maxRevealWidth: CGFloat {
        isCustomOrShopping ? 76 : 148
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            // Revealed swipe-left actions
            HStack(spacing: 6) {
                if isCustomOrShopping {
                    Button {
                        withAnimation(CadenceMotion.snappySpring) {
                            dragOffset = 0
                            isRevealed = false
                        }
                        onRemoveCustom()
                    } label: {
                        VStack(spacing: 2) {
                            CadenceKeylineIcon(.bin, size: 13)
                            Text(isFr ? "Retirer" : "Remove")
                                .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                        }
                        .foregroundStyle(CadenceColors.beaconRed)
                        .frame(width: 68, height: 42)
                        .background(CadenceColors.beaconRed.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        withAnimation(CadenceMotion.snappySpring) {
                            dragOffset = 0
                            isRevealed = false
                        }
                        onSkipForTrip()
                    } label: {
                        VStack(spacing: 2) {
                            CadenceKeylineIcon(.eyeOff, size: 13)
                            Text(isFr ? "Ignorer" : "Skip")
                                .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                        }
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .frame(width: 66, height: 42)
                        .background(CadenceColors.chip)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(CadenceMotion.snappySpring) {
                            dragOffset = 0
                            isRevealed = false
                        }
                        onMarkUnowned()
                    } label: {
                        VStack(spacing: 2) {
                            CadenceKeylineIcon(.bin, size: 13)
                            Text(isFr ? "Pas à moi" : "Don't own")
                                .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                        }
                        .foregroundStyle(CadenceColors.beaconAmber)
                        .frame(width: 70, height: 42)
                        .background(CadenceColors.beaconAmber.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.trailing, 2)
            .opacity(dragOffset < -8 ? 1 : 0)

            // Foreground checklist capsule
            HStack(spacing: 10) {
                Button {
                    if isRevealed {
                        withAnimation(CadenceMotion.snappySpring) {
                            dragOffset = 0
                            isRevealed = false
                        }
                    } else {
                        onToggle()
                    }
                } label: {
                    HStack(spacing: 11) {
                        if item.checked {
                            CadenceKeylineIcon(.circleCheck, size: 19)
                                .foregroundStyle(CadenceColors.beaconGreen)
                        } else {
                            Circle()
                                .strokeBorder(CadenceColors.inkMuted.opacity(0.45), lineWidth: 1.8)
                                .frame(width: 19, height: 19)
                        }

                        Text(item.label)
                            .cadenceFont(.body, voice: .sharp, tabular: false)
                            .foregroundStyle(item.checked ? CadenceColors.inkMuted : CadenceColors.ink)
                            .strikethrough(item.checked)
                            .multilineTextAlignment(.leading)

                        Spacer(minLength: 4)

                        if item.critical && !item.checked {
                            CadenceBadge(isFr ? "Essentiel" : "Essential", theme: .amber, size: .sm)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                // Subtle ••• menu
                Menu {
                    if isCustomOrShopping {
                        Button(role: .destructive) {
                            onRemoveCustom()
                        } label: {
                            Label(
                                isFr ? "Supprimer l’élément" : "Remove item",
                                systemImage: "trash"
                            )
                        }
                    } else {
                        Button {
                            onSkipForTrip()
                        } label: {
                            Label(
                                isFr ? "Ignorer pour cette sortie" : "Skip for this ride",
                                systemImage: "eye.slash"
                            )
                        }

                        Button {
                            onMarkUnowned()
                        } label: {
                            Label(
                                isFr ? "Je n’ai pas cet équipement" : "I don't own this",
                                systemImage: "trash"
                            )
                        }
                    }
                } label: {
                    CadenceKeylineIcon(.moreHorizontal, size: 16)
                        .foregroundStyle(CadenceColors.inkMuted)
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: CadenceGeometry.minTouchTarget)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
            .offset(x: dragOffset)
            .gesture(
                DragGesture(minimumDistance: 14, coordinateSpace: .local)
                    .onChanged { value in
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        let base = isRevealed ? -maxRevealWidth : 0
                        let next = min(0, max(-maxRevealWidth - 16, base + value.translation.width))
                        dragOffset = next
                    }
                    .onEnded { value in
                        let shouldReveal = dragOffset < -(maxRevealWidth * 0.45) || value.predictedEndTranslation.width < -80
                        withAnimation(CadenceMotion.snappySpring) {
                            isRevealed = shouldReveal
                            dragOffset = shouldReveal ? -maxRevealWidth : 0
                        }
                    }
            )
        }
    }
}
