import SwiftUI
import CadenceCore
import CadenceDesignSystem

// MARK: - Adaptive Vintage Ink Palette Helpers

public extension PassportInkColor {
    /// Adaptive ink color tuned for warm parchment in Light Mode and rich matte cards in OLED Dark Mode.
    var color: Color {
        CadenceColors.adaptive(lightHex: lightHex, darkHex: darkHex)
    }

    /// Subtle tinted paper wash used behind active swatches and badges.
    var softWash: Color {
        CadenceColors.adaptive(
            lightHex: tintLightHex,
            lightAlpha: 1.0,
            darkHex: darkHex,
            darkAlpha: 0.16
        )
    }

    #if canImport(UIKit)
    /// Fixed deep rubber-stamp ink color for warm cream paper postcard exports.
    var paperUIColor: UIColor {
        let rgb = CadenceColorContrast.rgbComponents(from: lightHex) ?? (0.15, 0.15, 0.15)
        return UIColor(red: rgb.r, green: rgb.g, blue: rgb.b, alpha: 1.0)
    }
    #endif
}

public extension PassportRideMood {
    /// Maps each ride mood to Cadence's native Keyline Duotone icon set (zero raw emojis).
    var keylineIcon: CadenceIconName {
        switch self {
        case .goldenHour: return .sunHorizon
        case .bakeryMagic: return .croissant
        case .tailwindGift: return .wind
        case .climbingLegs: return .mountain
        case .rainWarrior: return .cloudRain
        case .purePeace: return .sparkles
        }
    }
}

public extension PassportStampStyle {
    var keylineIcon: CadenceIconName {
        switch self {
        case .brevetSeal: return .sparkles
        case .alpineCol: return .mountain
        case .cafeTicket: return .coffee
        case .compassVisa: return .compass
        }
    }
}

// MARK: - Tactile Passport Paper Palette

public enum PassportPaperPalette {
    /// Warm cotton brevet page in Light Mode, deep matte slate-charcoal page in OLED Dark Mode.
    public static let pageBackground = CadenceColors.adaptive(
        lightHex: "#FAF8F2",
        darkHex: "#18181B"
    )
    /// Slightly recessed cover/binding linen tone.
    public static let coverBackground = CadenceColors.adaptive(
        lightHex: "#1F2421",
        darkHex: "#131614"
    )
    public static let coverBorder = CadenceColors.adaptive(
        lightHex: "#38413B",
        darkHex: "#2C332E"
    )
    public static let coverFoil = CadenceColors.hex("#E9DFAF")
    public static let coverFoilMuted = CadenceColors.hex("#B5AE8A")
    public static let pageRule = CadenceColors.adaptive(
        lightHex: "#E7E2D4",
        darkHex: "#2A2A30"
    )
    public static let ghostInk = CadenceColors.adaptive(
        lightHex: "#A8A397",
        darkHex: "#5A5A63"
    )
}

// MARK: - VintageStampArtworkView

/// Custom vector + Canvas rubber-stamp renderer for Cadence's Ride Passport.
/// Renders four bespoke vintage stamp styles at any scale, either freshly inked
/// or as a dashed pencil ghost outline awaiting the rider's stamp press.
public struct VintageStampArtworkView: View {
    public let stamp: RidePassportStamp
    public let styleOverride: PassportStampStyle?
    public let inkOverride: PassportInkColor?
    public let finishOverride: PassportInkFinish?
    public let isGhost: Bool
    public let lang: CadenceLang
    public let applyNaturalTilt: Bool
    /// Normalized interactive tilt vector (`x` and `y` in `-1...1`) driving glossy & holographic light reflection.
    public let lightTilt: CGPoint
    /// Optional transient specular sweep offset (`-1...1`) triggered when switching finishes or pressing a stamp.
    public let shimmerSweep: CGFloat

    @Environment(\.colorScheme) private var colorScheme

    public init(
        stamp: RidePassportStamp,
        styleOverride: PassportStampStyle? = nil,
        inkOverride: PassportInkColor? = nil,
        finishOverride: PassportInkFinish? = nil,
        isGhost: Bool = false,
        lang: CadenceLang = .en,
        applyNaturalTilt: Bool = true,
        lightTilt: CGPoint = .zero,
        shimmerSweep: CGFloat = 0
    ) {
        self.stamp = stamp
        self.styleOverride = styleOverride
        self.inkOverride = inkOverride
        self.finishOverride = finishOverride
        self.isGhost = isGhost
        self.lang = lang
        self.applyNaturalTilt = applyNaturalTilt
        self.lightTilt = lightTilt
        self.shimmerSweep = shimmerSweep
    }

    private var activeStyle: PassportStampStyle {
        styleOverride ?? stamp.metadata.style
    }

    private var activeInk: PassportInkColor {
        inkOverride ?? stamp.metadata.ink
    }

    private var activeFinish: PassportInkFinish {
        finishOverride ?? stamp.metadata.finish
    }

    private var inkColor: Color {
        isGhost ? PassportPaperPalette.ghostInk : activeInk.color
    }

    private var inkOpacity: Double {
        if isGhost { return 0.58 }
        return activeFinish == .matte ? 0.92 : 0.98
    }

    public var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                if isGhost || activeFinish == .matte {
                    stampVectorLayer(side: side)

                    // Subtle organic rubber-stamp ink texture speckles (matte ink only)
                    if !isGhost {
                        inkTextureOverlay(seed: RidePassportEngine.stableHash(stamp.id + activeStyle.rawValue))
                            .allowsHitTesting(false)
                    }
                } else if activeFinish == .glossy {
                    glossyInkLayer(side: side)
                } else {
                    holographicFoilLayer(side: side)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .opacity(inkOpacity)
            .rotationEffect(.degrees(applyNaturalTilt ? stamp.tiltDegrees : 0))
        }
        .aspectRatio(1.0, contentMode: .fit)
    }

    @ViewBuilder
    private func stampVectorLayer(side: CGFloat) -> some View {
        switch activeStyle {
        case .brevetSeal:
            brevetSealStamp(side: side)
        case .alpineCol:
            alpineColStamp(side: side)
        case .cafeTicket:
            cafeTicketStamp(side: side)
        case .compassVisa:
            compassVisaStamp(side: side)
        }
    }

    // MARK: - Glossy Raised Lacquer Ink Finish (Subtle Satin Varnish)

    @ViewBuilder
    private func glossyInkLayer(side: CGFloat) -> some View {
        let tx = Double(lightTilt.x)
        let ty = Double(lightTilt.y)
        let sweep = Double(shimmerSweep)
        let bandCenter = max(0.08, min(0.92, 0.5 + tx * 0.44 + ty * 0.24 + sweep * 0.60))
        let isDark = colorScheme == .dark

        ZStack {
            // 1. Rich base ink with whisper-subtle physical lacquer relief shadow
            stampVectorLayer(side: side)
                .shadow(
                    color: Color.black.opacity(isDark ? 0.24 : 0.08),
                    radius: max(0.45, side * 0.0035),
                    x: CGFloat(-tx * 0.7),
                    y: CGFloat(0.55 - ty * 0.65)
                )

            // 2. Restrained satin specular reflection masked strictly to the inked artwork
            LinearGradient(
                stops: [
                    .init(color: .clear, location: max(0, bandCenter - 0.22)),
                    .init(color: .white.opacity(isDark ? 0.08 : 0.12), location: max(0, bandCenter - 0.09)),
                    .init(color: .white.opacity(isDark ? 0.30 : 0.36), location: bandCenter),
                    .init(color: .white.opacity(isDark ? 0.08 : 0.12), location: min(1, bandCenter + 0.09)),
                    .init(color: .clear, location: min(1, bandCenter + 0.22)),
                ],
                startPoint: UnitPoint(x: 0.08 - tx * 0.18, y: 0.08 - ty * 0.18),
                endPoint: UnitPoint(x: 0.92 + tx * 0.18, y: 0.92 + ty * 0.18)
            )
            .mask {
                stampVectorLayer(side: side)
            }
            .blendMode(isDark ? .plusLighter : .overlay)
            .allowsHitTesting(false)
        }
    }

    // MARK: - Subtle Pearlescent Holographic Foil Finish

    @ViewBuilder
    private func holographicFoilLayer(side: CGFloat) -> some View {
        let tx = Double(lightTilt.x)
        let ty = Double(lightTilt.y)
        let sweep = Double(shimmerSweep)
        let isDark = colorScheme == .dark
        let diffractionShift = tx * 38.0 + ty * 24.0 + sweep * 46.0
        let glintCenter = max(0.08, min(0.92, 0.5 + tx * 0.46 + ty * 0.26 + sweep * 0.64))

        ZStack {
            // 1. Chosen ink pad stays dominant and razor-sharp
            stampVectorLayer(side: side)
                .shadow(
                    color: activeInk.color.opacity(isDark ? 0.20 : 0.09),
                    radius: max(0.5, side * 0.004),
                    x: CGFloat(-tx * 0.7),
                    y: CGFloat(0.55 - ty * 0.65)
                )

            // 2. Understated pearlescent metallic foil shimmer masked strictly to the stamp ink
            ZStack {
                LinearGradient(
                    colors: [
                        activeInk.color,
                        CadenceColors.hex(isDark ? "#E8DBA8" : "#B89348"),
                        CadenceColors.hex(isDark ? "#8EDCE0" : "#3E8B99"),
                        CadenceColors.hex(isDark ? "#D9A4CB" : "#9E5E8C"),
                        CadenceColors.hex(isDark ? "#B7A6E3" : "#6D5FA6"),
                        activeInk.color,
                    ],
                    startPoint: UnitPoint(x: -0.10 + tx * 0.36, y: -0.08 + ty * 0.30),
                    endPoint: UnitPoint(x: 1.10 + tx * 0.36, y: 1.08 + ty * 0.30)
                )
                .hueRotation(.degrees(diffractionShift))

                // Delicate narrow satin glint gliding across the foil as you tilt
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: max(0, glintCenter - 0.20)),
                        .init(color: .white.opacity(0.12), location: max(0, glintCenter - 0.07)),
                        .init(color: .white.opacity(isDark ? 0.38 : 0.42), location: glintCenter),
                        .init(color: .white.opacity(0.12), location: min(1, glintCenter + 0.07)),
                        .init(color: .clear, location: min(1, glintCenter + 0.20)),
                    ],
                    startPoint: UnitPoint(x: 0.05 - tx * 0.20, y: 0.08 - ty * 0.20),
                    endPoint: UnitPoint(x: 0.95 + tx * 0.20, y: 0.92 + ty * 0.20)
                )
                .blendMode(isDark ? .plusLighter : .overlay)
            }
            .mask {
                stampVectorLayer(side: side)
            }
            .opacity(isDark ? 0.44 : 0.36)
            .allowsHitTesting(false)
        }
    }

    // MARK: - 1. Scalloped Circular Brevet Seal

    @ViewBuilder
    private func brevetSealStamp(side: CGFloat) -> some View {
        let s = side / 180.0
        let dashStyle = StrokeStyle(
            lineWidth: max(1.2, 1.8 * s),
            lineCap: .round,
            dash: isGhost ? [4 * s, 4 * s] : []
        )

        ZStack {
            // Scalloped outer postage seal + concentric brevet rings + curved perimeter text
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR = side * 0.465
                let teeth = 32
                let toothDepth = side * 0.019
                let step = (CGFloat.pi * 2) / CGFloat(teeth)

                var scallop = Path()
                for i in 0..<teeth {
                    let a1 = CGFloat(i) * step
                    let a2 = CGFloat(i + 1) * step
                    let am = (CGFloat(i) + 0.5) * step
                    let p1 = CGPoint(x: center.x + outerR * cos(a1), y: center.y + outerR * sin(a1))
                    let p2 = CGPoint(x: center.x + outerR * cos(a2), y: center.y + outerR * sin(a2))
                    let cp = CGPoint(
                        x: center.x + (outerR + toothDepth) * cos(am),
                        y: center.y + (outerR + toothDepth) * sin(am)
                    )
                    if i == 0 { scallop.move(to: p1) }
                    scallop.addQuadCurve(to: p2, control: cp)
                }
                scallop.closeSubpath()
                ctx.stroke(scallop, with: .color(inkColor), style: dashStyle)

                // Inner double rings
                let r1 = side * 0.415
                let r2 = side * 0.305
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: center.x - r1, y: center.y - r1, width: r1 * 2, height: r1 * 2)),
                    with: .color(inkColor.opacity(0.85)),
                    lineWidth: max(0.9, 1.3 * s)
                )
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: center.x - r2, y: center.y - r2, width: r2 * 2, height: r2 * 2)),
                    with: .color(inkColor.opacity(0.75)),
                    lineWidth: max(0.8, 1.1 * s)
                )

                // Curved perimeter text around the ring band
                let ringRadius = side * 0.360
                let topTitle = cleanedRingTitle(stamp.tripName, maxChars: 18)
                let ringText = "★ CADENCE BREVET • \(topTitle) • \(stamp.serialCode) "
                drawCurvedRingText(
                    ctx: &ctx,
                    text: ringText,
                    center: center,
                    radius: ringRadius,
                    fontSize: max(6.5, 9.2 * s),
                    color: inkColor
                )

                // True route trace centered inside the inner medallion
                let traceRect = CGRect(
                    x: center.x - side * 0.21,
                    y: center.y - side * 0.20,
                    width: side * 0.42,
                    height: side * 0.24
                )
                drawRouteSilhouette(
                    ctx: &ctx,
                    points: stamp.routePoints,
                    in: traceRect,
                    lineWidth: max(1.6, 2.5 * s),
                    color: inkColor
                )
            }

            // Crisp tabular distance + cancellation date bar inside lower inner circle
            VStack(spacing: max(1, 2.5 * s)) {
                Spacer(minLength: side * 0.50)

                Text(stamp.formattedDistance)
                    .font(CadenceFonts.font(size: max(10, 17 * s), weight: .heavy, voice: .rounded, relativeTo: .headline, tabular: true))
                    .foregroundStyle(inkColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text(stamp.displayDate)
                    .font(CadenceFonts.font(size: max(6.5, 8.8 * s), weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                    .tracking(0.8 * s)
                    .foregroundStyle(inkColor.opacity(0.92))
                    .padding(.horizontal, max(5, 8 * s))
                    .padding(.vertical, max(1.5, 2.5 * s))
                    .overlay(
                        Rectangle()
                            .frame(height: max(0.7, 1.0 * s))
                            .foregroundStyle(inkColor.opacity(0.55)),
                        alignment: .top
                    )
                    .overlay(
                        Rectangle()
                            .frame(height: max(0.7, 1.0 * s))
                            .foregroundStyle(inkColor.opacity(0.55)),
                        alignment: .bottom
                    )

                Spacer(minLength: side * 0.18)
            }
            .frame(width: side * 0.56)
        }
    }

    // MARK: - 2. Alpine Col Octagon Stamp

    @ViewBuilder
    private func alpineColStamp(side: CGFloat) -> some View {
        let s = side / 180.0
        let dashStyle = StrokeStyle(
            lineWidth: max(1.5, 2.2 * s),
            lineCap: .round,
            lineJoin: .round,
            dash: isGhost ? [5 * s, 4 * s] : []
        )

        ZStack {
            Canvas { ctx, size in
                let outerRect = CGRect(x: side * 0.06, y: side * 0.06, width: side * 0.88, height: side * 0.88)
                let innerRect = outerRect.insetBy(dx: side * 0.042, dy: side * 0.042)

                ctx.stroke(octagonPath(in: outerRect, chamferRatio: 0.25), with: .color(inkColor), style: dashStyle)
                ctx.stroke(
                    octagonPath(in: innerRect, chamferRatio: 0.25),
                    with: .color(inkColor.opacity(0.7)),
                    lineWidth: max(0.8, 1.2 * s)
                )

                // Mountain ridge silhouette from real elevation profile
                let ridgeRect = CGRect(
                    x: side * 0.19,
                    y: side * 0.34,
                    width: side * 0.62,
                    height: side * 0.26
                )
                drawElevationRidge(
                    ctx: &ctx,
                    samples: stamp.elevationPoints,
                    in: ridgeRect,
                    lineWidth: max(1.6, 2.3 * s),
                    color: inkColor,
                    filled: !isGhost
                )

                // Horizontal summit rule lines
                let ruleY = side * 0.625
                var rule = Path()
                rule.move(to: CGPoint(x: side * 0.20, y: ruleY))
                rule.addLine(to: CGPoint(x: side * 0.80, y: ruleY))
                ctx.stroke(rule, with: .color(inkColor.opacity(0.55)), lineWidth: max(0.8, 1.1 * s))
            }

            VStack(spacing: max(1.5, 3 * s)) {
                HStack(spacing: max(2, 4 * s)) {
                    Text("▲")
                        .font(.system(size: max(6.5, 8.5 * s), weight: .black))
                    Text(lang == .fr ? "COL · BREVET" : "COL · SUMMIT")
                        .font(CadenceFonts.font(size: max(6.5, 8.5 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                        .tracking(1.1 * s)
                    Text("▲")
                        .font(.system(size: max(6.5, 8.5 * s), weight: .black))
                }
                .foregroundStyle(inkColor)
                .padding(.top, side * 0.14)

                Text(cleanedRingTitle(stamp.tripName, maxChars: 16))
                    .font(CadenceFonts.font(size: max(7, 9.5 * s), weight: .bold, voice: .rounded, relativeTo: .caption2))
                    .foregroundStyle(inkColor.opacity(0.85))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer()

                HStack(spacing: max(4, 7 * s)) {
                    Text("+\(stamp.elevationGainM) m")
                        .font(CadenceFonts.font(size: max(10, 15.5 * s), weight: .heavy, voice: .rounded, relativeTo: .subheadline, tabular: true))
                    Text("·")
                        .font(.system(size: max(9, 13 * s), weight: .bold))
                        .opacity(0.55)
                    Text(stamp.formattedDistance)
                        .font(CadenceFonts.font(size: max(9, 13.5 * s), weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                }
                .foregroundStyle(inkColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

                Text(stamp.displayDate)
                    .font(CadenceFonts.font(size: max(6.5, 8.5 * s), weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                    .tracking(0.9 * s)
                    .foregroundStyle(inkColor.opacity(0.85))
                    .padding(.bottom, side * 0.145)
            }
            .frame(width: side * 0.72)
        }
    }

    // MARK: - 3. Vintage Perforated Café Ticket

    @ViewBuilder
    private func cafeTicketStamp(side: CGFloat) -> some View {
        let s = side / 180.0
        let dashStyle = StrokeStyle(
            lineWidth: max(1.4, 2.0 * s),
            lineCap: .round,
            lineJoin: .round,
            dash: isGhost ? [5 * s, 4 * s] : []
        )

        ZStack {
            Canvas { ctx, size in
                let rect = CGRect(x: side * 0.055, y: side * 0.125, width: side * 0.89, height: side * 0.75)
                let notchR = side * 0.062
                let ticket = notchedTicketPath(in: rect, cornerRadius: side * 0.075, notchRadius: notchR)

                if !isGhost {
                    ctx.fill(ticket, with: .color(inkColor.opacity(0.055)))
                }
                ctx.stroke(ticket, with: .color(inkColor), style: dashStyle)

                let inner = rect.insetBy(dx: side * 0.036, dy: side * 0.036)
                ctx.stroke(
                    Path(roundedRect: inner, cornerRadius: side * 0.045),
                    with: .color(inkColor.opacity(0.55)),
                    lineWidth: max(0.8, 1.0 * s)
                )

                // Perforated dashed horizontal tear line across the middle
                let tearY = rect.minY + rect.height * 0.56
                var tear = Path()
                tear.move(to: CGPoint(x: rect.minX + notchR * 1.15, y: tearY))
                tear.addLine(to: CGPoint(x: rect.maxX - notchR * 1.15, y: tearY))
                ctx.stroke(
                    tear,
                    with: .color(inkColor.opacity(0.65)),
                    style: StrokeStyle(lineWidth: max(1.0, 1.3 * s), lineCap: .round, dash: [4 * s, 4 * s])
                )

                // Mini route trace on upper-right quadrant
                let traceRect = CGRect(
                    x: rect.minX + rect.width * 0.52,
                    y: rect.minY + rect.height * 0.15,
                    width: rect.width * 0.38,
                    height: rect.height * 0.34
                )
                drawRouteSilhouette(
                    ctx: &ctx,
                    points: stamp.routePoints,
                    in: traceRect,
                    lineWidth: max(1.5, 2.2 * s),
                    color: inkColor
                )
            }

            VStack(spacing: 0) {
                // Upper ticket stub
                HStack(alignment: .center, spacing: max(4, 6 * s)) {
                    VStack(alignment: .leading, spacing: max(1.5, 3 * s)) {
                        Text(lang == .fr ? "BON CAFÉ" : "CAFÉ TICKET")
                            .font(CadenceFonts.font(size: max(5.5, 7.5 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                            .tracking(0.8 * s)
                            .foregroundStyle(inkColor.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Text(stamp.formattedDistance)
                            .font(CadenceFonts.font(size: max(11, 18 * s), weight: .heavy, voice: .rounded, relativeTo: .headline, tabular: true))
                            .foregroundStyle(inkColor)
                            .lineLimit(1)

                        HStack(spacing: max(2.5, 4 * s)) {
                            CadenceKeylineIcon(.croissant, size: max(9, 13 * s))
                            Text("×\(stamp.formattedCroissants)")
                                .font(CadenceFonts.font(size: max(7.5, 11 * s), weight: .bold, voice: .rounded, relativeTo: .caption, tabular: true))
                        }
                        .foregroundStyle(inkColor)
                    }
                    Spacer()
                }
                .padding(.horizontal, side * 0.13)
                .padding(.top, side * 0.195)

                Spacer()

                // Lower ticket stub
                VStack(spacing: max(1.5, 2.5 * s)) {
                    Text(cleanedRingTitle(stamp.tripName, maxChars: 20))
                        .font(CadenceFonts.font(size: max(7.5, 10.5 * s), weight: .heavy, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(inkColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    HStack(spacing: max(4, 8 * s)) {
                        Text(stamp.displayDate)
                        Text("·")
                        Text(stamp.serialCode)
                    }
                    .font(CadenceFonts.font(size: max(6, 8.2 * s), weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                    .tracking(0.7 * s)
                    .foregroundStyle(inkColor.opacity(0.82))
                }
                .padding(.horizontal, side * 0.13)
                .padding(.bottom, side * 0.195)
            }
        }
    }

    // MARK: - 4. Rectangular Customs Compass Visa

    @ViewBuilder
    private func compassVisaStamp(side: CGFloat) -> some View {
        let s = side / 180.0
        let dashStyle = StrokeStyle(
            lineWidth: max(1.5, 2.3 * s),
            lineCap: .round,
            lineJoin: .round,
            dash: isGhost ? [5 * s, 4 * s] : []
        )

        ZStack {
            Canvas { ctx, size in
                let outer = CGRect(x: side * 0.06, y: side * 0.11, width: side * 0.88, height: side * 0.78)
                let inner = outer.insetBy(dx: side * 0.036, dy: side * 0.036)

                ctx.stroke(Path(roundedRect: outer, cornerRadius: side * 0.06), with: .color(inkColor), style: dashStyle)
                ctx.stroke(
                    Path(roundedRect: inner, cornerRadius: side * 0.036),
                    with: .color(inkColor.opacity(0.7)),
                    lineWidth: max(0.8, 1.1 * s)
                )

                // Subtle compass rose crosshair behind route silhouette
                let mapRect = CGRect(
                    x: inner.minX + inner.width * 0.08,
                    y: inner.minY + inner.height * 0.25,
                    width: inner.width * 0.56,
                    height: inner.height * 0.44
                )
                let cx = mapRect.midX
                let cy = mapRect.midY
                var cross = Path()
                cross.move(to: CGPoint(x: cx - side * 0.08, y: cy))
                cross.addLine(to: CGPoint(x: cx + side * 0.08, y: cy))
                cross.move(to: CGPoint(x: cx, y: cy - side * 0.08))
                cross.addLine(to: CGPoint(x: cx, y: cy + side * 0.08))
                ctx.stroke(cross, with: .color(inkColor.opacity(0.18)), lineWidth: max(0.8, 1.0 * s))

                drawRouteSilhouette(
                    ctx: &ctx,
                    points: stamp.routePoints,
                    in: mapRect,
                    lineWidth: max(1.6, 2.4 * s),
                    color: inkColor
                )

                // Wind / Compass dial on right column
                let dialCenter = CGPoint(x: inner.maxX - inner.width * 0.19, y: mapRect.midY)
                let dialR = side * 0.105
                ctx.stroke(
                    Path(ellipseIn: CGRect(x: dialCenter.x - dialR, y: dialCenter.y - dialR, width: dialR * 2, height: dialR * 2)),
                    with: .color(inkColor.opacity(0.65)),
                    lineWidth: max(0.9, 1.2 * s)
                )
                let angleRad = (stamp.windDirectionDegrees - 90) * .pi / 180.0
                let tip = CGPoint(x: dialCenter.x + dialR * 0.68 * cos(angleRad), y: dialCenter.y + dialR * 0.68 * sin(angleRad))
                let tail = CGPoint(x: dialCenter.x - dialR * 0.52 * cos(angleRad), y: dialCenter.y - dialR * 0.52 * sin(angleRad))
                var needle = Path()
                needle.move(to: tail)
                needle.addLine(to: tip)
                ctx.stroke(needle, with: .color(inkColor), style: StrokeStyle(lineWidth: max(1.4, 2.0 * s), lineCap: .round))
                ctx.fill(
                    Path(ellipseIn: CGRect(x: tip.x - 2.4 * s, y: tip.y - 2.4 * s, width: 4.8 * s, height: 4.8 * s)),
                    with: .color(inkColor)
                )
            }

            VStack(spacing: 0) {
                HStack(spacing: max(3, 5 * s)) {
                    Text("★")
                    Spacer(minLength: 2)
                    Text(lang == .fr ? "VISA ROUTE" : "ROUTE VISA")
                        .tracking(1.0 * s)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Spacer(minLength: 2)
                    Text("★")
                }
                .font(CadenceFonts.font(size: max(6, 8.2 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(inkColor)
                .padding(.horizontal, side * 0.145)
                .padding(.top, side * 0.18)

                Spacer()

                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: max(1, 1.5 * s)) {
                        Text(cleanedRingTitle(stamp.tripName, maxChars: 17))
                            .font(CadenceFonts.font(size: max(7, 9.5 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(stamp.displayDate)
                            .font(CadenceFonts.font(size: max(6, 8 * s), weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .tracking(0.6 * s)
                            .opacity(0.82)
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: max(1, 1.5 * s)) {
                        Text(stamp.formattedDistance)
                            .font(CadenceFonts.font(size: max(9.5, 13.5 * s), weight: .heavy, voice: .rounded, relativeTo: .caption, tabular: true))
                        Text("\(stamp.windSpeedKmH) km/h")
                            .font(CadenceFonts.font(size: max(6, 7.8 * s), weight: .bold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .opacity(0.8)
                    }
                }
                .foregroundStyle(inkColor)
                .padding(.horizontal, side * 0.145)
                .padding(.bottom, side * 0.175)
            }
        }
    }

    // MARK: - Subtle Organic Rubber Ink Grain Overlay

    private func inkTextureOverlay(seed: UInt64) -> some View {
        Canvas { ctx, size in
            // Tiny deterministic paper-grain knockout flecks give authentic letterpress warmth
            var state = seed ^ 0x9E3779B97F4A7C15
            func nextRand() -> Double {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return Double((state >> 33) & 0xFFFF) / 65535.0
            }

            let count = 34
            for _ in 0..<count {
                let x = nextRand() * size.width
                let y = nextRand() * size.height
                let r = 0.5 + nextRand() * 1.15
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                    with: .color(PassportPaperPalette.pageBackground.opacity(0.28))
                )
            }
        }
    }

    // MARK: - Geometry Drawing Primitives

    private func drawRouteSilhouette(
        ctx: inout GraphicsContext,
        points: [ShareProjectedPoint],
        in rect: CGRect,
        lineWidth: CGFloat,
        color: Color
    ) {
        guard points.count >= 2 else { return }

        var path = Path()
        for (idx, pt) in points.enumerated() {
            let p = CGPoint(
                x: rect.minX + CGFloat(pt.x) * rect.width,
                y: rect.minY + CGFloat(pt.y) * rect.height
            )
            if idx == 0 {
                path.move(to: p)
            } else {
                path.addLine(to: p)
            }
        }

        ctx.stroke(
            path,
            with: .color(color),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        )

        if let first = points.first, let last = points.last {
            let startPt = CGPoint(x: rect.minX + CGFloat(first.x) * rect.width, y: rect.minY + CGFloat(first.y) * rect.height)
            let endPt = CGPoint(x: rect.minX + CGFloat(last.x) * rect.width, y: rect.minY + CGFloat(last.y) * rect.height)
            let dotR = lineWidth * 1.15
            ctx.fill(
                Path(ellipseIn: CGRect(x: startPt.x - dotR, y: startPt.y - dotR, width: dotR * 2, height: dotR * 2)),
                with: .color(color)
            )
            ctx.stroke(
                Path(ellipseIn: CGRect(x: endPt.x - dotR * 1.1, y: endPt.y - dotR * 1.1, width: dotR * 2.2, height: dotR * 2.2)),
                with: .color(color),
                lineWidth: max(1.0, lineWidth * 0.65)
            )
        }
    }

    private func drawElevationRidge(
        ctx: inout GraphicsContext,
        samples: [Double],
        in rect: CGRect,
        lineWidth: CGFloat,
        color: Color,
        filled: Bool
    ) {
        guard samples.count >= 2 else { return }
        var line = Path()
        var area = Path()

        for (idx, val) in samples.enumerated() {
            let t = CGFloat(idx) / CGFloat(samples.count - 1)
            let x = rect.minX + t * rect.width
            let y = rect.maxY - CGFloat(max(0.05, min(1.0, val))) * rect.height
            let pt = CGPoint(x: x, y: y)
            if idx == 0 {
                line.move(to: pt)
                area.move(to: CGPoint(x: x, y: rect.maxY))
                area.addLine(to: pt)
            } else {
                line.addLine(to: pt)
                area.addLine(to: pt)
            }
        }
        area.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        area.closeSubpath()

        if filled {
            ctx.fill(area, with: .color(color.opacity(0.14)))
        }
        ctx.stroke(
            line,
            with: .color(color),
            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
        )
    }

    private func drawCurvedRingText(
        ctx: inout GraphicsContext,
        text: String,
        center: CGPoint,
        radius: CGFloat,
        fontSize: CGFloat,
        color: Color
    ) {
        let chars = Array(text.uppercased())
        guard !chars.isEmpty else { return }

        let font = CadenceFonts.font(size: fontSize, weight: .heavy, voice: .rounded, relativeTo: .caption2)
        let anglePerChar = (CGFloat.pi * 2.0) / CGFloat(max(chars.count, 1))
        let startAngle = -CGFloat.pi / 2.0 - (CGFloat(chars.count) * anglePerChar) / 2.0

        for (idx, ch) in chars.enumerated() {
            let angle = startAngle + (CGFloat(idx) + 0.5) * anglePerChar
            let pos = CGPoint(
                x: center.x + radius * cos(angle),
                y: center.y + radius * sin(angle)
            )
            ctx.drawLayer { layerCtx in
                layerCtx.translateBy(x: pos.x, y: pos.y)
                layerCtx.rotate(by: Angle(radians: Double(angle + .pi / 2.0)))
                let glyph = Text(String(ch))
                    .font(font)
                    .foregroundStyle(color)
                layerCtx.draw(glyph, at: .zero, anchor: .center)
            }
        }
    }

    private func octagonPath(in rect: CGRect, chamferRatio: CGFloat) -> Path {
        let c = min(rect.width, rect.height) * chamferRatio
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + c))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.maxX - c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + c, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - c))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + c))
        p.closeSubpath()
        return p
    }

    private func notchedTicketPath(in rect: CGRect, cornerRadius: CGFloat, notchRadius: CGFloat) -> Path {
        let midY = rect.minY + rect.height * 0.56
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - cornerRadius, y: rect.minY))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + cornerRadius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        p.addLine(to: CGPoint(x: rect.maxX, y: midY - notchRadius))
        p.addArc(
            center: CGPoint(x: rect.maxX, y: midY),
            radius: notchRadius,
            startAngle: .degrees(-90),
            endAngle: .degrees(90),
            clockwise: true
        )
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cornerRadius))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - cornerRadius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: rect.minX + cornerRadius, y: rect.maxY))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - cornerRadius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        p.addLine(to: CGPoint(x: rect.minX, y: midY + notchRadius))
        p.addArc(
            center: CGPoint(x: rect.minX, y: midY),
            radius: notchRadius,
            startAngle: .degrees(90),
            endAngle: .degrees(-90),
            clockwise: true
        )
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cornerRadius))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        p.closeSubpath()
        return p
    }

    private func cleanedRingTitle(_ raw: String, maxChars: Int) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if trimmed.count <= maxChars { return trimmed }
        return String(trimmed.prefix(maxChars - 1)) + "…"
    }
}
