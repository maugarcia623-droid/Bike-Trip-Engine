import SwiftUI
import CadenceCore
import CadenceDesignSystem

// MARK: - 4-Tone Cadence Brand Palette Helpers

public extension PassportInkColor {
    /// Foreground accent color used for chips, badges, and progress rings.
    var color: Color {
        CadenceColors.adaptive(lightHex: lightHex, darkHex: darkHex)
    }

    /// Vibrant primary outer stamp body color (adapts smoothly between Light & OLED Dark Mode).
    var surfaceDefault: Color {
        CadenceColors.adaptive(lightHex: surfaceDefaultHex, darkHex: surfaceDarkModeHex)
    }

    /// Outer rim / highlight / snow-peak accent color (adapts smoothly between Light & OLED Dark Mode).
    var surfaceLighter: Color {
        CadenceColors.adaptive(lightHex: surfaceLighterHex, darkHex: surfaceDarkModeLighterHex)
    }

    /// Inner medallion / pill fill (warm cream tint in Light Mode, deep tonal jewel in Dark Mode).
    var surfaceSubtle: Color {
        CadenceColors.adaptive(lightHex: surfaceSubtleHex, darkHex: surfaceDarkModeSubtleHex)
    }

    /// High-contrast typography, spoke, and icon ink (deep dark ink in Light Mode, luminous tint in Dark Mode).
    var surfaceDarker: Color {
        CadenceColors.adaptive(lightHex: surfaceDarkerHex, darkHex: surfaceDarkModeDarkerHex)
    }

    /// Subtle tinted wash behind active swatches, mood pills, and badges.
    var softWash: Color {
        CadenceColors.adaptive(
            lightHex: tintLightHex,
            lightAlpha: 1.0,
            darkHex: darkHex,
            darkAlpha: 0.16
        )
    }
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
        case .distance: return .route
        case .elapsedTime: return .timer
        case .speed: return .gauge
        case .elevation: return .mountain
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
    /// V1 warm charcoal-linen cover tone.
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

// MARK: - Native SwiftUI Figma Stamp Silhouettes

/// Plump symmetrical rounded diamond-lozenge matching Figma's Distance stamp (`291:819`, `1.59 : 1`).
public struct DistanceDiamondLozengeShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let cx = rect.midX
        let cy = rect.midY

        // Analytical tangent vertices so the rounded left/right semicircular lobes
        // and wide top/bottom arcs sit flush against rect bounds with G1 continuity.
        let rSide = h * 0.235
        let rTop = h * 0.44
        let alpha = atan2(h * 0.5, w * 0.5)
        let sinA = max(0.2, sin(alpha))
        let cosA = max(0.2, cos(alpha))

        let extX = rSide * (1.0 / sinA - 1.0)
        let extY = rTop * (1.0 / cosA - 1.0)

        let topV = CGPoint(x: cx, y: rect.minY - extY)
        let rightV = CGPoint(x: rect.maxX + extX, y: cy)
        let bottomV = CGPoint(x: cx, y: rect.maxY + extY)
        let leftV = CGPoint(x: rect.minX - extX, y: cy)

        let startMid = CGPoint(x: (leftV.x + topV.x) * 0.5, y: (leftV.y + topV.y) * 0.5)

        var path = Path()
        path.move(to: startMid)
        path.addArc(tangent1End: topV, tangent2End: rightV, radius: rTop)
        path.addArc(tangent1End: rightV, tangent2End: bottomV, radius: rSide)
        path.addArc(tangent1End: bottomV, tangent2End: leftV, radius: rTop)
        path.addArc(tangent1End: leftV, tangent2End: topV, radius: rSide)
        path.closeSubpath()
        return path
    }
}

/// Smooth rounded hexagon used for both Time's outer silhouette (`pointOnHorizontal: true`)
/// and Elevation's inner soft medallion (`pointOnHorizontal: false`).
public struct RoundedHexagonShape: Shape {
    public var pointOnHorizontal: Bool
    public var cornerRadiusFraction: CGFloat

    public init(pointOnHorizontal: Bool = true, cornerRadiusFraction: CGFloat = 0.22) {
        self.pointOnHorizontal = pointOnHorizontal
        self.cornerRadiusFraction = cornerRadiusFraction
    }

    public func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width * 0.5
        let ry = rect.height * 0.5

        // Vertices scaled cleanly into the target aspect rect
        let anglesDeg: [Double] = pointOnHorizontal
            ? [0, 60, 120, 180, 240, 300]
            : [-90, -30, 30, 90, 150, 210]

        let rawPts: [CGPoint] = anglesDeg.map { deg in
            let rad = deg * .pi / 180.0
            let ux = cos(rad)
            let uy = sin(rad)
            return CGPoint(x: ux, y: uy)
        }

        let maxX = rawPts.map { abs($0.x) }.max() ?? 1.0
        let maxY = rawPts.map { abs($0.y) }.max() ?? 1.0

        // Expand slightly so rounded corners kiss the bounding rect cleanly
        let cornerR = min(rect.width, rect.height) * cornerRadiusFraction
        let expand = 1.0 + (cornerR / max(1, min(rect.width, rect.height))) * 0.22

        let pts: [CGPoint] = rawPts.map { p in
            CGPoint(
                x: cx + (p.x / maxX) * rx * expand,
                y: cy + (p.y / maxY) * ry * expand
            )
        }

        var rawPath = Path()
        let firstMid = CGPoint(x: (pts[5].x + pts[0].x) * 0.5, y: (pts[5].y + pts[0].y) * 0.5)
        rawPath.move(to: firstMid)
        for i in 0..<6 {
            let v = pts[i]
            let next = pts[(i + 1) % 6]
            rawPath.addArc(tangent1End: v, tangent2End: next, radius: cornerR)
        }
        rawPath.closeSubpath()

        // Normalize bounding box to fit `rect` cleanly
        let bounds = rawPath.boundingRect
        guard bounds.width > 0.1, bounds.height > 0.1 else { return rawPath }
        let sx = rect.width / bounds.width
        let sy = rect.height / bounds.height
        var transform = CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY)
        transform = transform.concatenating(CGAffineTransform(scaleX: sx, y: sy))
        transform = transform.concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY))
        return rawPath.applying(transform)
    }
}

/// Plump barrel-sided upright shield matching Figma's Speed stamp (`291:903`, `0.74 : 1`).
public struct SpeedShieldShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let x0 = rect.minX
        let y0 = rect.minY

        // Superellipse-inspired organic bowed pillow-shield contour
        let steps = 72
        let expX: Double = 3.25
        let expY: Double = 3.65
        let cx = x0 + w * 0.5
        let cy = y0 + h * 0.5
        let rx = Double(w * 0.5)
        let ry = Double(h * 0.5)

        var path = Path()
        for i in 0...steps {
            let theta = (Double(i) / Double(steps)) * .pi * 2.0
            let c = cos(theta)
            let s = sin(theta)
            let px = cx + CGFloat((c >= 0 ? 1.0 : -1.0) * pow(abs(c), 2.0 / expX) * rx)
            let py = cy + CGFloat((s >= 0 ? 1.0 : -1.0) * pow(abs(s), 2.0 / expY) * ry)
            if i == 0 {
                path.move(to: CGPoint(x: px, y: py))
            } else {
                path.addLine(to: CGPoint(x: px, y: py))
            }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - VintageStampArtworkView (Vibrant Metric Stamps)

/// Native SwiftUI renderer for Cadence's four vibrant Figma metric passport stamps:
/// - **Distance** (Volt sunburst diamond-lozenge)
/// - **Elapsed Time** (Sky rounded hexagon with stopwatch)
/// - **Speed** (Rose barrel-sided upright shield)
/// - **Elevation** (Amber circle + soft cream hexagon with 2-tone snow mountain)
/// Supports 6 cohesive 4-tone brand palettes, crisp ghost silhouettes for unstamped rides,
/// and whisper-subtle Matte / Glossy / Holo Foil tilt finishes.
public struct VintageStampArtworkView: View {
    public let stamp: RidePassportStamp
    public let styleOverride: PassportStampStyle?
    public let inkOverride: PassportInkColor?
    public let finishOverride: PassportInkFinish?
    public let isGhost: Bool
    public let lang: CadenceLang
    public let applyNaturalTilt: Bool
    /// Normalized interactive tilt vector (`x` and `y` in `-1...1`) driving subtle gloss & foil sheen.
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

    private var activePalette: PassportInkColor {
        inkOverride ?? stamp.metadata.ink
    }

    private var activeFinish: PassportInkFinish {
        finishOverride ?? stamp.metadata.finish
    }

    private var isFr: Bool { lang == .fr }

    public var body: some View {
        GeometryReader { geo in
            let fitted = fittedSize(in: geo.size, aspect: CGFloat(activeStyle.aspectRatio))
            ZStack {
                if isGhost {
                    ghostSilhouetteView(width: fitted.width, height: fitted.height)
                } else {
                    vibrantStampWithFinish(width: fitted.width, height: fitted.height)
                }
            }
            .frame(width: fitted.width, height: fitted.height)
            .position(x: geo.size.width * 0.5, y: geo.size.height * 0.5)
            .rotationEffect(.degrees(applyNaturalTilt ? stamp.tiltDegrees : 0))
        }
        .aspectRatio(CGFloat(activeStyle.aspectRatio), contentMode: .fit)
    }

    private func fittedSize(in container: CGSize, aspect: CGFloat) -> CGSize {
        guard container.width > 0, container.height > 0 else { return .zero }
        let containerAspect = container.width / container.height
        if containerAspect > aspect {
            let h = container.height
            return CGSize(width: h * aspect, height: h)
        } else {
            let w = container.width
            return CGSize(width: w, height: w / aspect)
        }
    }

    // MARK: - Enamel / Sticker Finish Layering (Matte / Glossy / Holo Foil)

    @ViewBuilder
    private func vibrantStampWithFinish(width: CGFloat, height: CGFloat) -> some View {
        let tx = Double(lightTilt.x)
        let ty = Double(lightTilt.y)
        let sweep = Double(shimmerSweep)
        let isDark = colorScheme == .dark
        let bandCenter = max(0.08, min(0.92, 0.5 + tx * 0.44 + ty * 0.24 + sweep * 0.62))
        let diffractionShift = tx * 36.0 + ty * 22.0 + sweep * 42.0

        ZStack {
            // Core vibrant metric stamp artwork
            stampCoreView(width: width, height: height)

            // Whisper-subtle tactile gloss sheen masked strictly to the stamp contour
            if activeFinish == .glossy {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: max(0, bandCenter - 0.24)),
                        .init(color: .white.opacity(isDark ? 0.08 : 0.11), location: max(0, bandCenter - 0.09)),
                        .init(color: .white.opacity(isDark ? 0.22 : 0.27), location: bandCenter),
                        .init(color: .white.opacity(isDark ? 0.08 : 0.11), location: min(1, bandCenter + 0.09)),
                        .init(color: .clear, location: min(1, bandCenter + 0.24)),
                    ],
                    startPoint: UnitPoint(x: 0.05 - tx * 0.18, y: 0.05 - ty * 0.18),
                    endPoint: UnitPoint(x: 0.95 + tx * 0.18, y: 0.95 + ty * 0.18)
                )
                .blendMode(.overlay)
                .mask { outerSilhouetteMask(width: width, height: height) }
                .allowsHitTesting(false)
            }

            // Restrained pearlescent holographic foil sheen masked strictly to the stamp contour
            if activeFinish == .holographic {
                ZStack {
                    LinearGradient(
                        colors: [
                            .clear,
                            CadenceColors.hex("#FFF0B8").opacity(0.42),
                            CadenceColors.hex("#8EF2FF").opacity(0.45),
                            CadenceColors.hex("#FF9EE2").opacity(0.40),
                            CadenceColors.hex("#BFA8FF").opacity(0.42),
                            .clear,
                        ],
                        startPoint: UnitPoint(x: -0.10 + tx * 0.38, y: -0.08 + ty * 0.30),
                        endPoint: UnitPoint(x: 1.10 + tx * 0.38, y: 1.08 + ty * 0.30)
                    )
                    .hueRotation(.degrees(diffractionShift))

                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: max(0, bandCenter - 0.22)),
                            .init(color: .white.opacity(0.14), location: max(0, bandCenter - 0.07)),
                            .init(color: .white.opacity(0.32), location: bandCenter),
                            .init(color: .white.opacity(0.14), location: min(1, bandCenter + 0.07)),
                            .init(color: .clear, location: min(1, bandCenter + 0.22)),
                        ],
                        startPoint: UnitPoint(x: 0.04 - tx * 0.20, y: 0.06 - ty * 0.20),
                        endPoint: UnitPoint(x: 0.96 + tx * 0.20, y: 0.94 + ty * 0.20)
                    )
                }
                .opacity(isDark ? 0.30 : 0.26)
                .blendMode(.overlay)
                .mask { outerSilhouetteMask(width: width, height: height) }
                .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder
    private func outerSilhouetteMask(width: CGFloat, height: CGFloat) -> some View {
        switch activeStyle {
        case .distance:
            DistanceDiamondLozengeShape().fill(.black)
        case .elapsedTime:
            RoundedHexagonShape(pointOnHorizontal: true, cornerRadiusFraction: 0.22).fill(.black)
        case .speed:
            SpeedShieldShape().fill(.black)
        case .elevation:
            Circle().fill(.black)
        }
    }

    @ViewBuilder
    private func stampCoreView(width: CGFloat, height: CGFloat) -> some View {
        switch activeStyle {
        case .distance:
            distanceStamp(width: width, height: height)
        case .elapsedTime:
            elapsedTimeStamp(width: width, height: height)
        case .speed:
            speedStamp(width: width, height: height)
        case .elevation:
            elevationStamp(width: width, height: height)
        }
    }

    // MARK: - 1. Distance Stamp (Volt Sunburst Diamond — 722.6 × 455.6)

    @ViewBuilder
    private func distanceStamp(width: CGFloat, height: CGFloat) -> some View {
        let s = height / 455.64
        let bodyColor = activePalette.surfaceDefault
        let darkInk = activePalette.surfaceDarker
        let pillFill = activePalette.surfaceSubtle

        ZStack {
            // Plump diamond-lozenge body
            DistanceDiamondLozengeShape()
                .fill(bodyColor)

            // 10 radial sunburst spokes + curved top weekday/date + curved upright bottom ride title
            Canvas { ctx, size in
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                let strokeStyle = StrokeStyle(lineWidth: max(2.2, 23.0 * s), lineCap: .round)

                // Top 5 rays + Bottom 5 mirrored rays
                // (angleDeg from vertical, innerRadius, outerRadius)
                let raySpecs: [(deg: Double, inner: CGFloat, outer: CGFloat)] = [
                    (0, 88 * s, 162 * s),
                    (-22, 100 * s, 144 * s),
                    (22, 100 * s, 144 * s),
                    (-45, 112 * s, 162 * s),
                    (45, 112 * s, 162 * s),
                ]

                for isBottom in [false, true] {
                    let signY: CGFloat = isBottom ? 1.0 : -1.0
                    for ray in raySpecs {
                        let rad = ray.deg * .pi / 180.0
                        let dx = CGFloat(sin(rad))
                        let dy = CGFloat(cos(rad)) * signY
                        var p = Path()
                        p.move(to: CGPoint(x: cx + dx * ray.inner, y: cy + dy * ray.inner))
                        p.addLine(to: CGPoint(x: cx + dx * ray.outer, y: cy + dy * ray.outer))
                        ctx.stroke(p, with: .color(darkInk), style: strokeStyle)
                    }
                }

                // Curved top weekday + day + month (e.g., TUESDAY 24 MARCH) following the top diamond curve
                drawArcText(
                    ctx: &ctx,
                    text: stamp.editorialDayMonth,
                    center: CGPoint(x: cx, y: cy + 56 * s),
                    radius: 250 * s,
                    isBottomArc: false,
                    fontSize: max(5.5, 25.0 * s),
                    letterSpacingFactor: 1.05,
                    color: darkInk
                )

                // Curved upright bottom ride title (e.g., BIKE TRIP NAME) following the bottom diamond curve
                drawArcText(
                    ctx: &ctx,
                    text: cleanedArcTitle(stamp.tripName, maxChars: 20),
                    center: CGPoint(x: cx, y: cy - 56 * s),
                    radius: 250 * s,
                    isBottomArc: true,
                    fontSize: max(5.5, 25.0 * s),
                    letterSpacingFactor: 1.05,
                    color: darkInk
                )
            }

            // Left "20" circle, Center "132 km" pill, Right "26" circle
            HStack(spacing: 0) {
                yearBadgeCircle(text: stamp.yearPrefix, diameter: 144 * s, bg: darkInk, fg: pillFill, scale: s)
                    .padding(.leading, 40 * s)

                Spacer(minLength: 4 * s)

                VStack(spacing: max(0, -4 * s)) {
                    Text(stamp.distanceValueOnly)
                        .font(CadenceFonts.font(size: max(12, 94 * s), weight: .heavy, voice: .rounded, relativeTo: .largeTitle, tabular: true))
                        .foregroundStyle(darkInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                    Text("km")
                        .font(CadenceFonts.font(size: max(6.5, 21 * s), weight: .heavy, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(darkInk)
                        .padding(.top, -6 * s)
                }
                .padding(.horizontal, 14 * s)
                .frame(width: 234 * s, height: 132 * s)
                .background(pillFill)
                .clipShape(Capsule())

                Spacer(minLength: 4 * s)

                yearBadgeCircle(text: stamp.yearSuffix, diameter: 144 * s, bg: darkInk, fg: pillFill, scale: s)
                    .padding(.trailing, 40 * s)
            }
        }
        .frame(width: width, height: height)
    }

    private func yearBadgeCircle(text: String, diameter: CGFloat, bg: Color, fg: Color, scale s: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(bg)
                .frame(width: diameter, height: diameter)
            Text(text)
                .font(CadenceFonts.font(size: max(10, 74 * s), weight: .bold, voice: .rounded, relativeTo: .title2, tabular: true))
                .foregroundStyle(fg)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
    }

    // MARK: - 2. Elapsed Time Stamp (Sky Rounded Hexagon — 570.1 × 455.6)

    @ViewBuilder
    private func elapsedTimeStamp(width: CGFloat, height: CGFloat) -> some View {
        let s = height / 455.64
        let bodyColor = activePalette.surfaceDefault
        let darkInk = activePalette.surfaceDarker
        let circleFill = activePalette.surfaceSubtle

        ZStack {
            RoundedHexagonShape(pointOnHorizontal: true, cornerRadiusFraction: 0.22)
                .fill(bodyColor)

            Circle()
                .fill(circleFill)
                .frame(width: 388 * s, height: 388 * s)

            // Curved top trip name + curved upright bottom full date
            Canvas { ctx, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)

                drawArcText(
                    ctx: &ctx,
                    text: cleanedArcTitle(stamp.tripName, maxChars: 18),
                    center: center,
                    radius: 146 * s,
                    isBottomArc: false,
                    fontSize: max(6.0, 27 * s),
                    letterSpacingFactor: 1.05,
                    color: darkInk
                )

                drawArcText(
                    ctx: &ctx,
                    text: stamp.shortWeekdayFullDate,
                    center: center,
                    radius: 149 * s,
                    isBottomArc: true,
                    fontSize: max(5.8, 25 * s),
                    letterSpacingFactor: 1.04,
                    color: darkInk
                )
            }

            // Two-tone Keyline stopwatch icon + giant bold tabular time centered on circle equator
            VStack(spacing: max(3, 10 * s)) {
                twoToneKeylineIcon(
                    .timer,
                    size: max(12, 46 * s),
                    secondaryFill: colorScheme == .dark ? activePalette.surfaceLighter : bodyColor,
                    primaryInk: darkInk
                )

                Text(stamp.elapsedStopwatchDisplay)
                    .font(CadenceFonts.font(size: max(13, 82 * s), weight: .heavy, voice: .rounded, relativeTo: .largeTitle, tabular: true))
                    .foregroundStyle(darkInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .frame(width: 330 * s)
            }
            .offset(y: -14 * s)
        }
        .frame(width: width, height: height)
    }

    // MARK: - 3. Speed Stamp (Rose Barrel Shield — 337.9 × 455.6)

    @ViewBuilder
    private func speedStamp(width: CGFloat, height: CGFloat) -> some View {
        let s = height / 455.64
        let rimColor = activePalette.surfaceLighter
        let bodyColor = activePalette.surfaceDefault
        let pillFill = activePalette.surfaceSubtle
        let darkInk = activePalette.surfaceDarker
        let rimInset = max(4, 21 * s)

        ZStack {
            SpeedShieldShape()
                .fill(rimColor)

            SpeedShieldShape()
                .fill(bodyColor)
                .padding(rimInset)

            VStack(spacing: max(3, 14 * s)) {
                // Top: Elapsed HH:MM:SS + h:m:s
                VStack(spacing: max(0, -2 * s)) {
                    Text(stamp.elapsedClockFull)
                        .font(CadenceFonts.font(size: max(8.5, 36 * s), weight: .heavy, voice: .rounded, relativeTo: .headline, tabular: true))
                        .foregroundStyle(darkInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text("h:m:s")
                        .font(CadenceFonts.font(size: max(5.5, 18 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(darkInk)
                }

                // Middle: Soft blush squircle pill with giant average speed
                VStack(spacing: max(0, -10 * s)) {
                    Text("\(stamp.avgSpeedKmH)")
                        .font(CadenceFonts.font(size: max(18, 118 * s), weight: .heavy, voice: .rounded, relativeTo: .largeTitle, tabular: true))
                        .foregroundStyle(darkInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("km/h")
                        .font(CadenceFonts.font(size: max(6.5, 20 * s), weight: .heavy, voice: .rounded, relativeTo: .caption))
                        .foregroundStyle(darkInk)
                }
                .frame(width: 224 * s, height: 174 * s)
                .background(pillFill)
                .clipShape(RoundedRectangle(cornerRadius: 56 * s, style: .continuous))

                // Bottom: Distance + km
                VStack(spacing: max(0, -5 * s)) {
                    Text(stamp.distanceValueOnly)
                        .font(CadenceFonts.font(size: max(11, 58 * s), weight: .heavy, voice: .rounded, relativeTo: .title2, tabular: true))
                        .foregroundStyle(darkInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Text("km")
                        .font(CadenceFonts.font(size: max(5.8, 19 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(darkInk)
                }
            }
            .padding(.horizontal, rimInset + 10 * s)
            .padding(.vertical, rimInset + 16 * s)
        }
        .frame(width: width, height: height)
    }

    // MARK: - 4. Elevation Stamp (Amber Circle + Cream Hexagon — 455.6 × 455.6)

    @ViewBuilder
    private func elevationStamp(width: CGFloat, height: CGFloat) -> some View {
        let s = height / 455.64
        let outerColor = activePalette.surfaceDefault
        let snowPeakColor = activePalette.surfaceLighter
        let hexFill = activePalette.surfaceSubtle
        let darkInk = activePalette.surfaceDarker

        ZStack {
            Circle()
                .fill(outerColor)

            RoundedHexagonShape(pointOnHorizontal: false, cornerRadiusFraction: 0.24)
                .fill(hexFill)
                .padding(28 * s)

            // Upright curved bottom ride title (e.g. "ride trip name")
            Canvas { ctx, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                drawArcText(
                    ctx: &ctx,
                    text: cleanedArcTitle(stamp.tripName, maxChars: 18, preserveLowercase: true),
                    center: center,
                    radius: 150 * s,
                    isBottomArc: true,
                    fontSize: max(6.5, 29 * s),
                    letterSpacingFactor: 1.04,
                    color: darkInk
                )
            }

            // Two-tone Keyline snow-capped mountain + giant bold elevation gain
            VStack(spacing: max(2, 6 * s)) {
                twoToneKeylineIcon(
                    .mountain,
                    size: max(18, 86 * s),
                    secondaryFill: snowPeakColor,
                    primaryInk: darkInk
                )

                VStack(spacing: max(0, -10 * s)) {
                    Text("\(stamp.elevationGainM)")
                        .font(CadenceFonts.font(size: max(18, 118 * s), weight: .heavy, voice: .rounded, relativeTo: .largeTitle, tabular: true))
                        .foregroundStyle(darkInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .frame(width: 280 * s)

                    Text(isFr ? "m · Dénivelé +" : "m · Elevation gain")
                        .font(CadenceFonts.font(size: max(5.5, 17 * s), weight: .heavy, voice: .rounded, relativeTo: .caption2))
                        .foregroundStyle(darkInk)
                }
                .padding(.bottom, 52 * s)
            }
        }
        .frame(width: width, height: height)
    }

    // MARK: - Crisp Ghost Silhouette (for Unstamped "Ready to stamp" Previews)

    @ViewBuilder
    private func ghostSilhouetteView(width: CGFloat, height: CGFloat) -> some View {
        let minSide = min(width, height)
        let stroke = StrokeStyle(lineWidth: max(1.2, minSide * 0.022), lineCap: .round, dash: [4.5, 3.5])
        let ghostColor = PassportPaperPalette.ghostInk

        ZStack {
            switch activeStyle {
            case .distance:
                DistanceDiamondLozengeShape()
                    .fill(ghostColor.opacity(0.08))
                    .overlay(DistanceDiamondLozengeShape().stroke(ghostColor.opacity(0.65), style: stroke))
            case .elapsedTime:
                RoundedHexagonShape(pointOnHorizontal: true, cornerRadiusFraction: 0.22)
                    .fill(ghostColor.opacity(0.08))
                    .overlay(RoundedHexagonShape(pointOnHorizontal: true, cornerRadiusFraction: 0.22).stroke(ghostColor.opacity(0.65), style: stroke))
            case .speed:
                SpeedShieldShape()
                    .fill(ghostColor.opacity(0.08))
                    .overlay(SpeedShieldShape().stroke(ghostColor.opacity(0.65), style: stroke))
            case .elevation:
                Circle()
                    .fill(ghostColor.opacity(0.08))
                    .overlay(Circle().stroke(ghostColor.opacity(0.65), style: stroke))
            }

            VStack(spacing: max(1.5, minSide * 0.04)) {
                CadenceKeylineIcon(activeStyle.keylineIcon, size: max(12, minSide * 0.28))
                    .foregroundStyle(ghostColor.opacity(0.9))

                Text(ghostHeroLabel)
                    .font(CadenceFonts.font(size: max(8.5, minSide * 0.20), weight: .heavy, voice: .rounded, relativeTo: .caption2, tabular: true))
                    .foregroundStyle(ghostColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .padding(.horizontal, max(6, width * 0.14))
        }
        .frame(width: width, height: height)
    }

    private var ghostHeroLabel: String {
        switch activeStyle {
        case .distance:
            return stamp.formattedDistance
        case .elapsedTime:
            let totalMin = max(1, Int((stamp.movingTimeSeconds / 60.0).rounded()))
            let hrs = totalMin / 60
            let mins = totalMin % 60
            return hrs > 0 ? String(format: "%dh %02dm", hrs, mins) : "\(mins) min"
        case .speed:
            return "\(stamp.avgSpeedKmH) km/h"
        case .elevation:
            return "+\(stamp.elevationGainM) m"
        }
    }

    // MARK: - Two-Tone Keyline Duotone Vector Renderer

    /// Renders Cadence's native Keyline Duotone SVG layers with independent colors for the
    /// translucent duotone accent layer (e.g., snow peak / stopwatch dial) and primary solid ink.
    private func twoToneKeylineIcon(
        _ name: CadenceIconName,
        size: CGFloat,
        secondaryFill: Color,
        primaryInk: Color
    ) -> some View {
        Canvas { ctx, canvasSize in
            let rect = CGRect(origin: .zero, size: canvasSize)
            let lineWidth = max(1.2, (min(canvasSize.width, canvasSize.height) / 24.0) * 2.0)
            let layers = CadenceKeylineIcon.layers(for: name)

            for layer in layers {
                let path = CadenceSvgPathParser.parse(layer.d, in: rect)
                let isSecondaryLayer = (layer.fillOpacity > 0 && layer.fillOpacity < 0.85)
                    || (layer.strokeOpacity > 0 && layer.strokeOpacity < 0.85)
                let layerColor = isSecondaryLayer ? secondaryFill : primaryInk

                if layer.fillCurrentColor && layer.fillOpacity > 0 {
                    ctx.fill(
                        path,
                        with: .color(layerColor),
                        style: FillStyle(eoFill: layer.evenOddFill)
                    )
                }
                if layer.strokeCurrentColor && layer.strokeOpacity > 0 {
                    ctx.stroke(
                        path,
                        with: .color(layerColor),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    )
                }
            }
        }
        .frame(width: size, height: size)
    }

    // MARK: - Upright Curved Top & Bottom Arc Typography

    /// Draws centered text smoothly along either an upper convex arc (`isBottomArc == false`)
    /// or a lower upright concave smile arc (`isBottomArc == true`, reading left-to-right).
    private func drawArcText(
        ctx: inout GraphicsContext,
        text: String,
        center: CGPoint,
        radius: CGFloat,
        isBottomArc: Bool,
        fontSize: CGFloat,
        letterSpacingFactor: CGFloat,
        color: Color
    ) {
        let chars = Array(text)
        guard !chars.isEmpty, radius > 4 else { return }

        let font = CadenceFonts.font(size: fontSize, weight: .heavy, voice: .rounded, relativeTo: .caption)
        let widths: [CGFloat] = chars.map { ch in
            if ch == " " { return fontSize * 0.36 }
            if "IJL1|.,:".contains(ch) { return fontSize * 0.42 }
            if "MW@".contains(ch) { return fontSize * 0.86 }
            return fontSize * 0.64
        }

        let angularSteps: [CGFloat] = widths.map { ($0 * letterSpacingFactor) / radius }
        let totalSpan = angularSteps.reduce(0, +)
        // Clamp span cleanly so long names tighten gracefully rather than wrapping around the entire circle
        let maxSpan: CGFloat = isBottomArc ? 1.85 : 1.75
        let scaleSpan = totalSpan > maxSpan ? (maxSpan / totalSpan) : 1.0
        let adjustedSpan = totalSpan * scaleSpan

        if !isBottomArc {
            // Top convex arc centered around -pi/2 (12 o'clock), sweeping clockwise left-to-right
            var cursor = -CGFloat.pi / 2.0 - adjustedSpan / 2.0
            for (idx, ch) in chars.enumerated() {
                let step = angularSteps[idx] * scaleSpan
                let midAngle = cursor + step * 0.5
                cursor += step
                guard ch != " " else { continue }

                let pos = CGPoint(
                    x: center.x + radius * cos(midAngle),
                    y: center.y + radius * sin(midAngle)
                )
                ctx.drawLayer { layerCtx in
                    layerCtx.translateBy(x: pos.x, y: pos.y)
                    layerCtx.rotate(by: Angle(radians: Double(midAngle + .pi / 2.0)))
                    let glyph = Text(String(ch)).font(font).foregroundStyle(color)
                    layerCtx.draw(glyph, at: .zero, anchor: .center)
                }
            }
        } else {
            // Bottom upright concave arc centered around +pi/2 (6 o'clock), sweeping counter-clockwise left-to-right
            var cursor = CGFloat.pi / 2.0 + adjustedSpan / 2.0
            for (idx, ch) in chars.enumerated() {
                let step = angularSteps[idx] * scaleSpan
                let midAngle = cursor - step * 0.5
                cursor -= step
                guard ch != " " else { continue }

                let pos = CGPoint(
                    x: center.x + radius * cos(midAngle),
                    y: center.y + radius * sin(midAngle)
                )
                ctx.drawLayer { layerCtx in
                    layerCtx.translateBy(x: pos.x, y: pos.y)
                    layerCtx.rotate(by: Angle(radians: Double(midAngle - .pi / 2.0)))
                    let glyph = Text(String(ch)).font(font).foregroundStyle(color)
                    layerCtx.draw(glyph, at: .zero, anchor: .center)
                }
            }
        }
    }

    private func cleanedArcTitle(_ raw: String, maxChars: Int, preserveLowercase: Bool = false) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let formatted = preserveLowercase ? trimmed : trimmed.uppercased()
        if formatted.count <= maxChars { return formatted }
        return String(formatted.prefix(maxChars - 1)) + "…"
    }
}
