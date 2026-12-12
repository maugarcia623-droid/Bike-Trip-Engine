import SwiftUI
import CadenceCore

/// Pure sampling & coordinate projection helpers for `ElevationTerrainStripView`.
public enum ElevationStripSampler {
    public static func samplePoint(
        atFraction fraction: Double,
        in profile: [ElevationProfilePoint]
    ) -> ElevationProfilePoint? {
        guard !profile.isEmpty else { return nil }
        if profile.count == 1 { return profile[0] }

        let clamped = min(1.0, max(0.0, fraction))
        let maxDist = max(0.001, profile[profile.count - 1].distKm)
        let targetDist = clamped * maxDist

        return profile.min { abs($0.distKm - targetDist) < abs($1.distKm - targetDist) }
    }

    public static func normalizedCoordinates(
        for profile: [ElevationProfilePoint],
        width: CGFloat,
        height: CGFloat,
        padding: CGFloat = 10
    ) -> [CGPoint] {
        guard !profile.isEmpty, width > 0, height > padding * 2 else { return [] }
        let elevations = profile.map(\.eleM)
        let minEle = elevations.min() ?? 0
        let maxEle = max(elevations.max() ?? 0, minEle + 15)
        let spanEle = max(15.0, maxEle - minEle)
        let maxDist = max(0.1, profile[profile.count - 1].distKm)
        let usableH = height - padding * 2

        return profile.map { pt in
            let x = CGFloat(pt.distKm / maxDist) * width
            let y = height - padding - CGFloat((pt.eleM - minEle) / spanEle) * usableH
            return CGPoint(x: x, y: y)
        }
    }

    public static func sampleWindSector(
        atDistanceKm km: Double,
        in sectors: [RouteSectorForecast]
    ) -> RouteSectorForecast? {
        guard !sectors.isEmpty else { return nil }
        return sectors.first { km >= $0.startKm - 0.05 && km <= $0.endKm + 0.05 } ?? sectors.last
    }
}

/// Interactive elevation profile strip colored by steepness/effort with an optional
/// dedicated wind ribbon directly underneath, 1:1 finger scrubbing, live km / elevation /
/// grade / wind / estimated speed readout, and `onScrubDistanceKm` callback for `CadenceMap`.
public struct ElevationTerrainStripView: View {
    private let profile: [ElevationProfilePoint]
    private let totalDistanceKm: Double
    private let compact: Bool
    private let scrubDistanceKm: Double?
    private let onScrubDistanceKm: ((Double?) -> Void)?
    private let windSectors: [RouteSectorForecast]
    private let lang: CadenceLang

    @State private var internalScrubFraction: Double?

    public init(
        profile: [ElevationProfilePoint],
        totalDistanceKm: Double,
        compact: Bool = false,
        scrubDistanceKm: Double? = nil,
        onScrubDistanceKm: ((Double?) -> Void)? = nil,
        windSectors: [RouteSectorForecast] = [],
        lang: CadenceLang = .en
    ) {
        self.profile = profile
        self.totalDistanceKm = max(0.1, totalDistanceKm)
        self.compact = compact
        self.scrubDistanceKm = scrubDistanceKm
        self.onScrubDistanceKm = onScrubDistanceKm
        self.windSectors = windSectors
        self.lang = lang
    }

    private var activeFraction: Double? {
        if let ext = scrubDistanceKm {
            return min(1.0, max(0.0, ext / totalDistanceKm))
        }
        return internalScrubFraction
    }

    private var activePoint: ElevationProfilePoint? {
        guard let frac = activeFraction else { return nil }
        return ElevationStripSampler.samplePoint(atFraction: frac, in: profile)
    }

    private var activeWindSector: RouteSectorForecast? {
        guard let pt = activePoint, !windSectors.isEmpty else { return nil }
        return ElevationStripSampler.sampleWindSector(atDistanceKm: pt.distKm, in: windSectors)
    }

    /// Maps local steepness + opposing wind into a clear effort/steepness color:
    /// emerald (easy/flat) -> lime (gentle rolling) -> amber (climb / headwind drag) -> orange -> rose (steep/hard).
    private func effortColor(gradePct: Double, headwindKmH: Double) -> Color {
        // Every ~12 km/h of headwind feels roughly like +1% extra grade on effort
        let windEquivGrade = max(0.0, headwindKmH) / 12.0
        let feltGrade = gradePct + windEquivGrade
        if feltGrade < 0.8 {
            return Color(red: 0.06, green: 0.73, blue: 0.51) // emerald
        } else if feltGrade < 2.5 {
            return Color(red: 0.52, green: 0.80, blue: 0.09) // lime
        } else if feltGrade < 4.5 {
            return Color(red: 0.96, green: 0.62, blue: 0.04) // amber
        } else if feltGrade < 7.0 {
            return Color(red: 0.98, green: 0.45, blue: 0.09) // orange
        } else {
            return Color(red: 0.96, green: 0.25, blue: 0.37) // rose
        }
    }

    public var body: some View {
        let chartHeight: CGFloat = compact ? 68 : 88

        VStack(alignment: .leading, spacing: 8) {
            if let pt = activePoint {
                HStack(spacing: 6) {
                    BeaconDot(tone: .volt, size: 6)
                    Text(String(format: "km %.1f", pt.distKm))
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.ink)
                    Text("·")
                        .foregroundStyle(CadenceColors.inkMuted)
                    Text("\(Int(pt.eleM.rounded())) m")
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(CadenceColors.ink)
                    Text("·")
                        .foregroundStyle(CadenceColors.inkMuted)
                    Text(String(format: "%+.1f%%", pt.gradePct))
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(pt.gradePct >= 4 ? CadenceColors.beaconAmber : CadenceColors.inkSecondary)

                    if let sec = activeWindSector {
                        Spacer(minLength: 4)
                        let estSpd = Int((sec.estimatedSpeedKmH ?? sec.effectiveSpeedKmH).rounded())
                        Text("\(RouteWindRibbonView.shortWindLabel(for: sec, lang: lang)) · ~\(estSpd) km/h")
                            .font(CadenceFonts.font(size: 11, weight: .semibold, voice: .rounded, relativeTo: .caption2, tabular: true))
                            .foregroundStyle(CadenceColors.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    } else {
                        Spacer()
                    }
                }
            }

            GeometryReader { geo in
                let points = ElevationStripSampler.normalizedCoordinates(
                    for: profile,
                    width: geo.size.width,
                    height: geo.size.height,
                    padding: 10
                )

                ZStack(alignment: .topLeading) {
                    Canvas { context, size in
                        guard points.count >= 2 else { return }

                        // Color each elevation segment by steepness/effort
                        for idx in 1..<points.count {
                            let p0 = points[idx - 1]
                            let p1 = points[idx]
                            let pt = profile[idx]
                            let midKm = (profile[idx - 1].distKm + pt.distKm) * 0.5
                            let hw = ElevationStripSampler.sampleWindSector(atDistanceKm: midKm, in: windSectors)?.effectiveHeadwindKmH ?? 0.0
                            let segColor = effortColor(gradePct: pt.gradePct, headwindKmH: hw)

                            var fillSeg = Path()
                            fillSeg.move(to: p0)
                            fillSeg.addLine(to: p1)
                            fillSeg.addLine(to: CGPoint(x: p1.x, y: size.height))
                            fillSeg.addLine(to: CGPoint(x: p0.x, y: size.height))
                            fillSeg.closeSubpath()
                            context.fill(fillSeg, with: .color(segColor.opacity(0.22)))

                            var strokeSeg = Path()
                            strokeSeg.move(to: p0)
                            strokeSeg.addLine(to: p1)
                            context.stroke(
                                strokeSeg,
                                with: .color(segColor),
                                style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
                            )
                        }

                        if let frac = activeFraction,
                           let sampled = ElevationStripSampler.samplePoint(atFraction: frac, in: profile) {
                            let x = CGFloat(frac) * size.width
                            var cursorLine = Path()
                            cursorLine.move(to: CGPoint(x: x, y: 0))
                            cursorLine.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(
                                cursorLine,
                                with: .color(CadenceColors.ink.opacity(0.45)),
                                style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                            )

                            let elevations = profile.map(\.eleM)
                            let minE = elevations.min() ?? 0
                            let maxE = max(elevations.max() ?? 0, minE + 15)
                            let y = size.height - 10 - CGFloat((sampled.eleM - minE) / max(15, maxE - minE)) * (size.height - 20)

                            let dotRect = CGRect(x: x - 6, y: y - 6, width: 12, height: 12)
                            context.fill(Path(ellipseIn: dotRect), with: .color(CadenceColors.volt))
                            context.stroke(Path(ellipseIn: dotRect), with: .color(CadenceColors.ink), lineWidth: 2)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let frac = min(1.0, max(0.0, Double(drag.location.x / max(1, geo.size.width))))
                            internalScrubFraction = frac
                            onScrubDistanceKm?(frac * totalDistanceKm)
                        }
                        .onEnded { _ in
                            internalScrubFraction = nil
                            onScrubDistanceKm?(nil)
                        }
                )
            }
            .frame(height: chartHeight)
            .background(CadenceColors.pod)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))

            if !windSectors.isEmpty {
                RouteWindRibbonView(
                    sectors: windSectors,
                    lang: lang,
                    activeDistanceKm: activePoint?.distKm,
                    compact: compact
                )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        guard let minE = profile.map(\.eleM).min(),
              let maxE = profile.map(\.eleM).max()
        else { return "Elevation profile unavailable" }
        return "Elevation profile colored by effort over \(Int(totalDistanceKm.rounded())) kilometers, ranging from \(Int(minE.rounded())) to \(Int(maxE.rounded())) meters"
    }
}
