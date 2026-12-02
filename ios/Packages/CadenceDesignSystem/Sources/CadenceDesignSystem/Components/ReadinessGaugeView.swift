import SwiftUI
import CadenceCore

/// Pure geometry matching `src/components/dashboard/RideReadinessGauge.tsx` clock angles.
public enum ReadinessGaugeGeometry {
    public struct SegmentSpec: Sendable, Equatable {
        public let level: ReadinessLevel
        public let startDegrees: Double
        public let endDegrees: Double
        public let lo: Int
        public let hi: Int
    }

    public static let segments: [SegmentSpec] = [
        SegmentSpec(level: "needs-change", startDegrees: 230, endDegrees: 298, lo: 0, hi: 44),
        SegmentSpec(level: "worth-tweak", startDegrees: 326, endDegrees: 394, lo: 45, hi: 74),
        SegmentSpec(level: "good-to-go", startDegrees: 422, endDegrees: 490, lo: 75, hi: 100),
    ]

    public static func knobAngle(score: Int) -> Double {
        let clamped = min(100, max(0, score))
        let seg = segments.first { clamped <= $0.hi } ?? segments[segments.count - 1]
        let span = max(1, seg.hi - seg.lo)
        let t = min(1.0, max(0.0, Double(clamped - seg.lo) / Double(span)))
        return seg.startDegrees + t * (seg.endDegrees - seg.startDegrees)
    }

    /// Converts clock degrees (0° = 12 o'clock, increasing clockwise) into SwiftUI point coordinates.
    public static func pointOnCircle(center: CGPoint, radius: CGFloat, clockDegrees: Double) -> CGPoint {
        let rad = clockDegrees * .pi / 180.0
        return CGPoint(
            x: center.x + radius * CGFloat(sin(rad)),
            y: center.y - radius * CGFloat(cos(rad))
        )
    }
}

/// Circular 3-segment Ride Readiness gauge with spring knob sweep, centered tabular score,
/// bottom Keyline Duotone status icon bubble, and full VoiceOver meter semantics.
public struct ReadinessGaugeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedAngle: Double = ReadinessGaugeGeometry.segments[0].startDegrees

    private let score: Int
    private let level: ReadinessLevel
    private let label: String
    private let size: CGFloat
    private let showIcon: Bool

    public init(
        score: Int,
        level: ReadinessLevel,
        label: String,
        size: CGFloat = 112,
        showIcon: Bool = true
    ) {
        self.score = min(100, max(0, score))
        self.level = level
        self.label = label
        self.size = size
        self.showIcon = showIcon
    }

    private var activeSegmentColor: Color {
        switch level {
        case "needs-change":
            return CadenceColors.adaptive(lightHex: "#FB7185", darkHex: "#F43F5E")
        case "worth-tweak":
            return CadenceColors.adaptive(lightHex: "#FCD34D", darkHex: "#FBBF24")
        default:
            return CadenceColors.adaptive(lightHex: "#10B981", darkHex: "#34D399")
        }
    }

    private var inactiveTrackColor: Color {
        CadenceColors.adaptive(lightHex: "#EBE9E3", darkHex: "#FFFFFF", darkAlpha: 0.10)
    }

    private var knobColor: Color {
        switch level {
        case "needs-change":
            return CadenceColors.adaptive(lightHex: "#9F1239", darkHex: "#4C0519")
        case "worth-tweak":
            return CadenceColors.adaptive(lightHex: "#D97706", darkHex: "#451A03")
        default:
            return CadenceColors.adaptive(lightHex: "#064E3B", darkHex: "#022C22")
        }
    }

    private var bubbleGlyph: CadenceIconName {
        switch level {
        case "needs-change": return .octagonX
        case "worth-tweak": return .eye
        default: return .circleDashedCheck
        }
    }

    private var bubbleGlyphColor: Color {
        switch level {
        case "needs-change":
            return CadenceColors.hex("#4C0519")
        case "worth-tweak":
            return CadenceColors.adaptive(lightHex: "#78350F", darkHex: "#451A03")
        default:
            return CadenceColors.adaptive(lightHex: "#FFFFFF", darkHex: "#022C22")
        }
    }

    public var body: some View {
        let scale = size / 120.0
        let radius = 46.0 * scale
        let strokeWidth = 12.0 * scale
        let knobDiameter = 15.0 * scale
        let bubbleSize = round(26.0 * max(0.85, scale))
        let fontSize = round((score >= 100 ? 28.0 : 32.0) * scale)
        let targetAngle = ReadinessGaugeGeometry.knobAngle(score: score)

        ZStack {
            // Static 3-arc gauge track
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                for seg in ReadinessGaugeGeometry.segments {
                    var path = Path()
                    path.addArc(
                        center: center,
                        radius: radius,
                        startAngle: .degrees(seg.startDegrees - 90),
                        endAngle: .degrees(seg.endDegrees - 90),
                        clockwise: false
                    )
                    let segColor = seg.level == level ? activeSegmentColor : inactiveTrackColor
                    context.stroke(
                        path,
                        with: .color(segColor),
                        style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                    )
                }
            }

            // Animated native knob (SwiftUI rotationEffect animates reliably, unlike Canvas)
            Circle()
                .fill(knobColor)
                .frame(width: knobDiameter, height: knobDiameter)
                .offset(y: -radius)
                .rotationEffect(.degrees(animatedAngle))

            Text("\(score)")
                .font(CadenceFonts.font(size: fontSize, weight: .bold, voice: .rounded, relativeTo: .title, tabular: true))
                .foregroundStyle(CadenceColors.ink)
                .offset(y: showIcon ? -3 * scale : 0)

            if showIcon {
                ZStack {
                    Circle()
                        .fill(activeSegmentColor)
                    CadenceKeylineIcon(bubbleGlyph, size: bubbleSize * 0.62)
                        .foregroundStyle(bubbleGlyphColor)
                }
                .frame(width: bubbleSize, height: bubbleSize)
                .offset(y: radius)
            }
        }
        .frame(width: size, height: size)
        .onAppear {
            if reduceMotion {
                animatedAngle = targetAngle
            } else {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                    animatedAngle = targetAngle
                }
            }
        }
        .onChange(of: targetAngle) { _, newValue in
            if reduceMotion {
                animatedAngle = newValue
            } else {
                withAnimation(CadenceMotion.standardSpring) {
                    animatedAngle = newValue
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(score) / 100")
    }
}
