import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RideBriefCardView: View {
    @Bindable var viewModel: RidePlanViewModel
    let onSelectTab: (RidePlanTab) -> Void

    @State private var showFactorBreakdown = false

    private var isFr: Bool { viewModel.lang == .fr }

    public init(
        viewModel: RidePlanViewModel,
        onSelectTab: @escaping (RidePlanTab) -> Void = { _ in }
    ) {
        self.viewModel = viewModel
        self.onSelectTab = onSelectTab
    }

    public var body: some View {
        let brief = viewModel.rideBrief
        let readiness = brief.readiness

        ConcentricCard {
            VStack(alignment: .leading, spacing: 14) {
                // Header: Ride Brief Badge + Readiness Verdict Pill
                HStack(spacing: 8) {
                    CadenceBadge(
                        isFr ? "Résumé de sortie" : "Ride brief",
                        theme: .purple,
                        systemImage: "sparkles",
                        size: .sm
                    )

                    Spacer()

                    CadenceBadge(
                        readiness.label,
                        theme: readinessTheme(readiness.level),
                        size: .sm
                    )
                }

                // Editorial Headline & Narrative Summary from RideBriefEngine
                VStack(alignment: .leading, spacing: 6) {
                    Text(brief.headline)
                        .font(CadenceFonts.font(size: 19, weight: .bold, voice: .rounded, relativeTo: .headline))
                        .tracking(-0.3)
                        .foregroundStyle(CadenceColors.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(brief.narrativeSummary)
                        .cadenceFont(.body, voice: .sharp, tabular: false)
                        .foregroundStyle(CadenceColors.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Optional Companion Note Pill
                if let note = brief.companionNote, !note.text.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: companionIconName(note.icon))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(CadenceChipTokens.tokens(for: LayeredTokenTheme.teal).primary)
                        Text(note.text)
                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CadenceChipTokens.tokens(for: LayeredTokenTheme.teal).surface.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                // Readiness Gauge + Tap-to-Expand 6-Factor Breakdown
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    showFactorBreakdown.toggle()
                } label: {
                    ConcentricPod(padding: 12) {
                        HStack(spacing: 14) {
                            ReadinessGaugeView(
                                score: readiness.score,
                                level: readiness.level,
                                label: readiness.label,
                                size: 88
                            )

                            VStack(alignment: .leading, spacing: 5) {
                                Text(isFr ? "INDICE DE PRÉPARATION" : "RIDE READINESS")
                                    .cadenceFont(.eyebrow)
                                    .foregroundStyle(CadenceColors.inkMuted)

                                if let lift = readiness.topLift {
                                    Text(lift.tip)
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                        .multilineTextAlignment(.leading)
                                    Text("+\(lift.gain) pts · \(isFr ? "Voir le détail" : "Tap for breakdown")")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                } else {
                                    Text(readiness.summary)
                                        .cadenceFont(.sectionHeading)
                                        .foregroundStyle(CadenceColors.ink)
                                        .multilineTextAlignment(.leading)
                                    Text(isFr ? "Voir les 6 facteurs" : "Tap for 6-factor score")
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Image(systemName: showFactorBreakdown ? "chevron.up" : "chevron.down")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(CadenceColors.inkMuted)
                        }
                    }
                }
                .buttonStyle(.plain)

                // Expandable 6-Factor Breakdown
                CadenceCollapsible(isOpen: showFactorBreakdown) {
                    VStack(spacing: 8) {
                        ForEach(readiness.factors.filter(\.applicable), id: \.id) { factor in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(factor.label)
                                        .cadenceFont(.caption, voice: .rounded)
                                        .foregroundStyle(CadenceColors.ink)
                                    Spacer()
                                    Text("\(factor.score)/100")
                                        .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                        .monospacedDigit()
                                        .foregroundStyle(factorColor(factor.score))
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(CadenceColors.chip)
                                        Capsule()
                                            .fill(factorColor(factor.score))
                                            .frame(width: geo.size.width * CGFloat(max(4, min(100, factor.score))) / 100.0)
                                    }
                                }
                                .frame(height: 5)

                                if !factor.note.isEmpty {
                                    Text(factor.note)
                                        .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(CadenceColors.pod)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }

                // 3 Clickable Priority Rows from RideBriefEngine
                if !brief.priorities.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(brief.priorities) { item in
                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                onSelectTab(targetTab(for: item))
                            } label: {
                                HStack(spacing: 12) {
                                    CadenceIconBadge(
                                        theme: LayeredTokenTheme(item.theme),
                                        systemImage: priorityIconName(item.iconKey),
                                        size: .md
                                    )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.headline)
                                            .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                            .foregroundStyle(CadenceColors.ink)
                                            .multilineTextAlignment(.leading)
                                        Text(item.detail)
                                            .cadenceFont(.caption, voice: .sharp, tabular: false)
                                            .foregroundStyle(CadenceColors.inkSecondary)
                                            .multilineTextAlignment(.leading)
                                            .lineLimit(2)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(CadenceColors.inkMuted)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(CadenceColors.pod)
                                .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
                            }
                            .buttonStyle(CadencePressScaleButtonStyle())
                        }
                    }
                }

                LaneDivider()

                // Secondary Footer Action: Share with Partner
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "Rouler à plusieurs ?" : "Riding with someone?")
                            .cadenceFont(.caption, voice: .rounded)
                            .foregroundStyle(CadenceColors.ink)
                        Text(isFr ? "Partage un lien qui s'adapte à son vélo." : "Send a link that recalibrates to their bike.")
                            .font(CadenceFonts.font(size: 11, weight: .regular, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                    Spacer(minLength: 8)
                    Button {
                        Task { @MainActor in CadenceHaptics.impact(.light) }
                        viewModel.showPartnerSync.toggle()
                        Task {
                            _ = await viewModel.createPartnerShareLink()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "person.2.fill")
                                .font(.system(size: 12.5, weight: .bold))
                            Text(isFr ? "Partager" : "Share")
                                .cadenceFont(.chip)
                        }
                        .foregroundStyle(CadenceColors.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 38)
                        .background(CadenceColors.chip)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                }
            }
        }
    }

    // MARK: - Helpers

    private func readinessTheme(_ level: ReadinessLevel) -> LayeredTokenTheme {
        switch level {
        case "good-to-go": return .emerald
        case "worth-tweak": return .amber
        default: return .rose
        }
    }

    private func factorColor(_ score: Int) -> Color {
        if score >= 75 { return CadenceColors.beaconGreen }
        if score >= 45 { return CadenceColors.beaconAmber }
        return CadenceColors.beaconRed
    }

    private func companionIconName(_ icon: RideBriefCompanionIcon) -> String {
        switch icon {
        case .wind: return "wind"
        case .flame: return "flame.fill"
        case .thermometer: return "thermometer.medium"
        case .compass: return "safari.fill"
        }
    }

    private func priorityIconName(_ icon: RideBriefPriorityIconKey) -> String {
        switch icon {
        case .lights: return "flashlight.on.fill"
        case .blocker: return "exclamationmark.triangle.fill"
        case .tyre: return "gauge.with.dots.needle.33percent"
        case .wind: return "wind"
        case .rain: return "cloud.rain.fill"
        case .sun: return "sun.max.fill"
        case .fuel: return "drop.fill"
        }
    }

    private func targetTab(for item: RideBriefPriorityItem) -> RidePlanTab {
        switch item.iconKey {
        case .fuel, .blocker:
            return .fuel
        case .wind, .rain, .sun, .tyre, .lights:
            return .weather
        }
    }
}
