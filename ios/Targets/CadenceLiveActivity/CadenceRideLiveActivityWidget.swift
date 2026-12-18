import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents
import CadenceDesignSystem

// MARK: - Semantic Cue Palette

private struct CueVisualStyle {
    let accent: Color
    let pillBg: Color
    let icon: CadenceIconName

    static func style(for kind: RideActivityCueKind) -> CueVisualStyle {
        switch kind {
        case .fuel:
            return CueVisualStyle(accent: Color(hex: "#F6F9A5"), pillBg: Color(hex: "#232300"), icon: .flame)
        case .hydration:
            return CueVisualStyle(accent: Color(hex: "#62BDF3"), pillBg: Color(hex: "#082F49"), icon: .droplet)
        case .waterStop:
            return CueVisualStyle(accent: Color(hex: "#38BDF8"), pillBg: Color(hex: "#082F49"), icon: .droplets)
        case .bakeryStop:
            return CueVisualStyle(accent: Color(hex: "#FDBA74"), pillBg: Color(hex: "#3B1A00"), icon: .baguette)
        case .breakfast:
            return CueVisualStyle(accent: Color(hex: "#FDBA74"), pillBg: Color(hex: "#3B1A00"), icon: .coffee)
        case .wakeUp:
            return CueVisualStyle(accent: Color(hex: "#D8B4FE"), pillBg: Color(hex: "#25103C"), icon: .alarmClock)
        case .prep:
            return CueVisualStyle(accent: Color(hex: "#D8B4FE"), pillBg: Color(hex: "#25103C"), icon: .clipboardCheck)
        case .readyToRide:
            return CueVisualStyle(accent: Color(hex: "#F2F455"), pillBg: Color(hex: "#232300"), icon: .bikeFast)
        case .climb:
            return CueVisualStyle(accent: Color(hex: "#FDE047"), pillBg: Color(hex: "#2E2200"), icon: .mountain)
        case .offRoute:
            return CueVisualStyle(accent: Color(hex: "#FFA6AB"), pillBg: Color(hex: "#39000B"), icon: .triangleAlert)
        case .shower:
            return CueVisualStyle(accent: Color(hex: "#D8B4FE"), pillBg: Color(hex: "#25103C"), icon: .sparkles)
        case .recovery:
            return CueVisualStyle(accent: Color(hex: "#FDBA74"), pillBg: Color(hex: "#3B1A00"), icon: .utensils)
        case .hotel:
            return CueVisualStyle(accent: Color(hex: "#FCD34D"), pillBg: Color(hex: "#2E1A04"), icon: .luggage)
        case .complete:
            return CueVisualStyle(accent: Color(hex: "#AAD28A"), pillBg: Color(hex: "#0F1F00"), icon: .flag)
        }
    }

    static func confirmationAccent(for confirmation: RideActivityConfirmation) -> Color {
        if confirmation.isSnoozed {
            return Color(hex: "#F97316")
        }
        if confirmation.isSkipped {
            return Color(hex: "#FFA6AB")
        }
        return style(for: confirmation.cueKind).accent
    }

    static func confirmationLeadingIcon(for confirmation: RideActivityConfirmation) -> CadenceIconName {
        if confirmation.isSnoozed {
            return .skipForward
        }
        if confirmation.isSkipped {
            return .octagonX
        }
        return .circleCheck
    }

    static func promptPillTextColor(for kind: RideActivityCueKind) -> Color {
        switch kind {
        case .hydration, .waterStop:
            return Color(hex: "#91D2FC")
        default:
            return style(for: kind).accent
        }
    }

    static func promptPillBgColor(for kind: RideActivityCueKind) -> Color {
        switch kind {
        case .hydration, .waterStop:
            return Color(hex: "#001E2F")
        default:
            return style(for: kind).pillBg
        }
    }

    static func confirmationRightIcon(for kind: RideActivityCueKind) -> CadenceIconName {
        switch kind {
        case .hydration, .waterStop:
            return .bottle
        default:
            return style(for: kind).icon
        }
    }
}

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Live Activity Widget

struct CadenceRideLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CadenceRideActivityAttributes.self) { context in
            LockScreenRideBannerView(
                attributes: context.attributes,
                state: context.state
            )
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.white)
            .widgetURL(URL(string: "cadence://live-ride/\(context.attributes.tripId)"))
        } dynamicIsland: { context in
            let style = CueVisualStyle.style(for: context.state.cueKind)
            let confirmation = context.state.confirmation
            let showUserPrompt = (confirmation == nil) && context.state.isActionPrompt
            let usesFullWidthBottomBanner = (confirmation != nil) || showUserPrompt

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if !usesFullWidthBottomBanner {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                CadenceKeylineIcon(style.icon, size: 15)
                                    .foregroundStyle(style.accent)
                                Text(context.state.cueBadgeTitle)
                                    .font(CadenceFonts.font(size: 16.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                    .foregroundStyle(style.accent)
                                    .lineLimit(1)
                            }

                            if let pill = context.state.statusPillText, !pill.isEmpty {
                                Text(pill.uppercased())
                                    .font(CadenceFonts.font(size: 8.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                    .foregroundStyle(style.accent)
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 1.5)
                                    .background(style.pillBg)
                                    .clipShape(Capsule())
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.leading, 6)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    if !usesFullWidthBottomBanner {
                        VStack(alignment: .trailing, spacing: 2) {
                            BoundedCountdownView(
                                state: context.state,
                                accent: style.accent,
                                fontSize: 16.5,
                                timerWidth: 50
                            )
                            Text(context.state.distanceDisplay)
                                .font(CadenceFonts.font(size: 10.5, weight: .regular, voice: .rounded, relativeTo: .caption2, tabular: true))
                                .foregroundStyle(Color.white.opacity(0.64))
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .padding(.trailing, 6)
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
                    if let confirmation {
                        ConfirmationBannerContentView(confirmation: confirmation)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                    } else if showUserPrompt {
                        UserPromptBannerContentView(state: context.state)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                    } else {
                        VStack(spacing: 4) {
                            // Row 1 (~22pt): Cue Headline + Next Preview
                            CueHeadlineRow(state: context.state)

                            // Row 2 (21pt): Sliding Left-to-Right Phase Track (Active ~72% + Next Peek ~26%)
                            SlidingPhaseTrackView(state: context.state)

                            // Row 3 (34pt): Unclipped CTA Buttons inset concentrically inside 44pt corner radius
                            LiveActivityActionRow(state: context.state, buttonHeight: 34)
                                .padding(.horizontal, 12)
                                .padding(.top, 1)
                        }
                        .padding(.horizontal, 6)
                    }
                }
            } compactLeading: {
                if let confirmation {
                    let confColor = CueVisualStyle.confirmationAccent(for: confirmation)
                    HStack(spacing: 4) {
                        CadenceKeylineIcon(CueVisualStyle.confirmationLeadingIcon(for: confirmation), size: 14)
                            .foregroundStyle(confColor)
                        Text(
                            confirmation.isSnoozed
                                ? "+5m"
                                : (confirmation.isSkipped
                                    ? (context.state.langRaw == "fr" ? "Passé" : "Skipped")
                                    : (context.state.langRaw == "fr" ? "Noté" : "Logged"))
                        )
                        .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(confColor)
                        .lineLimit(1)
                    }
                    .fixedSize()
                } else {
                    Text(context.state.compactLeadingLabel)
                        .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(style.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize()
                }
            } compactTrailing: {
                if let confirmation {
                    let confColor = CueVisualStyle.confirmationAccent(for: confirmation)
                    CadenceKeylineIcon(CueVisualStyle.confirmationRightIcon(for: confirmation.cueKind), size: 15)
                        .foregroundStyle(confColor)
                } else {
                    HStack(spacing: 5) {
                        BoundedCountdownView(
                            state: context.state,
                            accent: style.accent,
                            fontSize: 14.5,
                            timerWidth: 44
                        )
                        CadenceKeylineIcon(style.icon, size: 15)
                            .foregroundStyle(style.accent)
                    }
                    .fixedSize()
                }
            } minimal: {
                if let confirmation {
                    let confColor = CueVisualStyle.confirmationAccent(for: confirmation)
                    CadenceKeylineIcon(CueVisualStyle.confirmationLeadingIcon(for: confirmation), size: 15)
                        .foregroundStyle(confColor)
                } else {
                    CadenceKeylineIcon(style.icon, size: 15)
                        .foregroundStyle(style.accent)
                }
            }
            .widgetURL(URL(string: "cadence://live-ride/\(context.attributes.tripId)"))
            .keylineTint(confirmation.map { CueVisualStyle.confirmationAccent(for: $0) } ?? style.accent)
        }
    }
}

// MARK: - User Prompt Banner (Figma 291:446)

private struct UserPromptBannerContentView: View {
    let state: CadenceRideActivityAttributes.ContentState

    var body: some View {
        let style = CueVisualStyle.style(for: state.cueKind)
        let pillBg = CueVisualStyle.promptPillBgColor(for: state.cueKind)
        let pillFg = CueVisualStyle.promptPillTextColor(for: state.cueKind)
        let pillLabel = (state.statusPillText?.isEmpty == false)
            ? state.statusPillText!.uppercased()
            : (state.langRaw == "fr" ? "MAINT." : "NOW")
        let titleLabel = (state.promptTitle?.isEmpty == false)
            ? state.promptTitle!
            : state.cueHeadline

        HStack(spacing: 10) {
            // Left circular Defer / Snooze button (48×48, Figma 291:472)
            Button(intent: CadenceSnoozeCueIntent()) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#3B1A00"))
                        .frame(width: 48, height: 48)

                    SnoozeSkipForwardGlyph(size: 24)
                }
            }
            .buttonStyle(.plain)

            // Prompt Pill ("NOW") + Action Title ("1 sip" / "Medjool Dates" / etc.)
            VStack(alignment: .leading, spacing: 4) {
                Text(pillLabel)
                    .font(CadenceFonts.font(size: 9, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                    .foregroundStyle(pillFg)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(pillBg)
                    .clipShape(Capsule())

                Text(titleLabel)
                    .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline, tabular: true))
                    .foregroundStyle(style.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Secondary Skip circle button (48×48, Figma 291:464)
            Button(intent: CadenceSecondaryCueIntent()) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#39000B"))
                        .frame(width: 48, height: 48)

                    CadenceKeylineIcon(.x, size: 22, strokeWidth: 3.0)
                        .foregroundStyle(Color(hex: "#FFA6AB"))
                }
            }
            .buttonStyle(.plain)

            // Primary Taken / Done circle button (48×48, Figma 291:468)
            Button(intent: CadencePrimaryCueIntent()) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#0F1F00"))
                        .frame(width: 48, height: 48)

                    CadenceKeylineIcon(.check, size: 22, strokeWidth: 3.0)
                        .foregroundStyle(Color(hex: "#AAD28A"))
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 54)
    }
}

/// Exact Keyline Duotone `skip-forward` glyph matching Figma 291:485 (`#FFBA98` triangle + `#F97316` bar).
private struct SnoozeSkipForwardGlyph: View {
    let size: CGFloat

    var body: some View {
        let layers = CadenceKeylineIcon.layers(for: .skipForward)
        ZStack {
            if let triangle = layers.first {
                GeometryReader { geo in
                    CadenceSvgPathParser.parse(triangle.d, in: CGRect(origin: .zero, size: geo.size))
                        .fill(Color(hex: "#FFBA98"))
                }
            }
            if layers.count > 1 {
                let bar = layers[1]
                GeometryReader { geo in
                    CadenceSvgPathParser.parse(bar.d, in: CGRect(origin: .zero, size: geo.size))
                        .stroke(
                            Color(hex: "#F97316"),
                            style: StrokeStyle(lineWidth: max(2.2, (size / 24.0) * 2.4), lineCap: .round, lineJoin: .round)
                        )
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Confirmation Banner (Figma 273:9088)

private struct ConfirmationBannerContentView: View {
    let confirmation: RideActivityConfirmation

    var body: some View {
        let accent = CueVisualStyle.confirmationAccent(for: confirmation)
        let rightIcon = CueVisualStyle.confirmationRightIcon(for: confirmation.cueKind)

        HStack(spacing: 12) {
            if confirmation.isSnoozed {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#3B1A00"))
                        .frame(width: 44, height: 44)
                    SnoozeSkipForwardGlyph(size: 22)
                }
            } else {
                CadenceKeylineIcon(CueVisualStyle.confirmationLeadingIcon(for: confirmation), size: 42)
                    .foregroundStyle(accent)
            }

            Text(confirmation.title)
                .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                .foregroundStyle(accent)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 8)

            CadenceKeylineIcon(rightIcon, size: 42)
                .foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 54)
    }
}

// MARK: - Lock Screen Banner

private struct LockScreenRideBannerView: View {
    let attributes: CadenceRideActivityAttributes
    let state: CadenceRideActivityAttributes.ContentState

    var body: some View {
        let style = CueVisualStyle.style(for: state.cueKind)

        if let confirmation = state.confirmation {
            ConfirmationBannerContentView(confirmation: confirmation)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.black)
        } else if state.isActionPrompt {
            UserPromptBannerContentView(state: state)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color.black)
        } else {
            VStack(spacing: 5) {
                // Top Row: [Icon+Title / NOW] --- [Semantic Route Trace] --- [00:00 / 12.5 km]
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(style.icon, size: 16)
                                .foregroundStyle(style.accent)
                            Text(state.cueBadgeTitle)
                                .font(CadenceFonts.font(size: 18, weight: .bold, voice: .rounded, relativeTo: .headline))
                                .foregroundStyle(style.accent)
                                .lineLimit(1)
                        }

                        if let pill = state.statusPillText, !pill.isEmpty {
                            Text(pill.uppercased())
                                .font(CadenceFonts.font(size: 9, weight: .bold, voice: .rounded, relativeTo: .caption2))
                                .foregroundStyle(style.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(style.pillBg)
                                .clipShape(Capsule())
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)

                    MiniRouteSilhouetteView(
                        points: attributes.routeSilhouette,
                        progress: state.routeProgress,
                        accentColor: style.accent,
                        isOffRoute: state.cueKind == .offRoute
                    )
                    .frame(height: 36)
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .trailing, spacing: 3) {
                        BoundedCountdownView(
                            state: state,
                            accent: style.accent,
                            fontSize: 18,
                            timerWidth: 54
                        )
                        Text(state.distanceDisplay)
                            .font(CadenceFonts.font(size: 11.5, weight: .regular, voice: .rounded, relativeTo: .caption, tabular: true))
                            .foregroundStyle(Color.white.opacity(0.64))
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .frame(height: 38)

                CueHeadlineRow(state: state)
                SlidingPhaseTrackView(state: state)
                LiveActivityActionRow(state: state, buttonHeight: 36)
                    .padding(.top, 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(Color.black)
        }
    }
}

// MARK: - Bounded Countdown (Prevents Dynamic Island Width Stretching)

private struct BoundedCountdownView: View {
    let state: CadenceRideActivityAttributes.ContentState
    let accent: Color
    let fontSize: CGFloat
    let timerWidth: CGFloat

    var body: some View {
        if state.isDueNow {
            Text("00:00")
                .font(CadenceFonts.font(size: fontSize, weight: .semibold, voice: .rounded, relativeTo: .headline, tabular: true))
                .foregroundStyle(accent)
                .fixedSize()
        } else if state.isPaused, let paused = state.pausedCountdownText {
            Text(paused)
                .font(CadenceFonts.font(size: fontSize, weight: .semibold, voice: .rounded, relativeTo: .headline, tabular: true))
                .foregroundStyle(Color.white.opacity(0.7))
                .fixedSize()
        } else if let target = state.targetDate, target > Date() {
            if target.timeIntervalSinceNow >= 3540 {
                Text(state.compactCountdownFallback ?? Self.shortHoursMinutes(target))
                    .font(CadenceFonts.font(size: fontSize, weight: .semibold, voice: .rounded, relativeTo: .headline, tabular: true))
                    .foregroundStyle(accent)
                    .fixedSize()
            } else {
                Text(timerInterval: Date()...target, countsDown: true)
                    .font(CadenceFonts.font(size: fontSize, weight: .semibold, voice: .rounded, relativeTo: .headline, tabular: true))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: timerWidth, alignment: .trailing)
            }
        } else if let fallback = state.compactCountdownFallback, !fallback.isEmpty {
            Text(fallback)
                .font(CadenceFonts.font(size: fontSize, weight: .semibold, voice: .rounded, relativeTo: .headline, tabular: true))
                .foregroundStyle(accent)
                .fixedSize()
        } else {
            Text("00:00")
                .font(CadenceFonts.font(size: fontSize, weight: .semibold, voice: .rounded, relativeTo: .headline, tabular: true))
                .foregroundStyle(accent)
                .fixedSize()
        }
    }

    private static func shortHoursMinutes(_ target: Date) -> String {
        let totalMin = max(1, Int(target.timeIntervalSinceNow / 60))
        let h = totalMin / 60
        let m = totalMin % 60
        return String(format: "%dh%02d", h, m)
    }
}

private struct CueHeadlineRow: View {
    let state: CadenceRideActivityAttributes.ContentState

    private var isFr: Bool { state.langRaw == "fr" }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Text(state.cueHeadline)
                .font(CadenceFonts.font(size: 15.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .trailing, spacing: 0) {
                Text(isFr ? "Suivant :" : "Next :")
                    .font(CadenceFonts.font(size: 9.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(.white)
                Text(state.nextPreviewLabel)
                    .font(CadenceFonts.font(size: 9.5, weight: .medium, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(Color.white.opacity(0.74))
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }
}

private struct MiniRouteSilhouetteView: View {
    let points: [RouteSilhouettePoint]
    let progress: Double
    let accentColor: Color
    let isOffRoute: Bool

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)
            let pts = normalizedCGPoints(width: w, height: h)
            let riderPt = interpolatedPoint(in: pts, progress: min(1.0, max(0.0, progress)))
            let traceColor = isOffRoute ? Color(hex: "#FB7185") : accentColor
            let dotColor = isOffRoute ? Color(hex: "#FFA6AB") : accentColor

            ZStack {
                if pts.count >= 2 {
                    Path { path in
                        path.move(to: pts[0])
                        for pt in pts.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(
                        traceColor.opacity(0.32),
                        style: StrokeStyle(lineWidth: 2.0, lineCap: .round, lineJoin: .round)
                    )

                    Circle()
                        .fill(dotColor.opacity(0.32))
                        .frame(width: 11, height: 11)
                        .position(riderPt)

                    Circle()
                        .fill(dotColor)
                        .frame(width: 5.5, height: 5.5)
                        .position(riderPt)
                }
            }
        }
    }

    private func normalizedCGPoints(width: CGFloat, height: CGFloat) -> [CGPoint] {
        let insetX: CGFloat = 4
        let insetY: CGFloat = 3
        let usableW = max(1, width - insetX * 2)
        let usableH = max(1, height - insetY * 2)

        return points.map { pt in
            CGPoint(
                x: insetX + CGFloat(pt.x) * usableW,
                y: insetY + CGFloat(1.0 - pt.y) * usableH
            )
        }
    }

    private func interpolatedPoint(in pts: [CGPoint], progress: Double) -> CGPoint {
        guard !pts.isEmpty else { return .zero }
        if pts.count == 1 { return pts[0] }
        let scaled = progress * Double(pts.count - 1)
        let idx = min(pts.count - 2, max(0, Int(floor(scaled))))
        let t = CGFloat(scaled - Double(idx))
        let a = pts[idx]
        let b = pts[idx + 1]
        return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

// MARK: - Sliding Left-to-Right Phase Track (Matches Figma 272:8978)

private struct SlidingPhaseTrackView: View {
    let state: CadenceRideActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 6) {
            switch state.phase {
            case .before:
                PhaseSegmentCapsule(
                    leadingIcon: .sunHorizon,
                    bgColor: Color(hex: "#25103C"),
                    accentColor: Color(hex: "#C084FC"),
                    haloColor: Color(hex: "#3B1760"),
                    activeCircleColor: Color(hex: "#E9D5FF"),
                    activeIconColor: Color(hex: "#3B0764"),
                    dots: state.beforeDots,
                    expands: true
                )
                PhaseSegmentCapsule(
                    leadingIcon: .bike,
                    bgColor: Color(hex: "#062624"),
                    accentColor: Color(hex: "#2DD4BF"),
                    haloColor: Color(hex: "#0F3D39"),
                    activeCircleColor: Color(hex: "#99F6E4"),
                    activeIconColor: Color(hex: "#064E3B"),
                    dots: Array(state.duringDots.prefix(1)),
                    expands: false
                )
                .frame(width: 74)

            case .during:
                PhaseSegmentCapsule(
                    leadingIcon: .bike,
                    bgColor: Color(hex: "#062624"),
                    accentColor: Color(hex: "#2DD4BF"),
                    haloColor: Color(hex: "#0F3D39"),
                    activeCircleColor: Color(hex: "#99F6E4"),
                    activeIconColor: Color(hex: "#064E3B"),
                    dots: state.duringDots,
                    expands: true
                )
                if state.hasAfterPhase && !state.afterDots.isEmpty {
                    PhaseSegmentCapsule(
                        leadingIcon: .flag,
                        bgColor: Color(hex: "#2E1A04"),
                        accentColor: Color(hex: "#F59E0B"),
                        haloColor: Color(hex: "#4A2906"),
                        activeCircleColor: Color(hex: "#FDE68A"),
                        activeIconColor: Color(hex: "#451A03"),
                        dots: Array(state.afterDots.prefix(1)),
                        expands: false
                    )
                    .frame(width: 74)
                }

            case .after:
                PhaseSegmentCapsule(
                    leadingIcon: .bike,
                    bgColor: Color(hex: "#062624"),
                    accentColor: Color(hex: "#2DD4BF"),
                    haloColor: Color(hex: "#0F3D39"),
                    activeCircleColor: Color(hex: "#99F6E4"),
                    activeIconColor: Color(hex: "#064E3B"),
                    dots: [RideActivityMilestoneDot(id: "done-stub", kind: .fuel, state: .done)],
                    expands: false
                )
                .frame(width: 54)

                PhaseSegmentCapsule(
                    leadingIcon: .flag,
                    bgColor: Color(hex: "#2E1A04"),
                    accentColor: Color(hex: "#F59E0B"),
                    haloColor: Color(hex: "#4A2906"),
                    activeCircleColor: Color(hex: "#FDE68A"),
                    activeIconColor: Color(hex: "#451A03"),
                    dots: state.afterDots,
                    expands: true
                )
            }
        }
        .frame(height: 21)
    }
}

private struct PhaseSegmentCapsule: View {
    let leadingIcon: CadenceIconName
    let bgColor: Color
    let accentColor: Color
    let haloColor: Color
    let activeCircleColor: Color
    let activeIconColor: Color
    let dots: [RideActivityMilestoneDot]
    let expands: Bool

    var body: some View {
        ZStack {
            Capsule()
                .fill(bgColor)
                .frame(height: 15)

            HStack(spacing: 0) {
                CadenceKeylineIcon(leadingIcon, size: 11)
                    .foregroundStyle(accentColor)
                    .padding(.trailing, 8)

                HStack(spacing: 0) {
                    ForEach(Array(dots.enumerated()), id: \.element.id) { index, dot in
                        if index > 0 {
                            Spacer(minLength: 4)
                        }
                        milestoneDotView(dot)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 8)
        }
        .frame(height: 21)
        .frame(maxWidth: expands ? .infinity : nil)
    }

    @ViewBuilder
    private func milestoneDotView(_ dot: RideActivityMilestoneDot) -> some View {
        switch dot.state {
        case .active:
            let style = CueVisualStyle.style(for: dot.kind)
            ZStack {
                Circle()
                    .fill(haloColor)
                    .frame(width: 21, height: 21)
                Circle()
                    .fill(activeCircleColor)
                    .frame(width: 16, height: 16)
                CadenceKeylineIcon(style.icon, size: 10)
                    .foregroundStyle(activeIconColor)
            }
        case .done:
            Circle()
                .fill(accentColor)
                .frame(width: 11, height: 11)
        case .upcoming:
            Circle()
                .fill(accentColor.opacity(0.32))
                .frame(width: 11, height: 11)
        case .skipped:
            Circle()
                .strokeBorder(Color(hex: "#FFA6AB").opacity(0.7), lineWidth: 1.5)
                .frame(width: 11, height: 11)
        }
    }
}

private struct LiveActivityActionRow: View {
    let state: CadenceRideActivityAttributes.ContentState
    var buttonHeight: CGFloat = 37

    var body: some View {
        HStack(spacing: 10) {
            Button(intent: CadenceLeftControlIntent()) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "#4A4A4C"))
                        .frame(width: buttonHeight, height: buttonHeight)

                    switch state.leftAction {
                    case .pause:
                        Image(systemName: "pause.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color.white.opacity(0.85))
                    case .resume:
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Color(hex: "#F2F455"))
                    case .delayTenMin:
                        Text("+10m")
                            .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(.white)
                    case .dismiss:
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .buttonStyle(.plain)

            Button(intent: CadenceSecondaryCueIntent()) {
                Text(state.secondaryButtonTitle)
                    .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(Color(hex: "#FFA6AB"))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .frame(height: buttonHeight)
                    .background(Color(hex: "#39000B"))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)

            Button(intent: CadencePrimaryCueIntent()) {
                Text(state.primaryButtonTitle)
                    .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .caption))
                    .foregroundStyle(Color(hex: "#AAD28A"))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .frame(height: buttonHeight)
                    .background(Color(hex: "#0F1F00"))
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}
