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
}

/// Interactive elevation profile strip with 1:1 finger scrubbing (`DragGesture(minimumDistance: 0)`),
/// live km / elevation / grade readout, and continuous `onScrubDistanceKm` callback for `CadenceMap`.
public struct ElevationTerrainStripView: View {
    private let profile: [ElevationProfilePoint]
    private let totalDistanceKm: Double
    private let compact: Bool
    private let scrubDistanceKm: Double?
    private let onScrubDistanceKm: ((Double?) -> Void)?

    @State private var internalScrubFraction: Double?

    public init(
        profile: [ElevationProfilePoint],
        totalDistanceKm: Double,
        compact: Bool = false,
        scrubDistanceKm: Double? = nil,
        onScrubDistanceKm: ((Double?) -> Void)? = nil
    ) {
        self.profile = profile
        self.totalDistanceKm = max(0.1, totalDistanceKm)
        self.compact = compact
        self.scrubDistanceKm = scrubDistanceKm
        self.onScrubDistanceKm = onScrubDistanceKm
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

    public var body: some View {
        let chartHeight: CGFloat = compact ? 68 : 88

        VStack(alignment: .leading, spacing: 8) {
            if let pt = activePoint {
                HStack(spacing: 8) {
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
                        .foregroundStyle(pt.gradePct >= 6 ? CadenceColors.beaconAmber : CadenceColors.inkSecondary)
                    Spacer()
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

                        var linePath = Path()
                        linePath.move(to: points[0])
                        for pt in points.dropFirst() {
                            linePath.addLine(to: pt)
                        }

                        var areaPath = linePath
                        areaPath.addLine(to: CGPoint(x: size.width, y: size.height))
                        areaPath.addLine(to: CGPoint(x: 0, y: size.height))
                        areaPath.closeSubpath()

                        context.fill(areaPath, with: .color(CadenceColors.ink.opacity(0.08)))
                        context.stroke(
                            linePath,
                            with: .color(CadenceColors.inkSecondary),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                        )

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
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        guard let minE = profile.map(\.eleM).min(),
              let maxE = profile.map(\.eleM).max()
        else { return "Elevation profile unavailable" }
        return "Elevation profile over \(Int(totalDistanceKm.rounded())) kilometers, ranging from \(Int(minE.rounded())) to \(Int(maxE.rounded())) meters"
    }
}
