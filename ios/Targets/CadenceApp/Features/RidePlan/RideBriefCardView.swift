import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RideBriefCardView: View {
    @Environment(CadenceAppState.self) private var appState
    @Bindable var viewModel: RidePlanViewModel
    let onSelectTab: (RidePlanTab) -> Void

    @State private var isExpanded = true
    @State private var showWhyThisScore = true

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
        let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)

        ConcentricCard(padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                // Header: Keyline Newspaper Badge + Ride Brief + Subtitle + Collapse Chevron
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    withAnimation(CadenceMotion.snappySpring) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 12) {
                        CadenceIconBadge(theme: .purple, icon: .newspaper, size: .md)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(isFr ? "Résumé de sortie" : "Ride brief")
                                .font(CadenceFonts.font(size: 16, weight: .semibold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(CadenceColors.ink)
                            Text("\(viewModel.trip.name) · \(brief.archetypeLabel)")
                                .font(CadenceFonts.font(size: 12.5, weight: .regular, voice: .sharp, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.inkMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        CadenceKeylineIcon(isExpanded ? .chevronUp : .chevronDown, size: 15)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .frame(width: 34, height: 34)
                            .background(CadenceColors.pod)
                            .clipShape(Circle())
                    }
                }
                .buttonStyle(.plain)

                if isExpanded {
                    // Editorial Headline (Rounded) + Narrative Summary (Sharp) + Companion Note (Sharp)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(brief.headline)
                            .font(CadenceFonts.font(size: 21, weight: .bold, voice: .rounded, relativeTo: .title3))
                            .tracking(-0.4)
                            .foregroundStyle(CadenceColors.ink)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(brief.narrativeSummary)
                            .font(CadenceFonts.font(size: 13.5, weight: .regular, voice: .sharp, relativeTo: .subheadline))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let note = brief.companionNote, !note.text.isEmpty {
                            Text(note.text)
                                .font(CadenceFonts.font(size: 13, weight: .semibold, voice: .sharp, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                    }

                    // Readiness Gauge + Inline Verdict + Volt CTA (fixed #111111 ink!) + "Why this score"
                    HStack(alignment: .center, spacing: 16) {
                        ReadinessGaugeView(
                            score: readiness.score,
                            level: readiness.level,
                            label: readiness.label,
                            size: 102
                        )

                        VStack(alignment: .leading, spacing: 6) {
                            Text(isFr ? "Prêt à partir" : "Ride readiness")
                                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .sharp, relativeTo: .caption))
                                .foregroundStyle(CadenceColors.inkMuted)

                            Text(readiness.label)
                                .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(CadenceColors.ink)

                            if let lift = readiness.topLift {
                                (Text("\(lift.tip) ")
                                    .font(CadenceFonts.font(size: 12.5, weight: .medium, voice: .sharp, relativeTo: .caption))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                 + Text("+\(lift.gain)")
                                    .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                    .foregroundStyle(CadenceColors.ink))
                                    .fixedSize(horizontal: false, vertical: true)

                                Button {
                                    Task { @MainActor in CadenceHaptics.impact(.light) }
                                    triggerReadinessAction(lift.action)
                                } label: {
                                    HStack(spacing: 5) {
                                        Text(lift.ctaLabel)
                                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                        CadenceKeylineIcon(.arrowRight, size: 13)
                                    }
                                    .foregroundStyle(CadenceColors.hex("#111111"))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(CadenceColors.volt)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule().strokeBorder(yellowVest.selectedRing.opacity(0.75), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(CadencePressScaleButtonStyle())
                                .padding(.top, 2)
                            }

                            Button {
                                Task { @MainActor in CadenceHaptics.selection() }
                                withAnimation(CadenceMotion.standardSpring) {
                                    showWhyThisScore.toggle()
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Text(isFr ? "Détail du score" : "Why this score")
                                        .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                    CadenceKeylineIcon(.chevronDown, size: 13)
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                        .rotationEffect(.degrees(showWhyThisScore ? 180 : 0))
                                        .frame(width: 20, height: 20)
                                        .background(CadenceColors.pod)
                                        .clipShape(Circle())
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 4)

                    // Horizontal Scrollable Factor Breakdown Cards (No clipping, exact web layout)
                    CadenceCollapsible(isOpen: showWhyThisScore) {
                        VStack(alignment: .leading, spacing: 10) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 10) {
                                    ForEach(readiness.factors.filter(\.applicable), id: \.id) { factor in
                                        factorBreakdownCard(factor)
                                    }
                                }
                            }

                            Text(
                                isFr
                                    ? "Pondération : météo 25 · vélo & terrain 20 · effort 20 · check-list 15 · lumière 10 · arrêts 10. 75+ = prêt, 45–74 = à ajuster."
                                    : "Weighted: weather 25 · bike & terrain 20 · effort 20 · checklist 15 · daylight 10 · stops 10. 75+ is good to go, 45–74 worth a tweak."
                            )
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    // 3 Clean Priority Rows Directly on White Card with Right-Aligned Pill Buttons
                    if !brief.priorities.isEmpty {
                        VStack(spacing: 12) {
                            ForEach(brief.priorities) { item in
                                let target = priorityTarget(for: item)
                                HStack(alignment: .center, spacing: 12) {
                                    CadenceIconBadge(
                                        theme: LayeredTokenTheme(item.theme),
                                        icon: priorityIconName(item.iconKey),
                                        size: .md
                                    )

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.headline)
                                            .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                            .foregroundStyle(CadenceColors.ink)
                                            .lineLimit(2)
                                        Text(item.detail)
                                            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                                            .foregroundStyle(CadenceColors.inkMuted)
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Button {
                                        Task { @MainActor in CadenceHaptics.selection() }
                                        onSelectTab(target.tab)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Text(target.label)
                                                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                                            CadenceKeylineIcon(.arrowUpRight, size: 12)
                                        }
                                        .foregroundStyle(CadenceColors.inkSecondary)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(CadenceColors.pod)
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(CadencePressScaleButtonStyle())
                                }
                            }
                        }
                        .padding(.top, 4)
                    }

                    LaneDivider()
                        .padding(.vertical, 2)

                    // Dual Footer Pills: Trip Setup + Share with Partner
                    HStack(spacing: 10) {
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            appState.activeTripId = viewModel.trip.id
                            appState.activeSheet = .tripSetup
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(.slidersHorizontal, size: 14)
                                Text(isFr ? "Configurer" : "Trip setup")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            }
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        Button {
                            Task { @MainActor in CadenceHaptics.impact(.light) }
                            appState.activeTripId = viewModel.trip.id
                            appState.activeTripAmenities = viewModel.combinedAmenities
                            appState.activeSheet = .exportSheet
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 13, weight: .semibold))
                                Text(isFr ? "Exporter" : "Export & Print")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            }
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        Button {
                            Task { @MainActor in CadenceHaptics.impact(.light) }
                            viewModel.showPartnerSync.toggle()
                            Task { _ = await viewModel.createPartnerShareLink() }
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(.link2, size: 14)
                                Text(isFr ? "Partager" : "Share with partner")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                            }
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    // MARK: - Horizontal Factor Breakdown Card (Unclipped `100`, unclipped `Adjust window →`)

    private func factorBreakdownCard(_ factor: ReadinessFactor) -> some View {
        let lost = Int(factor.pointsLost.rounded())
        let canAct = factor.applicable && factor.action != nil && factor.ctaLabel != nil && lost >= 1
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(factor.label)
                    .font(CadenceFonts.font(size: 12, weight: .semibold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.inkSecondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("\(factor.score)")
                    .font(CadenceFonts.font(size: 14, weight: .bold, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    .foregroundStyle(CadenceColors.ink)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CadenceColors.chip)
                    Capsule()
                        .fill(factorColor(factor.score))
                        .frame(width: geo.size.width * CGFloat(max(6, min(100, factor.score))) / 100.0)
                }
            }
            .frame(height: 5)

            HStack(alignment: .top, spacing: 6) {
                Text(factor.note)
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 2)
                if lost >= 1 {
                    Text("−\(lost)")
                        .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                        .foregroundStyle(CadenceColors.inkMuted)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }

            Spacer(minLength: 4)

            if canAct {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    triggerReadinessAction(factor.action ?? factor.id)
                } label: {
                    HStack(spacing: 4) {
                        Text(factor.ctaLabel ?? fallbackCtaLabel(for: factor.id))
                            .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.ink)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        CadenceKeylineIcon(.arrowRight, size: 12)
                            .foregroundStyle(CadenceColors.inkMuted)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(CadenceColors.card)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        }
        .padding(12)
        .frame(width: 174)
        .frame(minHeight: 132, alignment: .topLeading)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    // MARK: - Helpers

    private func triggerReadinessAction(_ action: String) {
        let lower = action.lowercased()
        if lower.contains("bike") || lower.contains("terrain") {
            appState.activeSheet = .garage
        } else if lower.contains("weather") || lower.contains("window") || lower.contains("effort") || lower.contains("pace") || lower.contains("light") {
            onSelectTab(.weather)
        } else if lower.contains("route") || lower.contains("stop") || lower.contains("water") || lower.contains("fuel") {
            onSelectTab(.fuel)
        } else if lower.contains("shift") || lower.contains("setup") {
            appState.activeTripId = viewModel.trip.id
            appState.activeSheet = .tripSetup
        } else {
            onSelectTab(.schedule)
        }
    }

    private func fallbackCtaLabel(for factorId: String) -> String {
        switch factorId {
        case "weather": return isFr ? "Voir météo" : "Adjust window"
        case "terrain", "bike": return isFr ? "Changer vélo" : "Switch bike"
        case "effort": return isFr ? "Régler allure" : "Tune pace"
        case "checklist": return isFr ? "Check-list" : "Check gear"
        case "light": return isFr ? "Voir lumière" : "Check lights"
        default: return isFr ? "Voir arrêts" : "Check stops"
        }
    }

    private func factorColor(_ score: Int) -> Color {
        if score >= 75 { return CadenceColors.beaconGreen }
        if score >= 45 { return CadenceColors.beaconAmber }
        return CadenceColors.beaconRed
    }

    private func priorityIconName(_ icon: RideBriefPriorityIconKey) -> CadenceIconName {
        switch icon {
        case .lights: return .moon
        case .blocker: return .triangleAlert
        case .tyre: return .gauge
        case .wind: return .wind
        case .rain: return .cloudRain
        case .sun: return .sun
        case .fuel: return .utensils
        }
    }

    private func priorityTarget(for item: RideBriefPriorityItem) -> (tab: RidePlanTab, label: String) {
        switch item.iconKey {
        case .lights, .tyre:
            return (.schedule, isFr ? "Check-list" : "Checklist")
        case .fuel, .blocker:
            return (.fuel, isFr ? "Nutrition" : "Fuel")
        case .wind, .rain, .sun:
            return (.weather, isFr ? "Météo" : "Weather")
        }
    }
}
