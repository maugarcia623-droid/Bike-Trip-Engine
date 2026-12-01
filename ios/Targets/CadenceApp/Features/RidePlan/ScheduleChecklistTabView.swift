import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct ScheduleChecklistTabView: View {
    @Bindable var viewModel: RidePlanViewModel
    private var isFr: Bool { viewModel.lang == .fr }

    public var body: some View {
        VStack(spacing: 16) {
            reverseTimelineCard
            checklistCard
        }
    }

    // MARK: - Reverse Timeline

    private var reverseTimelineCard: some View {
        let timeline = viewModel.timeline
        return CadenceCard(
            title: isFr ? "Programme à rebours" : "Reverse schedule",
            subtitle: isFr
                ? "Pars à \(timeline.hardDepartureTime) pour arriver à \(timeline.gateArrivalTime)."
                : "Leave by \(timeline.hardDepartureTime) to arrive at \(timeline.gateArrivalTime).",
            headerIcon: { Image(systemName: "clock.fill") },
            badge: {
                CadenceBadge(
                    "\(isFr ? "Départ" : "Leave by") \(timeline.hardDepartureTime)",
                    theme: .yellowVest,
                    size: .sm
                )
            }
        ) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(timeline.steps.enumerated()), id: \.element.id) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(spacing: 0) {
                            CadenceIconBadge(
                                theme: stepTheme(step),
                                systemImage: stepIcon(step),
                                size: .spine,
                                isSelected: step.isCrucialCheckpoint,
                                solidBacker: true
                            )
                            if index < timeline.steps.count - 1 {
                                LaneSpine()
                                    .frame(minHeight: 24)
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(step.time)
                                    .cadenceFont(.sectionHeading)
                                    .foregroundStyle(CadenceColors.ink)
                                if let dur = step.formattedDuration, !dur.isEmpty {
                                    Text("· \(dur)")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                            }
                            Text(step.title)
                                .cadenceFont(.sectionHeading)
                                .foregroundStyle(CadenceColors.ink)
                            if !step.description.isEmpty {
                                Text(step.description)
                                    .cadenceFont(.caption, voice: .sharp)
                                    .foregroundStyle(CadenceColors.inkSecondary)
                            }
                        }
                        .padding(.bottom, index < timeline.steps.count - 1 ? 14 : 0)

                        Spacer()
                    }
                }
            }
        }
    }

    private func stepTheme(_ step: TimelineStep) -> LayeredTokenTheme {
        if step.isCrucialCheckpoint { return .yellowVest }
        switch step.category {
        case "prep", "nutrition": return .amber
        case "ride", "transit": return .sky
        case "office": return .emerald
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

    // MARK: - Pre-Flight Checklist

    private var checklistCard: some View {
        let items = viewModel.checklistItems
        let checkedCount = items.filter(\.checked).count

        return CadenceCard(
            title: isFr ? "Check-list avant départ" : "Before you ride",
            subtitle: isFr
                ? "\(checkedCount) sur \(items.count) cochés"
                : "\(checkedCount) of \(items.count) checked",
            headerIcon: { Image(systemName: "checklist") }
        ) {
            VStack(spacing: 8) {
                ForEach(items) { item in
                    Button {
                        Task { @MainActor in
                            CadenceHaptics.selection()
                        }
                        viewModel.toggleChecklistItem(item.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(item.checked ? CadenceColors.beaconGreen : CadenceColors.inkMuted)

                            Text(item.label)
                                .cadenceFont(.body, voice: .sharp, tabular: false)
                                .foregroundStyle(item.checked ? CadenceColors.inkMuted : CadenceColors.ink)
                                .strikethrough(item.checked)
                                .multilineTextAlignment(.leading)

                            Spacer()

                            if item.critical {
                                CadenceBadge(isFr ? "Clé" : "Key", theme: .amber, size: .sm)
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
        }
    }
}
