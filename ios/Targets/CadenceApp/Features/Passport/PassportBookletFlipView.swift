import SwiftUI
import CadenceCore
import CadenceDesignSystem

// MARK: - V1 Charcoal Linen & Champagne Foil Book Cover Palette

public enum PassportBookColors {
    /// Warm charcoal-linen brevet cover from V1 (`#1F2421` Light / `#131614` OLED Dark).
    public static let coverLinen = PassportPaperPalette.coverBackground
    /// Outer book cover hairline border.
    public static let coverBorder = PassportPaperPalette.coverBorder
    /// Recessed translucent charcoal-glass stat tile fill on the cover.
    public static let coverTileFill = Color.white.opacity(0.055)
    /// Warm champagne-gold embossed foil lettering & stitching.
    public static let coverFoilPrimary = PassportPaperPalette.coverFoil
    public static let coverFoilSecondary = PassportPaperPalette.coverFoilMuted
    public static let spineGroove = Color.black.opacity(0.36)
    public static let spineHighlight = PassportPaperPalette.coverFoil.opacity(0.10)
}

// MARK: - PassportBookletFlipView

/// Physical flip-through Ride Passport booklet:
/// - Page 0: Deep forest-green vertical book cover with flat left spine, stacked paper edges, and 2×2 lifetime stats.
/// - Page 1..N: Warm cotton passport pages where up to 3 vintage stamps are organically stamped per page.
/// Supports 1:1 finger-tracked 3D left-spine page turning, tap-to-open cover, spine tap to turn back,
/// and interactive page dots.
public struct PassportBookletFlipView: View {
    public let booklet: RidePassportBooklet
    public let lang: CadenceLang
    @Binding public var currentPage: Int
    public let onTapStamp: (RidePassportStamp) -> Void
    public let onTapStampFirstRide: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    /// Continuous signed page-turn progress in `-1.0 ... 1.0`:
    /// - Negative (`0 -> -1`): turning forward (`currentPage` hinges left to reveal `currentPage + 1`).
    /// - Positive (`0 -> +1`): turning backward (`currentPage - 1` swings back from left onto `currentPage`).
    @State private var flipProgress: CGFloat = 0
    @State private var isAnimatingProgrammaticFlip: Bool = false
    @State private var dragAxisLockedHorizontal: Bool? = nil

    public init(
        booklet: RidePassportBooklet,
        lang: CadenceLang,
        currentPage: Binding<Int>,
        onTapStamp: @escaping (RidePassportStamp) -> Void,
        onTapStampFirstRide: @escaping () -> Void
    ) {
        self.booklet = booklet
        self.lang = lang
        self._currentPage = currentPage
        self.onTapStamp = onTapStamp
        self.onTapStampFirstRide = onTapStampFirstRide
    }

    private var isFr: Bool { lang == .fr }

    /// Stamped rides chunked into organic 3-stamp passport pages (always at least 1 interior page).
    public var stampPages: [[RidePassportStamp]] {
        let stamped = booklet.stampedRides
        guard !stamped.isEmpty else { return [[]] }
        var pages: [[RidePassportStamp]] = []
        var idx = 0
        while idx < stamped.count {
            let end = min(idx + 3, stamped.count)
            pages.append(Array(stamped[idx..<end]))
            idx = end
        }
        return pages
    }

    /// Page 0 = Cover; Page 1...N = Interior stamp pages.
    private var totalPages: Int {
        1 + stampPages.count
    }

    private var clampedPage: Int {
        max(0, min(currentPage, totalPages - 1))
    }

    public var body: some View {
        let pageWidth: CGFloat = 316
        let pageHeight: CGFloat = 416

        VStack(spacing: 12) {
            ZStack(alignment: .leading) {
                // Stacked physical paper edges peeking out along the right & bottom-right edge
                if clampedPage < totalPages - 1 {
                    stackedPaperEdges(width: pageWidth, height: pageHeight)
                }

                // Interactive 3D Page Stack
                if reduceMotion {
                    pageContent(for: clampedPage, width: pageWidth, height: pageHeight)
                        .id(clampedPage)
                        .transition(.opacity)
                        .animation(CadenceMotion.reducedMotionAnimation, value: clampedPage)
                } else {
                    interactive3DPageStack(width: pageWidth, height: pageHeight)
                }
            }
            .frame(width: pageWidth + 14, height: pageHeight)
            .contentShape(Rectangle())
            .highPriorityGesture(pageFlipDragGesture(pageWidth: pageWidth))

            // Quiet Page Indicator & Navigation Dots (Cover + Interior Pages)
            pageIndicatorBar
        }
        .frame(maxWidth: .infinity)
        .onChange(of: totalPages) { _, newTotal in
            if currentPage >= newTotal {
                currentPage = max(0, newTotal - 1)
            }
        }
    }

    // MARK: - 3D Hinged Page Stack

    @ViewBuilder
    private func interactive3DPageStack(width: CGFloat, height: CGFloat) -> some View {
        let active = clampedPage
        let turningForward = flipProgress < -0.001
        let turningBackward = flipProgress > 0.001

        ZStack(alignment: .leading) {
            // 1. UNDERNEATH LAYER (revealed as top page peels open)
            if turningForward, active + 1 < totalPages {
                let reveal = min(1, abs(flipProgress))
                pageContent(for: active + 1, width: width, height: height)
                    .overlay(
                        bookShape
                            .fill(Color.black.opacity(0.22 * (1.0 - reveal)))
                            .allowsHitTesting(false)
                    )
            } else if turningBackward, active - 1 >= 0 {
                let coverAmount = min(1, flipProgress)
                pageContent(for: active, width: width, height: height)
                    .overlay(
                        bookShape
                            .fill(Color.black.opacity(0.22 * coverAmount))
                            .allowsHitTesting(false)
                    )
            }

            // 2. ACTIVE / TURNING HINGED SHEET
            if turningBackward, active - 1 >= 0 {
                let p = min(1, flipProgress)
                let angle = -132.0 * Double(1.0 - p)
                let backFade = p < 0.14 ? Double(p / 0.14) : 1.0
                pageContent(for: active - 1, width: width, height: height)
                    .overlay(
                        turningPageLightingOverlay(progress: 1.0 - p)
                            .allowsHitTesting(false)
                    )
                    .opacity(backFade)
                    .rotation3DEffect(
                        .degrees(angle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .leading,
                        anchorZ: 0,
                        perspective: 0.36
                    )
            } else {
                let forwardAbs = turningForward ? min(1, abs(flipProgress)) : 0
                let isBoundaryResist = (turningForward && active >= totalPages - 1) || (turningBackward && active == 0)
                let angle: Double = {
                    if isBoundaryResist {
                        return Double(flipProgress) * 18.0
                    }
                    return -132.0 * Double(forwardAbs)
                }()
                let frontFade = (!isBoundaryResist && forwardAbs > 0.84)
                    ? Double((1.0 - forwardAbs) / 0.16)
                    : 1.0

                pageContent(for: active, width: width, height: height)
                    .overlay(
                        turningPageLightingOverlay(progress: isBoundaryResist ? 0 : forwardAbs)
                            .allowsHitTesting(false)
                    )
                    .opacity(max(0, frontFade))
                    .rotation3DEffect(
                        .degrees(angle),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .leading,
                        anchorZ: 0,
                        perspective: 0.36
                    )
            }
        }
        .frame(width: width, height: height, alignment: .leading)
    }

    private func turningPageLightingOverlay(progress: CGFloat) -> some View {
        LinearGradient(
            colors: [
                Color.black.opacity(0.14 * Double(progress)),
                Color.white.opacity(0.06 * Double(progress)),
                Color.black.opacity(0.22 * Double(progress)),
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .clipShape(bookShape)
    }

    // MARK: - Stacked Physical Paper Edges

    private func stackedPaperEdges(width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            bookShape
                .fill(PassportPaperPalette.pageBackground.opacity(colorScheme == .dark ? 0.55 : 0.88))
                .overlay(bookShape.strokeBorder(PassportPaperPalette.pageRule, lineWidth: 0.8))
                .frame(width: width, height: height - 8)
                .offset(x: 9, y: 4)

            bookShape
                .fill(PassportPaperPalette.pageBackground.opacity(colorScheme == .dark ? 0.78 : 0.96))
                .overlay(bookShape.strokeBorder(PassportPaperPalette.pageRule, lineWidth: 0.8))
                .frame(width: width, height: height - 4)
                .offset(x: 4.5, y: 2)
        }
        .shadow(color: .black.opacity(0.10), radius: 12, x: 3, y: 6)
    }

    private var bookShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 4,
            bottomLeadingRadius: 4,
            bottomTrailingRadius: 24,
            topTrailingRadius: 24,
            style: .continuous
        )
    }

    private var stitchedInsetShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: 2,
            bottomLeadingRadius: 2,
            bottomTrailingRadius: 18,
            topTrailingRadius: 18,
            style: .continuous
        )
    }

    // MARK: - Page Router (Page 0 = Cover, Page 1..N = Stamp Pages)

    @ViewBuilder
    private func pageContent(for index: Int, width: CGFloat, height: CGFloat) -> some View {
        if index == 0 {
            passportCoverPage(width: width, height: height)
        } else {
            let pageIdx = max(0, min(index - 1, stampPages.count - 1))
            passportInteriorPage(
                pageNumber: index,
                stamps: stampPages[pageIdx],
                width: width,
                height: height
            )
        }
    }

    // MARK: - Page 0: V1 Charcoal Linen & Champagne Foil Stitched Cover

    private func passportCoverPage(width: CGFloat, height: CGFloat) -> some View {
        let summary = booklet.summary

        return ZStack(alignment: .leading) {
            bookShape
                .fill(PassportBookColors.coverLinen)
                .overlay(
                    // Subtle vertical linen book-spine crease on the left
                    HStack(spacing: 0) {
                        Rectangle()
                            .fill(PassportBookColors.spineHighlight)
                            .frame(width: 1.5)
                        Rectangle()
                            .fill(PassportBookColors.spineGroove)
                            .frame(width: 2)
                            .padding(.leading, 8)
                        Rectangle()
                            .fill(PassportBookColors.spineHighlight)
                            .frame(width: 1)
                        Spacer()
                    }
                    .clipShape(bookShape)
                )
                .overlay(
                    // Signature V1 stitched champagne-gold inset border following the book contour
                    stitchedInsetShape
                        .strokeBorder(
                            PassportBookColors.coverFoilPrimary.opacity(0.24),
                            style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                        )
                        .padding(.leading, 16)
                        .padding(.trailing, 7)
                        .padding(.vertical, 7)
                )
                .overlay(
                    bookShape
                        .strokeBorder(PassportBookColors.coverBorder, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.22), radius: 16, x: 2, y: 8)

            VStack(alignment: .leading, spacing: 0) {
                // Header: V1 double-ring stitched emblem + PASSPORT · CADENCE + Rider Name
                HStack(alignment: .center, spacing: 12) {
                    ZStack {
                        Circle()
                            .strokeBorder(PassportBookColors.coverFoilPrimary.opacity(0.45), lineWidth: 1.2)
                            .frame(width: 44, height: 44)
                        Circle()
                            .strokeBorder(
                                PassportBookColors.coverFoilPrimary.opacity(0.28),
                                style: StrokeStyle(lineWidth: 1, dash: [3, 3])
                            )
                            .frame(width: 36, height: 36)
                        CadenceKeylineIcon(.infinity, size: 19)
                            .foregroundStyle(PassportBookColors.coverFoilPrimary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(isFr ? "CARNET · CADENCE" : "PASSPORT · CADENCE")
                            .font(CadenceFonts.font(size: 9.5, weight: .heavy, voice: .rounded, relativeTo: .caption2))
                            .tracking(1.3)
                            .foregroundStyle(PassportBookColors.coverFoilSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Text(summary.riderName)
                            .font(CadenceFonts.font(size: 20, weight: .bold, voice: .rounded, relativeTo: .title3))
                            .foregroundStyle(PassportBookColors.coverFoilPrimary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)
                }
                .padding(.top, 22)

                // V1 Capsule Serial Stamp + Embossed Foil Divider
                HStack {
                    Text(summary.passportNumber)
                        .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                        .tracking(0.8)
                        .foregroundStyle(PassportBookColors.coverFoilPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(PassportBookColors.coverFoilPrimary.opacity(0.11))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(PassportBookColors.coverFoilPrimary.opacity(0.25), lineWidth: 0.8)
                        )
                    Spacer()
                }
                .padding(.top, 12)

                Rectangle()
                    .fill(PassportBookColors.coverFoilPrimary.opacity(0.18))
                    .frame(height: 1)
                    .padding(.top, 14)

                Spacer(minLength: 14)

                // 2×2 V1 Recessed Charcoal-Glass Stat Tiles with Champagne Foil Hairline
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    coverTile(
                        label: isFr ? "Tampons" : "Stamps",
                        value: "\(summary.stampedCount)",
                        detail: isFr
                            ? "sur \(summary.totalTripsCount)"
                            : "of \(summary.totalTripsCount) rides"
                    )
                    coverTile(
                        label: isFr ? "Distance" : "Stamped km",
                        value: summary.totalDistanceKm >= 100
                            ? "\(Int(summary.totalDistanceKm.rounded())) km"
                            : String(format: "%.1f km", summary.totalDistanceKm),
                        detail: summary.totalMovingHours > 0
                            ? String(format: "%.1f h", summary.totalMovingHours)
                            : (isFr ? "Prêt" : "Ready")
                    )
                    coverTile(
                        label: isFr ? "Dénivelé" : "Climb",
                        value: "+\(summary.totalElevationGainM) m",
                        detail: summary.totalElevationScaleLabel ?? (isFr ? "Départ plat" : "Flat spin")
                    )
                    coverTile(
                        label: "Croissants",
                        value: formatShortDecimal(summary.totalCroissantsEarned),
                        detail: isFr ? "à la pédale" : "earned",
                        icon: .croissant
                    )
                }

                Spacer(minLength: 14)

                // Footer open prompt
                HStack(spacing: 6) {
                    Text(
                        summary.stampedCount > 0
                            ? (isFr ? "Glisse ou touche pour feuilleter" : "Swipe or tap to flip inside")
                            : (isFr ? "Glisse pour ouvrir les pages vierges" : "Swipe or tap to open fresh pages")
                    )
                    .font(CadenceFonts.font(size: 11.5, weight: .medium, voice: .sharp, relativeTo: .caption2))
                    .foregroundStyle(PassportBookColors.coverFoilSecondary)
                    Spacer()
                    CadenceKeylineIcon(.chevronRight, size: 13)
                        .foregroundStyle(PassportBookColors.coverFoilSecondary)
                }
                .padding(.bottom, 18)
            }
            .padding(.leading, 28)
            .padding(.trailing, 20)
        }
        .frame(width: width, height: height)
        .onTapGesture {
            flipProgrammatically(to: 1)
        }
    }

    private func coverTile(
        label: String,
        value: String,
        detail: String,
        icon: CadenceIconName? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased())
                .font(CadenceFonts.font(size: 9, weight: .bold, voice: .rounded, relativeTo: .caption2))
                .tracking(0.8)
                .foregroundStyle(PassportBookColors.coverFoilSecondary.opacity(0.88))

            HStack(spacing: 5) {
                if let icon {
                    CadenceKeylineIcon(icon, size: 14)
                        .foregroundStyle(PassportBookColors.coverFoilPrimary)
                }
                Text(value)
                    .font(CadenceFonts.font(size: 16.5, weight: .bold, voice: .rounded, relativeTo: .headline, tabular: true))
                    .foregroundStyle(PassportBookColors.coverFoilPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Text(detail)
                .font(CadenceFonts.font(size: 10.5, weight: .regular, voice: .sharp, relativeTo: .caption2))
                .foregroundStyle(PassportBookColors.coverFoilSecondary.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(PassportBookColors.coverTileFill)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(PassportBookColors.coverFoilPrimary.opacity(0.13), lineWidth: 0.8)
        )
    }

    // MARK: - Interior Cotton Passport Page (Screen 2 Blueprint)

    private func passportInteriorPage(
        pageNumber: Int,
        stamps: [RidePassportStamp],
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        ZStack(alignment: .leading) {
            // Main warm cotton passport page
            bookShape
                .fill(PassportPaperPalette.pageBackground)
                .overlay(
                    // Subtle faint left binding gutter shadow giving real open-book curvature
                    HStack(spacing: 0) {
                        LinearGradient(
                            colors: [
                                Color.black.opacity(colorScheme == .dark ? 0.34 : 0.085),
                                Color.black.opacity(colorScheme == .dark ? 0.12 : 0.025),
                                Color.clear,
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: 28)
                        Spacer()
                    }
                    .clipShape(bookShape)
                )
                .overlay(
                    // Subtle stitched paper border matching the cover's dashed brevet framing
                    stitchedInsetShape
                        .strokeBorder(
                            PassportPaperPalette.pageRule.opacity(colorScheme == .dark ? 0.9 : 0.95),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                        )
                        .padding(.leading, 16)
                        .padding(.trailing, 7)
                        .padding(.vertical, 7)
                )
                .overlay(
                    bookShape
                        .strokeBorder(PassportPaperPalette.pageRule, lineWidth: 1)
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.11), radius: 14, x: 2, y: 6)

            // Quiet folio page number at top-right
            VStack {
                HStack {
                    // Subtle left spine tap strip hint to flip back
                    Button {
                        flipProgrammatically(to: pageNumber - 1)
                    } label: {
                        HStack(spacing: 3) {
                            CadenceKeylineIcon(.chevronLeft, size: 11)
                            Text(pageNumber == 1 ? (isFr ? "Couv." : "Cover") : "P.\(pageNumber - 1)")
                                .font(CadenceFonts.font(size: 10, weight: .semibold, voice: .rounded, relativeTo: .caption2, tabular: true))
                        }
                        .foregroundStyle(CadenceColors.inkMuted.opacity(0.75))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text(String(format: "PAGE %02d", pageNumber))
                        .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                        .tracking(1.1)
                        .foregroundStyle(CadenceColors.inkMuted.opacity(0.72))
                }
                .padding(.top, 14)
                .padding(.leading, 14)
                .padding(.trailing, 18)

                Spacer()
            }

            // Organic Multi-Stamp Layout on the Cotton Page
            if stamps.isEmpty {
                emptyInteriorPageView
                    .padding(.horizontal, 32)
            } else {
                organicStampsCanvas(stamps: stamps, width: width, height: height)
            }
        }
        .frame(width: width, height: height)
    }

    @ViewBuilder
    private func organicStampsCanvas(stamps: [RidePassportStamp], width: CGFloat, height: CGFloat) -> some View {
        let usableLeft: CGFloat = 22
        let centerX = usableLeft + (width - usableLeft) / 2
        let centerY = height / 2 + 4

        ZStack {
            if stamps.count == 1 {
                // Single stamp shines proudly upper-center with full respect for its Figma aspect ratio
                tappablePageStamp(stamps[0], maxWidth: 236, maxHeight: 194)
                    .position(x: centerX, y: centerY - 22)

                if !booklet.unstampedRides.isEmpty {
                    Button {
                        Task { @MainActor in CadenceHaptics.selection() }
                        onTapStampFirstRide()
                    } label: {
                        HStack(spacing: 6) {
                            CadenceKeylineIcon(.plus, size: 12)
                            Text(isFr ? "Ajouter un autre tampon" : "Ink another ride here")
                                .font(CadenceFonts.font(size: 11.5, weight: .semibold, voice: .rounded, relativeTo: .caption))
                        }
                        .foregroundStyle(CadenceColors.inkMuted)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    PassportPaperPalette.pageRule,
                                    style: StrokeStyle(lineWidth: 1.1, dash: [4, 4])
                                )
                        )
                    }
                    .buttonStyle(CadencePressScaleButtonStyle())
                    .position(x: centerX, y: height - 52)
                }
            } else if stamps.count == 2 {
                // Diagonal balanced two-stamp spread accommodating wide diamonds & tall shields cleanly
                tappablePageStamp(stamps[0], maxWidth: 196, maxHeight: 142)
                    .position(x: centerX - 24, y: centerY - 74)

                tappablePageStamp(stamps[1], maxWidth: 196, maxHeight: 142)
                    .position(x: centerX + 26, y: centerY + 66)
            } else {
                // Playful 3-stamp passport spread (top-left, mid-right, bottom-left) with aspect-aware bounds
                tappablePageStamp(stamps[0], maxWidth: 164, maxHeight: 122)
                    .position(x: centerX - 38, y: centerY - 94)

                tappablePageStamp(stamps[1], maxWidth: 164, maxHeight: 122)
                    .position(x: centerX + 44, y: centerY + 6)

                tappablePageStamp(stamps[2], maxWidth: 164, maxHeight: 122)
                    .position(x: centerX - 34, y: centerY + 100)
            }
        }
        .frame(width: width, height: height)
    }

    private func tappablePageStamp(_ stamp: RidePassportStamp, maxWidth: CGFloat, maxHeight: CGFloat) -> some View {
        Button {
            Task { @MainActor in CadenceHaptics.impact(.light) }
            onTapStamp(stamp)
        } label: {
            VintageStampArtworkView(
                stamp: stamp,
                isGhost: false,
                lang: lang,
                applyNaturalTilt: true,
                lightTilt: CGPoint(
                    x: CGFloat(stamp.tiltDegrees / 9.0),
                    y: CGFloat(-abs(stamp.tiltDegrees) / 13.0)
                )
            )
            .frame(maxWidth: maxWidth, maxHeight: maxHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(CadencePressScaleButtonStyle(pressedScale: 0.94))
        .accessibilityLabel("\(stamp.tripName), \(stamp.formattedDistance)")
        .accessibilityHint(isFr ? "Touchez pour inspecter et partager ce tampon" : "Tap to inspect and share this stamp")
    }

    private var emptyInteriorPageView: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .strokeBorder(
                        PassportPaperPalette.pageRule,
                        style: StrokeStyle(lineWidth: 1.4, dash: [5, 5])
                    )
                    .frame(width: 112, height: 112)
                CadenceKeylineIcon(.compass, size: 30)
                    .foregroundStyle(CadenceColors.inkMuted.opacity(0.65))
            }

            Text(isFr ? "Page prête à encrer" : "Fresh passport page")
                .font(CadenceFonts.font(size: 16, weight: .bold, voice: .rounded, relativeTo: .headline))
                .foregroundStyle(CadenceColors.ink)

            Text(
                isFr
                    ? "Choisis une sortie ci-dessous pour presser ton premier tampon sur cette page."
                    : "Pick a ride below to press your very first vintage stamp onto this page."
            )
            .font(CadenceFonts.font(size: 12.5, weight: .regular, voice: .sharp, relativeTo: .caption))
            .foregroundStyle(CadenceColors.inkMuted)
            .multilineTextAlignment(.center)

            if !booklet.unstampedRides.isEmpty {
                Button {
                    Task { @MainActor in CadenceHaptics.selection() }
                    onTapStampFirstRide()
                } label: {
                    HStack(spacing: 6) {
                        CadenceKeylineIcon(.sparkles, size: 13)
                        Text(isFr ? "Tamponner une sortie" : "Stamp your first ride")
                            .font(CadenceFonts.font(size: 13, weight: .bold, voice: .rounded, relativeTo: .subheadline))
                    }
                    .foregroundStyle(CadenceColors.hex("#111111"))
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(CadenceColors.volt)
                    .clipShape(Capsule())
                }
                .buttonStyle(CadencePressScaleButtonStyle())
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Page Indicator Dots (Cover + Pages)

    private var pageIndicatorBar: some View {
        HStack(spacing: 7) {
            ForEach(0..<totalPages, id: \.self) { idx in
                let isCurrent = idx == clampedPage
                Button {
                    flipProgrammatically(to: idx)
                } label: {
                    Capsule()
                        .fill(
                            isCurrent
                                ? (idx == 0
                                    ? (colorScheme == .dark ? PassportBookColors.coverFoilPrimary : PassportBookColors.coverLinen)
                                    : CadenceColors.ink)
                                : CadenceColors.inkMuted.opacity(0.32)
                        )
                        .frame(width: isCurrent ? 18 : 6, height: 6)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    idx == 0
                        ? (isFr ? "Couverture du carnet" : "Passport cover")
                        : (isFr ? "Page \(idx)" : "Page \(idx)")
                )
            }
        }
        .animation(CadenceMotion.snappySpring, value: clampedPage)
    }

    // MARK: - Drag Gesture & Velocity-Aware Page Turn Physics

    private func pageFlipDragGesture(pageWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard !isAnimatingProgrammaticFlip else { return }
                let dx = value.translation.width
                let dy = value.translation.height

                if dragAxisLockedHorizontal == nil {
                    if abs(dx) > abs(dy) * 1.15 {
                        dragAxisLockedHorizontal = true
                    } else if abs(dy) > abs(dx) * 1.15 {
                        dragAxisLockedHorizontal = false
                        return
                    } else {
                        return
                    }
                }
                guard dragAxisLockedHorizontal == true else { return }

                let raw = dx / (pageWidth * 0.78)
                let clamped = max(-1.0, min(1.0, raw))
                // Apply soft rubber-band resistance at the first/last page boundaries
                if (clamped < 0 && clampedPage >= totalPages - 1) || (clamped > 0 && clampedPage <= 0) {
                    flipProgress = clamped * 0.28
                } else {
                    flipProgress = clamped
                }
            }
            .onEnded { value in
                let wasHorizontal = dragAxisLockedHorizontal == true
                dragAxisLockedHorizontal = nil
                guard wasHorizontal, !isAnimatingProgrammaticFlip else { return }

                // Project momentum using Apple's predicted translation
                let projected = value.predictedEndTranslation.width / (pageWidth * 0.78)
                let current = flipProgress

                if (projected <= -0.36 || current <= -0.42), clampedPage < totalPages - 1 {
                    commitPageFlip(delta: 1)
                } else if (projected >= 0.36 || current >= 0.42), clampedPage > 0 {
                    commitPageFlip(delta: -1)
                } else {
                    withAnimation(CadenceMotion.momentumSpring) {
                        flipProgress = 0
                    }
                }
            }
    }

    private func commitPageFlip(delta: Int) {
        guard !isAnimatingProgrammaticFlip else { return }
        let targetPage = max(0, min(totalPages - 1, clampedPage + delta))
        guard targetPage != clampedPage else {
            withAnimation(CadenceMotion.momentumSpring) { flipProgress = 0 }
            return
        }

        if reduceMotion {
            CadenceHaptics.impact(.light)
            currentPage = targetPage
            flipProgress = 0
            return
        }

        isAnimatingProgrammaticFlip = true
        let finishTarget: CGFloat = delta > 0 ? -1.0 : 1.0
        withAnimation(.spring(response: 0.32, dampingFraction: 0.92)) {
            flipProgress = finishTarget
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 250_000_000)
            CadenceHaptics.impact(.light)
            currentPage = targetPage
            flipProgress = 0
            isAnimatingProgrammaticFlip = false
        }
    }

    private func flipProgrammatically(to target: Int) {
        let safeTarget = max(0, min(totalPages - 1, target))
        guard safeTarget != clampedPage, !isAnimatingProgrammaticFlip else { return }

        if abs(safeTarget - clampedPage) == 1 {
            commitPageFlip(delta: safeTarget - clampedPage)
            return
        }

        CadenceHaptics.selection()
        withAnimation(CadenceMotion.standardSpring) {
            currentPage = safeTarget
            flipProgress = 0
        }
    }

    private func formatShortDecimal(_ value: Double) -> String {
        if abs(value.rounded() - value) < 0.05 {
            return "\(Int(value.rounded()))"
        }
        return String(format: "%.1f", value)
    }
}
