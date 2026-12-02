import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct ScheduleChecklistTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    @State private var crucialOnly: Bool = true
    @State private var selectedChecklistFilter: String = "all"
    @State private var hideChecked: Bool = false

    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            reverseTimelineCard
            checklistCard
        }
    }

    // MARK: - Reverse Timeline ("Your ride, step by step")

    private var reverseTimelineCard: some View {
        let timeline = viewModel.timeline
        let allSteps = timeline.steps
        let displayedSteps = crucialOnly
            ? allSteps.filter { $0.isCrucialCheckpoint || $0.category == "office" || $0.id == allSteps.first?.id }
            : allSteps
        let hiddenCount = max(0, allSteps.count - displayedSteps.count)

        let beforeSteps = displayedSteps.filter { $0.category == "prep" || $0.category == "nutrition" }
        let roadSteps = displayedSteps.filter { $0.category == "ride" || $0.category == "transit" }
        let afterSteps = displayedSteps.filter { $0.category == "office" || ($0.category != "prep" && $0.category != "nutrition" && $0.category != "ride" && $0.category != "transit") }

        return CadenceCard(
            title: isFr ? "Ta sortie, étape par étape" : "Your ride, step by step",
            subtitle: isFr
                ? "Calculé à rebours depuis ton arrivée : petit-déj, préparation et départ."
                : "Working backwards from your finish through breakfast, bike check, and departure."
        ) {
            VStack(alignment: .leading, spacing: 14) {
                // Top Filter Pills + Leave By Yellow-Vest Pill
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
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
                            "• \(isFr ? "Départ" : "Leave by") \(timeline.hardDepartureTime)",
                            theme: .yellowVest,
                            size: .md
                        )
                    }
                }

                // Phase 1: Before you ride
                if !beforeSteps.isEmpty {
                    timelinePhaseGroup(
                        title: isFr ? "Avant de partir" : "Before you ride",
                        theme: .amber,
                        steps: beforeSteps,
                        hardDepartureTime: timeline.hardDepartureTime
                    )
                }

                // Phase 2: On the road
                if !roadSteps.isEmpty {
                    timelinePhaseGroup(
                        title: isFr ? "Sur la route" : "On the road",
                        theme: .lime,
                        steps: roadSteps,
                        hardDepartureTime: timeline.hardDepartureTime
                    )
                }

                // Phase 3: After your ride
                if !afterSteps.isEmpty {
                    timelinePhaseGroup(
                        title: isFr ? "Après la sortie" : "After your ride",
                        theme: .teal,
                        steps: afterSteps,
                        hardDepartureTime: timeline.hardDepartureTime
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
        theme: LayeredTokenTheme,
        steps: [TimelineStep],
        hardDepartureTime: String
    ) -> some View {
        let tokens = CadenceChipTokens.tokens(for: theme)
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
                    timelineRow(step: step, isDepartureHighlight: isDepartureStep(step, hardDepartureTime: hardDepartureTime))
                }
            }
        }
    }

    private func isDepartureStep(_ step: TimelineStep, hardDepartureTime: String) -> Bool {
        step.isCrucialCheckpoint && (step.time == hardDepartureTime || step.category == "ride")
    }

    private func timelineRow(step: TimelineStep, isDepartureHighlight: Bool) -> some View {
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
        return HStack(alignment: .center, spacing: 11) {
            CadenceIconBadge(
                theme: isDepartureHighlight ? .yellowVest : stepTheme(step),
                systemImage: stepIcon(step),
                size: .md,
                isSelected: isDepartureHighlight
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(step.title)
                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    .foregroundStyle(CadenceColors.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if !step.location.isEmpty {
                    Text(step.location)
                        .cadenceFont(.caption, voice: .sharp, tabular: false)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .lineLimit(1)
                } else if !step.description.isEmpty {
                    Text(step.description)
                        .cadenceFont(.caption, voice: .sharp, tabular: false)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                if isDepartureHighlight {
                    Text(isFr ? "Départ" : "Leave by")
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

    private func stepTheme(_ step: TimelineStep) -> LayeredTokenTheme {
        if step.isCrucialCheckpoint { return .yellowVest }
        switch step.category {
        case "prep": return .amber
        case "nutrition": return .orange
        case "ride", "transit": return .sky
        case "office": return .teal
        default: return .greyscale
        }
    }

    private func stepIcon(_ step: TimelineStep) -> String {
        switch step.category {
        case "prep": return "house.fill"
        case "nutrition": return "fork.knife"
        case "ride", "transit": return "bicycle"
        case "office": return "flag.checkered"
        default: return "clock"
        }
    }

    // MARK: - Before You Leave Checklist

    private var checklistCard: some View {
        let items = viewModel.checklistItems
        let checkedCount = items.filter(\.checked).count
        let remainingCount = max(0, items.count - checkedCount)
        let criticalCount = items.filter(\.critical).count
        let progressFrac = items.isEmpty ? 0.0 : Double(checkedCount) / Double(items.count)

        let filtered = items.filter { item in
            if hideChecked && item.checked { return false }
            switch selectedChecklistFilter {
            case "critical": return item.critical
            case "mechanics": return item.category == "mechanics"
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
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .frame(width: 32, height: 32)
                            .background(CadenceColors.pod)
                            .clipShape(Circle())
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
                            systemImage: hideChecked ? "eye.slash" : "eye",
                            isSelected: hideChecked
                        ) {
                            hideChecked.toggle()
                        }
                    }
                }

                // Checklist Items
                VStack(spacing: 7) {
                    ForEach(filtered) { item in
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            viewModel.toggleChecklistItem(item.id)
                        } label: {
                            HStack(spacing: 11) {
                                Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 19, weight: .semibold))
                                    .foregroundStyle(item.checked ? CadenceColors.beaconGreen : CadenceColors.inkMuted.opacity(0.65))

                                Text(item.label)
                                    .cadenceFont(.body, voice: .sharp, tabular: false)
                                    .foregroundStyle(item.checked ? CadenceColors.inkMuted : CadenceColors.ink)
                                    .strikethrough(item.checked)
                                    .multilineTextAlignment(.leading)

                                Spacer(minLength: 6)

                                if item.critical && !item.checked {
                                    CadenceBadge(isFr ? "Essentiel" : "Essential", theme: .amber, size: .sm)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(minHeight: CadenceGeometry.minTouchTarget)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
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
}
