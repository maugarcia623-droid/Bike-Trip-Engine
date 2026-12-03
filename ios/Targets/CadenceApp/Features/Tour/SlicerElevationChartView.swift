import SwiftUI
import CadenceCore
import CadenceDesignSystem

/// Interactive elevation profile with per-stage color fills and draggable cut handles (`N1`, `N2`...).
public struct SlicerElevationChartView: View {
    public let spine: FullTourSpine
    public let cutDistancesKm: [Double]
    public let activeCutIdx: Int?
    public let scrubDistKm: Double?
    public let onSelectCut: (Int) -> Void
    public let onMoveCut: (Int, Double) -> Void
    public let onScrub: (Double?) -> Void

    @State private var draggingCutIdx: Int?
    @State private var lastHapticKm: Int = -1

    public init(
        spine: FullTourSpine,
        cutDistancesKm: [Double],
        activeCutIdx: Int?,
        scrubDistKm: Double?,
        onSelectCut: @escaping (Int) -> Void,
        onMoveCut: @escaping (Int, Double) -> Void,
        onScrub: @escaping (Double?) -> Void
    ) {
        self.spine = spine
        self.cutDistancesKm = cutDistancesKm
        self.activeCutIdx = activeCutIdx
        self.scrubDistKm = scrubDistKm
        self.onSelectCut = onSelectCut
        self.onMoveCut = onMoveCut
        self.onScrub = onScrub
    }

    public var body: some View {
        let totalKm = max(1.0, spine.totalDistanceKm)
        let profile = spine.elevationProfile

        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let height = max(1, geo.size.height)
            let chartTop: CGFloat = 26
            let chartBottom: CGFloat = height - 16
            let chartHeight = max(20, chartBottom - chartTop)

            let minEle = (profile.map(\.eleM).min() ?? 0) - 10
            let maxEle = max(minEle + 40, (profile.map(\.eleM).max() ?? 100) + 15)
            let eleSpan = max(1.0, maxEle - minEle)

            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    guard profile.count >= 2 else { return }

                    let boundaries = [0.0] + cutDistancesKm + [totalKm]

                    for stageIdx in 0..<(boundaries.count - 1) {
                        let startKm = boundaries[stageIdx]
                        let endKm = boundaries[stageIdx + 1]
                        let stageColor = Color(hex: GpxSlicerEngine.getStageColor(stageIdx))

                        var segmentPoints: [ElevationProfilePoint] = []
                        let startEle = GpxSlicerEngine.interpolateElevationAtDistance(profile, targetKm: startKm).eleM
                        segmentPoints.append(ElevationProfilePoint(distKm: startKm, eleM: startEle, gradePct: 0))
                        for pt in profile where pt.distKm > startKm && pt.distKm < endKm {
                            segmentPoints.append(pt)
                        }
                        let endEle = GpxSlicerEngine.interpolateElevationAtDistance(profile, targetKm: endKm).eleM
                        segmentPoints.append(ElevationProfilePoint(distKm: endKm, eleM: endEle, gradePct: 0))

                        var fillPath = Path()
                        var strokePath = Path()
                        for (i, pt) in segmentPoints.enumerated() {
                            let x = CGFloat(pt.distKm / totalKm) * width
                            let y = chartBottom - CGFloat((pt.eleM - minEle) / eleSpan) * chartHeight
                            if i == 0 {
                                fillPath.move(to: CGPoint(x: x, y: chartBottom))
                                fillPath.addLine(to: CGPoint(x: x, y: y))
                                strokePath.move(to: CGPoint(x: x, y: y))
                            } else {
                                fillPath.addLine(to: CGPoint(x: x, y: y))
                                strokePath.addLine(to: CGPoint(x: x, y: y))
                            }
                            if i == segmentPoints.count - 1 {
                                fillPath.addLine(to: CGPoint(x: x, y: chartBottom))
                                fillPath.closeSubpath()
                            }
                        }

                        context.fill(fillPath, with: .color(stageColor.opacity(0.24)))
                        context.stroke(strokePath, with: .color(stageColor), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                    }

                    // Scrub vertical indicator
                    if let scrub = scrubDistKm {
                        let sx = CGFloat(max(0, min(1, scrub / totalKm))) * width
                        var line = Path()
                        line.move(to: CGPoint(x: sx, y: chartTop))
                        line.addLine(to: CGPoint(x: sx, y: chartBottom))
                        context.stroke(line, with: .color(CadenceColors.ink.opacity(0.55)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let xFrac = max(0.0, min(1.0, Double(value.location.x / width)))
                            let targetKm = xFrac * totalKm

                            if draggingCutIdx == nil {
                                // Check if user grabbed near an existing cut handle (within 24pt)
                                var nearestIdx: Int?
                                var bestDistPt: CGFloat = 24
                                for (idx, cutKm) in cutDistancesKm.enumerated() {
                                    let cx = CGFloat(cutKm / totalKm) * width
                                    let d = abs(cx - value.location.x)
                                    if d < bestDistPt {
                                        bestDistPt = d
                                        nearestIdx = idx
                                    }
                                }
                                if let nearestIdx {
                                    draggingCutIdx = nearestIdx
                                    onSelectCut(nearestIdx)
                                }
                            }

                            if let cutIdx = draggingCutIdx {
                                onMoveCut(cutIdx, targetKm)
                                onScrub(targetKm)
                                let kmInt = Int(targetKm.rounded())
                                if kmInt != lastHapticKm {
                                    lastHapticKm = kmInt
                                    Task { @MainActor in CadenceHaptics.selection() }
                                }
                            } else {
                                onScrub(targetKm)
                            }
                        }
                        .onEnded { _ in
                            draggingCutIdx = nil
                            onScrub(nil)
                        }
                )

                // Draggable Cut Handle Pills
                ForEach(Array(cutDistancesKm.enumerated()), id: \.offset) { idx, cutKm in
                    let x = CGFloat(cutKm / totalKm) * width
                    let stageColor = Color(hex: GpxSlicerEngine.getStageColor(idx))
                    let isSelected = activeCutIdx == idx || draggingCutIdx == idx

                    let lineHeight = max(12, chartBottom - 26)
                    let totalHandleH = 20 + lineHeight
                    VStack(spacing: 0) {
                        Text("N\(idx + 1)")
                            .font(CadenceFonts.font(size: 10, weight: .bold, voice: .rounded, relativeTo: .caption2))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(stageColor)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().strokeBorder(isSelected ? CadenceColors.volt : .white, lineWidth: isSelected ? 2 : 1)
                            )

                        Rectangle()
                            .fill(stageColor)
                            .frame(width: isSelected ? 2.5 : 1.5, height: lineHeight)
                    }
                    .position(x: max(18, min(width - 18, x)), y: 6 + totalHandleH / 2)
                    .allowsHitTesting(false)
                }

                // Bottom distance ticks + Scrub readout
                HStack {
                    Text("0 km")
                    Spacer()
                    if let scrub = scrubDistKm {
                        let ele = GpxSlicerEngine.interpolateElevationAtDistance(profile, targetKm: scrub)
                        Text("\(Int(scrub.rounded())) km · \(Int(ele.eleM.rounded())) m")
                            .foregroundStyle(CadenceColors.ink)
                            .fontWeight(.semibold)
                    } else {
                        Text("\(Int((totalKm / 2).rounded())) km")
                    }
                    Spacer()
                    Text("\(Int(totalKm.rounded())) km")
                }
                .font(CadenceFonts.font(size: 10, weight: .medium, voice: .rounded, relativeTo: .caption2))
                .foregroundStyle(CadenceColors.inkMuted)
                .padding(.horizontal, 6)
                .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(height: 118)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(CadenceColors.pod)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
