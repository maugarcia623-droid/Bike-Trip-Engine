import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Physical flip-through Ride Passport experience for Cadence iOS:
/// - Hero flip-through passport booklet (Cover → organic 3-stamp cream pages)
/// - Collectible Brevet seals strip below
/// - Ready to stamp tray for unstamped rides
/// - Floating Stamp Inspect & Share Card overlay when tapping any inked stamp on a page
public struct RidePassportView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CadenceAppState.self) private var appState

    public let initialTripId: String?

    @State private var currentPage: Int = 0
    @State private var inspectedStampId: String?
    @State private var editingStampTripId: String?
    @State private var lastEditedTripId: String?
    @State private var inspectedMilestoneId: String?
    @State private var isAtTop: Bool = true
    @State private var didConsumeInitialTrip: Bool = false

    public init(initialTripId: String? = nil) {
        self.initialTripId = initialTripId
    }

    private var isFr: Bool { appState.lang == .fr }

    private var booklet: RidePassportBooklet {
        RidePassportEngine.buildBooklet(
            trips: appState.trips,
            riderSpecs: appState.riderSpecs,
            riderName: appState.userProfile.name,
            lang: appState.lang
        )
    }

    private var editingTrip: TripProfile? {
        guard let id = editingStampTripId else { return nil }
        return appState.trips.first(where: { $0.id == id })
    }

    public var body: some View {
        let currentBooklet = booklet
        let activeInspectedStamp = inspectedStampId.flatMap { id in
            currentBooklet.stamps.first(where: { $0.id == id })
        }

        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // 1. Physical Flip-Through Passport Booklet (Cover -> Interior Stamp Pages)
                    PassportBookletFlipView(
                        booklet: currentBooklet,
                        lang: appState.lang,
                        currentPage: $currentPage,
                        onTapStamp: { stamp in
                            withAnimation(reduceMotion ? CadenceMotion.reducedMotionAnimation : CadenceMotion.momentumSpring) {
                                inspectedStampId = stamp.id
                            }
                        },
                        onTapStampFirstRide: {
                            if let firstReady = currentBooklet.unstampedRides.first {
                                lastEditedTripId = firstReady.id
                                editingStampTripId = firstReady.id
                            }
                        }
                    )
                    .padding(.top, 4)

                    // 2. Collectible Brevet Seals Ribbon
                    milestonesRibbon(summary: currentBooklet.summary)

                    // 3. Ready to Stamp Tray
                    readyToStampSection(booklet: currentBooklet)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 36)
            }
            .onScrollGeometryChange(for: Bool.self) { geo in
                (geo.contentOffset.y + geo.contentInsets.top) <= 1
            } action: { _, atTop in
                if isAtTop != atTop {
                    withAnimation(.easeOut(duration: 0.18)) {
                        isAtTop = atTop
                    }
                }
            }
            .cadenceTopScrollBar(isAtTop: isAtTop) {
                passportTopBar(booklet: currentBooklet)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 10)
            }
            .background(CadenceColors.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)

            // 4. Dedicated Floating Stamp Inspect & Share Card (Screen 3)
            if let stamp = activeInspectedStamp {
                StampInspectOverlay(
                    stamp: stamp,
                    riderName: currentBooklet.summary.riderName,
                    passportNumber: currentBooklet.summary.passportNumber,
                    lang: appState.lang,
                    onEdit: {
                        let targetId = stamp.id
                        withAnimation(CadenceMotion.standardSpring) {
                            inspectedStampId = nil
                        }
                        lastEditedTripId = targetId
                        editingStampTripId = targetId
                    },
                    onDismiss: {
                        withAnimation(reduceMotion ? CadenceMotion.reducedMotionAnimation : CadenceMotion.standardSpring) {
                            inspectedStampId = nil
                        }
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
                .zIndex(20)
            }
        }
        .onAppear {
            if !didConsumeInitialTrip, let targetId = initialTripId {
                didConsumeInitialTrip = true
                if let existing = currentBooklet.stamps.first(where: { $0.id == targetId }) {
                    if existing.isStamped {
                        // Flip directly to the page containing this stamp and open its floating card
                        if let page = pageNumber(forStampedTripId: targetId, in: currentBooklet) {
                            currentPage = page
                        }
                        inspectedStampId = targetId
                    } else {
                        lastEditedTripId = targetId
                        editingStampTripId = targetId
                    }
                }
            }
        }
        .sheet(
            isPresented: Binding(
                get: { editingStampTripId != nil },
                set: { isPresented in
                    if !isPresented {
                        let finishedTripId = lastEditedTripId
                        editingStampTripId = nil
                        if let finishedTripId,
                           let landedPage = pageNumber(forStampedTripId: finishedTripId, in: booklet) {
                            // Automatically flip open to the page where the newly pressed stamp landed
                            withAnimation(CadenceMotion.standardSpring) {
                                currentPage = landedPage
                            }
                        }
                    }
                }
            )
        ) {
            if let trip = editingTrip {
                let liveStamp = RidePassportEngine.buildStamp(
                    for: trip,
                    riderSpecs: appState.riderSpecs,
                    lang: appState.lang
                )
                StampPressSheet(
                    trip: trip,
                    stamp: liveStamp,
                    passportNumber: currentBooklet.summary.passportNumber,
                    riderName: currentBooklet.summary.riderName,
                    onOpenRidePlan: {
                        appState.activeTripId = trip.id
                        appState.navigationPath.append(.ridePlan(tripId: trip.id))
                    }
                )
            }
        }
    }

    private func pageNumber(forStampedTripId tripId: String, in booklet: RidePassportBooklet) -> Int? {
        guard let idx = booklet.stampedRides.firstIndex(where: { $0.id == tripId }) else { return nil }
        return 1 + (idx / 3)
    }

    // MARK: - 1. Floating Liquid Glass Top Bar ([<]  Passport  [Stamp])

    private func passportTopBar(booklet: RidePassportBooklet) -> some View {
        CadenceGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    dismiss()
                } label: {
                    CadenceKeylineIcon(.chevronLeft, size: 17)
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .cadenceLiquidGlass(in: Circle())
                .accessibilityLabel(isFr ? "Retour" : "Back")

                Spacer()

                Text(isFr ? "Carnet" : "Passport")
                    .font(CadenceFonts.font(size: 16, weight: .semibold, voice: .rounded, relativeTo: .headline))
                    .foregroundStyle(CadenceColors.ink)

                Spacer()

                // Quick-stamp button jumps straight to inking the next ready ride
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    if let nextUnstamped = booklet.unstampedRides.first {
                        lastEditedTripId = nextUnstamped.id
                        editingStampTripId = nextUnstamped.id
                    } else if let firstStamped = booklet.stampedRides.first {
                        lastEditedTripId = firstStamped.id
                        editingStampTripId = firstStamped.id
                    } else {
                        appState.activeSheet = .quickRideBuilder
                    }
                } label: {
                    CadenceKeylineIcon(.sparkles, size: 15)
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .contentShape(Circle())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .cadenceLiquidGlass(in: Circle())
                .accessibilityLabel(isFr ? "Tamponner une sortie" : "Stamp a ride")
            }
        }
    }

    // MARK: - 2. Collectible Brevet Seals Ribbon

    private func milestonesRibbon(summary: RidePassportSummary) -> some View {
        let inspected = summary.milestones.first(where: { $0.id == inspectedMilestoneId })

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isFr ? "Sceaux brevet" : "Brevet seals")
                    .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .headline))
                    .foregroundStyle(CadenceColors.ink)
                Spacer()
                Text("\(summary.unlockedMilestonesCount)/\(summary.milestones.count)")
                    .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                    .foregroundStyle(CadenceColors.inkMuted)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(summary.milestones) { milestone in
                        let isInspected = inspectedMilestoneId == milestone.id
                        Button {
                            Task { @MainActor in CadenceHaptics.selection() }
                            withAnimation(CadenceMotion.snappySpring) {
                                inspectedMilestoneId = isInspected ? nil : milestone.id
                            }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .strokeBorder(CadenceColors.well, lineWidth: 2.2)
                                        .frame(width: 48, height: 48)

                                    Circle()
                                        .trim(from: 0, to: milestone.progressFraction)
                                        .stroke(
                                            milestone.isUnlocked ? milestone.ink.color : CadenceColors.inkMuted.opacity(0.45),
                                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                                        )
                                        .rotationEffect(.degrees(-90))
                                        .frame(width: 45.8, height: 45.8)

                                    Circle()
                                        .fill(milestone.isUnlocked ? milestone.ink.softWash : CadenceColors.pod)
                                        .frame(width: 39, height: 39)

                                    milestoneIcon(milestone.iconName)
                                        .foregroundStyle(
                                            milestone.isUnlocked ? milestone.ink.color : CadenceColors.inkMuted.opacity(0.6)
                                        )
                                }

                                Text(milestone.title)
                                    .font(CadenceFonts.font(size: 10.5, weight: .semibold, voice: .rounded, relativeTo: .caption2))
                                    .foregroundStyle(milestone.isUnlocked ? CadenceColors.ink : CadenceColors.inkMuted)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                            }
                            .frame(width: 90)
                            .padding(.vertical, 10)
                            .padding(.horizontal, 6)
                            .background(CadenceColors.card)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(
                                        isInspected
                                            ? milestone.ink.color
                                            : (milestone.isUnlocked ? milestone.ink.color.opacity(0.28) : Color.primary.opacity(0.05)),
                                        lineWidth: isInspected ? 1.5 : 1
                                    )
                            )
                        }
                        .buttonStyle(CadencePressScaleButtonStyle())
                    }
                }
            }
            .scrollClipDisabled()

            CadenceCollapsible(isOpen: inspected != nil) {
                if let milestone = inspected {
                    ConcentricPod(padding: 14) {
                        HStack(spacing: 12) {
                            milestoneIcon(milestone.iconName)
                                .foregroundStyle(milestone.isUnlocked ? milestone.ink.color : CadenceColors.inkMuted)
                                .frame(width: 36, height: 36)
                                .background(milestone.isUnlocked ? milestone.ink.softWash : CadenceColors.chip)
                                .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(milestone.title)
                                        .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                        .foregroundStyle(CadenceColors.ink)
                                    if milestone.isUnlocked {
                                        CadenceBadge(
                                            isFr ? "Débloqué" : "Unlocked",
                                            theme: .emerald,
                                            size: .sm
                                        )
                                    }
                                }
                                Text(milestone.detail)
                                    .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                                    .foregroundStyle(CadenceColors.inkSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            Text(milestone.progressLabel)
                                .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                                .foregroundStyle(milestone.isUnlocked ? milestone.ink.color : CadenceColors.inkMuted)
                        }
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    @ViewBuilder
    private func milestoneIcon(_ name: String) -> some View {
        switch name {
        case "sparkles": CadenceKeylineIcon(.sparkles, size: 17)
        case "route": CadenceKeylineIcon(.route, size: 17)
        case "croissant": CadenceKeylineIcon(.croissant, size: 17)
        case "mountain": CadenceKeylineIcon(.mountain, size: 17)
        case "mountains": CadenceKeylineIcon(.mountains, size: 17)
        case "wind": CadenceKeylineIcon(.wind, size: 17)
        case "feather": CadenceKeylineIcon(.feather, size: 17)
        case "tent": CadenceKeylineIcon(.tent, size: 17)
        default: CadenceKeylineIcon(.trophy, size: 17)
        }
    }

    // MARK: - 3. Ready to Stamp Tray (Horizontal Shelf Matching Screen 1 & 2)

    private func readyToStampSection(booklet: RidePassportBooklet) -> some View {
        let ready = booklet.unstampedRides

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(isFr ? "Prêtes à tamponner" : "Ready to stamp")
                    .font(CadenceFonts.font(size: 15, weight: .semibold, voice: .rounded, relativeTo: .headline))
                    .foregroundStyle(CadenceColors.ink)
                Spacer()
                if !ready.isEmpty {
                    Text("\(ready.count)")
                        .font(CadenceFonts.font(size: 12, weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                        .foregroundStyle(CadenceColors.inkMuted)
                }
            }

            if ready.isEmpty {
                ConcentricPod(padding: 16) {
                    HStack(spacing: 12) {
                        CadenceKeylineIcon(.circleCheck, size: 20)
                            .foregroundStyle(CadenceColors.beaconGreen)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(isFr ? "Toutes tes sorties sont encrées" : "Every saved ride is stamped")
                                .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                                .foregroundStyle(CadenceColors.ink)
                            Text(
                                isFr
                                    ? "Feuillette ton carnet ci-dessus ou importe une nouvelle sortie depuis l’accueil."
                                    : "Flip through your passport pages above, or add a new ride from Home."
                            )
                            .font(CadenceFonts.font(size: 12, weight: .regular, voice: .sharp, relativeTo: .caption))
                            .foregroundStyle(CadenceColors.inkMuted)
                        }
                        Spacer(minLength: 0)
                    }
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(ready) { stamp in
                            ReadyToStampCard(stamp: stamp, lang: appState.lang) {
                                Task { @MainActor in CadenceHaptics.selection() }
                                lastEditedTripId = stamp.id
                                editingStampTripId = stamp.id
                            }
                        }
                    }
                }
                .scrollClipDisabled()
            }
        }
    }
}

// MARK: - Ready to Stamp Shelf Card

private struct ReadyToStampCard: View {
    let stamp: RidePassportStamp
    let lang: CadenceLang
    let onTap: () -> Void

    private var isFr: Bool { lang == .fr }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VintageStampArtworkView(
                    stamp: stamp,
                    isGhost: true,
                    lang: lang,
                    applyNaturalTilt: false
                )
                .frame(maxWidth: 78, maxHeight: 66)
                .frame(width: 78, height: 68)

                VStack(alignment: .leading, spacing: 5) {
                    Text(stamp.tripName)
                        .font(CadenceFonts.font(size: 13.5, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                        .foregroundStyle(CadenceColors.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 4) {
                        Text("\(stamp.formattedDistance) · +\(stamp.elevationGainM) m")
                    }
                    .font(CadenceFonts.font(size: 11, weight: .medium, voice: .rounded, relativeTo: .caption2, tabular: true))
                    .foregroundStyle(CadenceColors.inkMuted)
                    .lineLimit(1)

                    Text(isFr ? "Tamponner" : "Tap to ink")
                        .font(CadenceFonts.font(size: 10.5, weight: .bold, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(CadenceColors.hex("#4D5200"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(CadenceColors.volt)
                        .clipShape(Capsule())
                        .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .frame(width: 238, alignment: .leading)
            .background(CadenceColors.card)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
            )
        }
        .buttonStyle(CadencePressScaleButtonStyle())
    }
}
