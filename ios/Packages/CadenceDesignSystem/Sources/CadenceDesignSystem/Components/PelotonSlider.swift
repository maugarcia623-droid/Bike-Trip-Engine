import SwiftUI

/// Pure math helpers for snapping and normalizing `PelotonSlider` values.
public enum PelotonSliderMath {
    public static func snap(_ value: Double, in range: ClosedRange<Double>, step: Double) -> Double {
        let clamped = min(max(value, range.lowerBound), range.upperBound)
        guard step > 0 else { return clamped }
        let stepsFromLower = ((clamped - range.lowerBound) / step).rounded()
        let snapped = range.lowerBound + stepsFromLower * step
        return min(max(snapped, range.lowerBound), range.upperBound)
    }

    public static func fraction(for value: Double, in range: ClosedRange<Double>) -> Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(1.0, max(0.0, (value - range.lowerBound) / span))
    }

    public static func value(forFraction fraction: Double, in range: ClosedRange<Double>, step: Double) -> Double {
        let clampedFrac = min(1.0, max(0.0, fraction))
        let raw = range.lowerBound + clampedFrac * (range.upperBound - range.lowerBound)
        return snap(raw, in: range, step: step)
    }
}

/// Tire-inspired full-radius slider with 1:1 direct drag tracking, 44pt HIG hit zone,
/// haptic tick feedback on step change, and VoiceOver adjustable support.
public struct PelotonSlider: View {
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let accentColor: Color
    private let label: String
    private let valueFormatter: (Double) -> String

    @State private var lastHapticValue: Double?

    public init(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double = 1.0,
        accentColor: Color = CadenceColors.volt,
        label: String = "Value",
        valueFormatter: @escaping (Double) -> String = { String(format: "%.1f", $0) }
    ) {
        self._value = value
        self.range = range
        self.step = step
        self.accentColor = accentColor
        self.label = label
        self.valueFormatter = valueFormatter
    }

    public var body: some View {
        GeometryReader { geo in
            let trackWidth = max(1, geo.size.width)
            let thumbSize: CGFloat = 22
            let usableWidth = max(1, trackWidth - thumbSize)
            let frac = PelotonSliderMath.fraction(for: value, in: range)
            let thumbOffset = frac * usableWidth

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(CadenceColors.chip)
                    .frame(height: 8)

                Capsule()
                    .fill(accentColor)
                    .frame(width: thumbOffset + thumbSize / 2, height: 8)

                Circle()
                    .fill(CadenceColors.card)
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(
                        Circle()
                            .strokeBorder(CadenceColors.ink, lineWidth: 2.5)
                    )
                    .shadow(color: Color.black.opacity(0.16), radius: 3, x: 0, y: 1)
                    .offset(x: thumbOffset)
            }
            .frame(height: CadenceGeometry.minTouchTarget)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let dragFrac = (drag.location.x - thumbSize / 2) / usableWidth
                        let snapped = PelotonSliderMath.value(forFraction: dragFrac, in: range, step: step)
                        if snapped != value {
                            value = snapped
                            if lastHapticValue != snapped {
                                lastHapticValue = snapped
                                Task { @MainActor in
                                    CadenceHaptics.selection()
                                }
                            }
                        }
                    }
                    .onEnded { _ in
                        lastHapticValue = nil
                    }
            )
        }
        .frame(height: CadenceGeometry.minTouchTarget)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(valueFormatter(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                value = PelotonSliderMath.snap(value + step, in: range, step: step)
            case .decrement:
                value = PelotonSliderMath.snap(value - step, in: range, step: step)
            @unknown default:
                break
            }
        }
    }
}
