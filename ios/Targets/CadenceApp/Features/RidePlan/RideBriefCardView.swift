import SwiftUI
import CadenceCore
import CadenceDesignSystem

public struct RideBriefCardView: View {
    @Environment(CadenceAppState.self) private var appState
    @Bindable var viewModel: RidePlanViewModel
    let onSelectTab: (RidePlanTab) -> Void

    @State private var isExpanded = true
    @State private var showWhyThisScore = true
    @State private var activeReadinessAction: String? = nil
    @State private var appliedFeedback: ReadinessActionAppliedInfo? = nil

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
                        CadenceIconBadge(theme: .purple, icon: .newspaper, size: .md, shape: .rounded)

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
                            .overlay(Circle().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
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

                        if brief.conditionsSummary != nil {
                            Text(
                                brief.windTerrainAlert?.estimationNote ?? (isFr
                                    ? "Durée et heure d’arrivée estimées selon le relief et le vent prévu en terrain dégagé."
                                    : "Duration and finish time are estimated from route hills and open-air wind forecast.")
                            )
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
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
                                    let isOpen = activeReadinessAction == canonicalReadinessAction(lift.action)
                                    HStack(spacing: 5) {
                                        Text(lift.ctaLabel)
                                            .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption))
                                        CadenceKeylineIcon(isOpen ? .chevronUp : .arrowRight, size: 13)
                                    }
                                    .foregroundStyle(CadenceColors.hex("#111111"))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(CadenceColors.volt)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule().strokeBorder(
                                            yellowVest.selectedRing.opacity(isOpen ? 1.0 : 0.75),
                                            lineWidth: isOpen ? 2 : 1
                                        )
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
                                        .overlay(Circle().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 4)

                    // Guided Interactive Readiness Action Card
                    CadenceCollapsible(isOpen: activeReadinessAction != nil) {
                        if let currentAction = activeReadinessAction {
                            ReadinessActionCardView(
                                action: currentAction,
                                viewModel: viewModel,
                                brief: brief,
                                onOpenSpecs: {
                                    appState.activeSheet = .garage
                                },
                                onOpenConfigurator: {
                                    appState.activeTripId = viewModel.trip.id
                                    appState.activeSheet = .tripSetup
                                },
                                onJumpToTab: { tab in
                                    onSelectTab(tab)
                                },
                                onApplied: { info in
                                    withAnimation(CadenceMotion.standardSpring) {
                                        activeReadinessAction = nil
                                        appliedFeedback = info
                                    }
                                },
                                onClose: {
                                    withAnimation(CadenceMotion.standardSpring) {
                                        activeReadinessAction = nil
                                    }
                                }
                            )
                        }
                    }

                    // Confirmation + Undo strip after applying a readiness recommendation
                    if let feedback = appliedFeedback {
                        appliedFeedbackBanner(feedback)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    // Horizontal Scrollable Factor Breakdown Cards (Edge-to-edge scroll with 16pt leading/trailing inset)
                    CadenceCollapsible(isOpen: showWhyThisScore) {
                        VStack(alignment: .leading, spacing: 10) {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 10) {
                                    ForEach(readiness.factors.filter(\.applicable), id: \.id) { factor in
                                        factorBreakdownCard(factor)
                                    }
                                }
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 16)
                            }

                            Text(
                                isFr
                                    ? "Pondération : météo 25 · vélo & terrain 20 · effort 20 · check-list 15 · lumière 10 · arrêts 10. 75+ = prêt, 45–74 = à ajuster."
                                    : "Weighted: weather 25 · bike & terrain 20 · effort 20 · checklist 15 · daylight 10 · stops 10. 75+ is good to go, 45–74 worth a tweak."
                            )
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                            .foregroundStyle(CadenceColors.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.horizontal, -16)

                    // 3 Clean Priority Rows Directly on White Card with Right-Aligned Pill Buttons
                    if !brief.priorities.isEmpty {
                        VStack(spacing: 12) {
                            ForEach(brief.priorities) { item in
                                let target = priorityTarget(for: item)
                                HStack(alignment: .top, spacing: 12) {
                                    CadenceIconBadge(
                                        theme: LayeredTokenTheme(item.theme),
                                        icon: priorityIconName(item.iconKey),
                                        size: .md
                                    )

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.headline)
                                            .font(CadenceFonts.font(size: 13.5, weight: .semibold, voice: .rounded, relativeTo: .subheadline))
                                            .foregroundStyle(CadenceColors.ink)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(item.detail)
                                            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                                            .foregroundStyle(CadenceColors.inkMuted)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    Button {
                                        Task { @MainActor in CadenceHaptics.selection() }
                                        onSelectTab(target.tab)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Text(target.label)
                                                .font(CadenceFonts.font(size: 12, weight: .medium, voice: .rounded, relativeTo: .caption))
                                                .lineLimit(1)
                                            CadenceKeylineIcon(.arrowUpRight, size: 12)
                                        }
                                        .fixedSize(horizontal: true, vertical: false)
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

                    // Wrapping Action Pills (Consistent height, zero truncation)
                    RideBriefActionFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                        Button {
                            Task { @MainActor in CadenceHaptics.impact(.medium) }
                            appState.startLiveRide(
                                trip: viewModel.trip,
                                amenities: viewModel.combinedAmenities,
                                climbs: viewModel.detectedClimbs,
                                timeline: viewModel.timeline,
                                nutritionPhases: viewModel.nutritionPhases,
                                plannedSpeedKmH: viewModel.physics.effectiveSpeedKmH,
                                carbsPerHr: viewModel.rideBrief.carbsPerHr
                            )
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(.play, size: 13)
                                Text(
                                    appState.activeLiveRide?.trip.id == viewModel.trip.id
                                        ? (isFr ? "Reprendre" : "Resume ride")
                                        : (isFr ? "Démarrer" : "Start ride")
                                )
                                .font(CadenceFonts.font(size: 12.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                                .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(CadenceColors.hex("#111111"))
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(CadenceColors.volt)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        Button {
                            Task { @MainActor in CadenceHaptics.impact(.light) }
                            if appState.liveTimeline.isActivityActive && appState.liveTimeline.activeTripId == viewModel.trip.id {
                                appState.liveTimeline.endActivity(immediately: true)
                            } else {
                                appState.startLiveTimeline(
                                    trip: viewModel.trip,
                                    amenities: viewModel.combinedAmenities,
                                    climbs: viewModel.detectedClimbs,
                                    timeline: viewModel.timeline,
                                    nutritionPhases: viewModel.nutritionPhases,
                                    plannedSpeedKmH: viewModel.physics.effectiveSpeedKmH,
                                    carbsPerHr: viewModel.rideBrief.carbsPerHr,
                                    startAtPhase: .before
                                )
                            }
                        } label: {
                            let isThisLive = appState.liveTimeline.isActivityActive && appState.liveTimeline.activeTripId == viewModel.trip.id
                            HStack(spacing: 6) {
                                if isThisLive {
                                    BeaconDot(tone: .green, size: 7)
                                } else {
                                    CadenceKeylineIcon(.timer, size: 14)
                                }
                                Text(isThisLive ? (isFr ? "Live actif" : "Live active") : (isFr ? "Timeline live" : "Live Timeline"))
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(isThisLive ? CadenceColors.beaconGreen : CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())

                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            appState.activeTripId = viewModel.trip.id
                            appState.activeSheet = .tripSetup
                        } label: {
                            HStack(spacing: 6) {
                                CadenceKeylineIcon(.slidersHorizontal, size: 14)
                                Text(isFr ? "Configurer" : "Trip setup")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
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
                                CadenceKeylineIcon(.upload, size: 14)
                                Text(isFr ? "Exporter" : "Export & Print")
                                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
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
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 14)
                            .frame(height: 38)
                            .background(CadenceColors.pod)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            }
        }
        .onChange(of: viewModel.trip.id) { _, _ in
            activeReadinessAction = nil
            appliedFeedback = nil
        }
    }

    // MARK: - Confirmation + Undo Banner

    private func appliedFeedbackBanner(_ feedback: ReadinessActionAppliedInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                CadenceKeylineIcon(.circleCheck, size: 16)
                    .foregroundStyle(CadenceColors.beaconGreen)
                    .padding(.top, 1)

                Text(feedback.summary)
                    .font(CadenceFonts.font(size: 12.5, weight: .semibold, voice: .sharp, relativeTo: .caption))
                    .foregroundStyle(CadenceColors.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    withAnimation(CadenceMotion.snappySpring) {
                        appliedFeedback = nil
                    }
                } label: {
                    CadenceKeylineIcon(.x, size: 13)
                        .foregroundStyle(CadenceColors.inkMuted)
                        .frame(width: 24, height: 24)
                        .background(CadenceColors.card.opacity(0.8))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isFr ? "Fermer" : "Dismiss")
            }

            if feedback.jumpTab != nil || feedback.previousTrip != nil || feedback.previousBikeId != nil {
                RideBriefActionFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                    if let tab = feedback.jumpTab {
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            onSelectTab(tab)
                        } label: {
                            HStack(spacing: 4) {
                                Text(feedback.jumpLabel ?? (isFr ? "Voir" : "View"))
                                    .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                    .lineLimit(1)
                                CadenceKeylineIcon(.arrowRight, size: 11)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(CadenceColors.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CadenceColors.card)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }

                    if feedback.previousTrip != nil || feedback.previousBikeId != nil {
                        Button {
                            Task { @MainActor in CadenceHaptics.impact(.light) }
                            if let prevBikeId = feedback.previousBikeId {
                                viewModel.selectActiveBike(prevBikeId)
                            }
                            if let prevTrip = feedback.previousTrip {
                                viewModel.applyUpdatedTrip(prevTrip, refreshSectorForecast: true)
                            }
                            withAnimation(CadenceMotion.snappySpring) {
                                appliedFeedback = nil
                            }
                        } label: {
                            HStack(spacing: 4) {
                                CadenceKeylineIcon(.rotateCcw, size: 11)
                                Text(isFr ? "Annuler" : "Undo")
                                    .font(CadenceFonts.font(size: 11.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CadenceColors.card)
                            .clipShape(Capsule())
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            }
        }
        .padding(12)
        .background(CadenceColors.beaconGreen.opacity(0.11))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(CadenceColors.beaconGreen.opacity(0.32), lineWidth: 1)
        )
    }

    // MARK: - Horizontal Factor Breakdown Card (Unclipped `100`, unclipped `Adjust window →`)

    private func factorBreakdownCard(_ factor: ReadinessFactor) -> some View {
        let lost = Int(factor.pointsLost.rounded())
        let canAct = factor.applicable && factor.action != nil && factor.ctaLabel != nil && lost >= 1
        return VStack(alignment: .leading, spacing: 6) {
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

            Spacer(minLength: 6)

            if canAct {
                let targetAction = canonicalReadinessAction(factor.action ?? factor.id)
                let isSelected = activeReadinessAction == targetAction
                let yellowVest = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest)
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    triggerReadinessAction(targetAction)
                } label: {
                    HStack(spacing: 4) {
                        Text(factor.ctaLabel ?? fallbackCtaLabel(for: factor.id))
                            .font(CadenceFonts.font(size: 11, weight: .bold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(isSelected ? CadenceColors.hex("#111111") : CadenceColors.ink)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        CadenceKeylineIcon(isSelected ? .chevronUp : .arrowRight, size: 12)
                            .foregroundStyle(isSelected ? CadenceColors.hex("#111111") : CadenceColors.inkMuted)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(isSelected ? CadenceColors.volt : CadenceColors.card)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().strokeBorder(
                            isSelected ? yellowVest.selectedRing.opacity(0.85) : Color.clear,
                            lineWidth: 1.5
                        )
                    )
                }
                .buttonStyle(CadencePressScaleButtonStyle())
            }
        }
        .padding(12)
        .frame(width: 170)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
        )
    }

    // MARK: - Helpers

    private func triggerReadinessAction(_ action: String) {
        let normalized = canonicalReadinessAction(action)
        withAnimation(CadenceMotion.standardSpring) {
            if activeReadinessAction == normalized {
                activeReadinessAction = nil
            } else {
                appliedFeedback = nil
                activeReadinessAction = normalized
            }
        }
    }

    private func canonicalReadinessAction(_ raw: String) -> String {
        switch raw {
        case "effort-load", "effort-pace", "checklist", "weather-window", "bike-terrain", "daylight-window", "route-stops":
            return raw
        default:
            let lower = raw.lowercased()
            if lower.contains("bike") || lower.contains("terrain") { return "bike-terrain" }
            if lower.contains("weather") || lower.contains("window") { return "weather-window" }
            if lower.contains("light") || lower.contains("daylight") { return "daylight-window" }
            if lower.contains("pace") { return "effort-pace" }
            if lower.contains("effort") || lower.contains("load") || lower.contains("shorten") { return "effort-load" }
            if lower.contains("check") { return "checklist" }
            return "route-stops"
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

private struct RideBriefActionFlowLayout: Layout {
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
