import SwiftUI

/// Horizontal dashed lane divider (`1pt` tall, `6pt` dash / `6pt` gap).
public struct LaneDivider: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height / 2))
            path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            context.stroke(
                path,
                with: .color(CadenceColors.laneDash),
                style: StrokeStyle(lineWidth: 1, dash: [6, 6])
            )
        }
        .frame(height: 1)
        .accessibilityHidden(true)
    }
}

/// Vertical dashed road spine (`2pt` wide, `7pt` dash / `7pt` gap) for the Reverse Timeline.
public struct LaneSpine: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: size.width / 2, y: 0))
            path.addLine(to: CGPoint(x: size.width / 2, y: size.height))
            context.stroke(
                path,
                with: .color(CadenceColors.laneDashStrong),
                style: StrokeStyle(lineWidth: 2, dash: [7, 7])
            )
        }
        .frame(width: 2)
        .accessibilityHidden(true)
    }
}

/// Diagonal `-45°` chevron asphalt hatch (`1.5pt` stroke at `7pt` intervals + `1pt` inset border).
public struct TarmacHatch: View {
    private let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = CadenceGeometry.podRadius) {
        self.cornerRadius = cornerRadius
    }

    public var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 7
            let maxSpan = size.width + size.height
            var path = Path()
            var offset: CGFloat = -size.height
            while offset < maxSpan {
                path.move(to: CGPoint(x: offset, y: size.height))
                path.addLine(to: CGPoint(x: offset + size.height, y: 0))
                offset += spacing
            }
            context.stroke(path, with: .color(CadenceColors.tarmacHatch), lineWidth: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(CadenceColors.tarmacHatchBorder, lineWidth: 1)
        )
        .accessibilityHidden(true)
    }
}

/// Diagonal `-45°` painted data-viz overlay (`2pt` stroke at `6pt` intervals) for unpaved/zone bars.
public struct PaintHatch: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 6
            let maxSpan = size.width + size.height
            var path = Path()
            var offset: CGFloat = -size.height
            while offset < maxSpan {
                path.move(to: CGPoint(x: offset, y: size.height))
                path.addLine(to: CGPoint(x: offset + size.height, y: 0))
                offset += spacing
            }
            context.stroke(path, with: .color(Color.black.opacity(0.16)), lineWidth: 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Status beacon dot (`green`, `amber`, `red`, `volt`, `lime`, `muted`) with optional gentle breathing.
public struct BeaconDot: View {
    public enum Tone: Sendable {
        case green
        case amber
        case red
        case volt
        case lime
        case muted
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    private let tone: Tone
    private let size: CGFloat
    private let animated: Bool

    public init(tone: Tone, size: CGFloat = 6, animated: Bool = false) {
        self.tone = tone
        self.size = size
        self.animated = animated
    }

    private var color: Color {
        switch tone {
        case .green: return CadenceColors.beaconGreen
        case .amber: return CadenceColors.beaconAmber
        case .red: return CadenceColors.beaconRed
        case .volt: return CadenceColors.volt
        case .lime: return CadenceColors.voltLime
        case .muted: return CadenceColors.inkMuted.opacity(0.6)
        }
    }

    private var shadowColor: Color {
        switch tone {
        case .volt: return CadenceColors.volt.opacity(0.45)
        case .lime: return CadenceColors.voltLime.opacity(0.45)
        case .amber: return CadenceColors.beaconAmber.opacity(0.45)
        case .red: return CadenceColors.beaconRed.opacity(0.50)
        case .green, .muted: return .clear
        }
    }

    public var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: shadowColor, radius: 6, x: 0, y: 0)
            .opacity(animated && !reduceMotion && pulsing ? 0.55 : 1.0)
            .onAppear {
                guard animated && !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    pulsing = true
                }
            }
            .accessibilityHidden(true)
    }
}
