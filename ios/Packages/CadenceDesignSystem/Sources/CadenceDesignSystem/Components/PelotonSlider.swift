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

/// Apple's native SwiftUI system `Slider` with Cadence's adaptive tint, range clamping,
/// and accessibility label/value formatting.
public struct PelotonSlider: View {
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double
    private let accentColor: Color
    private let label: String
    private let valueFormatter: ((Double) -> String)?

    public init(
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double = 1.0,
        accentColor: Color = CadenceChipTokens.tokens(for: LayeredTokenTheme.yellowVest).selectedRing,
        label: String = "Value",
        valueFormatter: ((Double) -> String)? = nil
    ) {
        self._value = value
        self.range = range
        self.step = step
        self.accentColor = accentColor
        self.label = label
        self.valueFormatter = valueFormatter
    }

    private var snappedValue: Binding<Double> {
        Binding(
            get: { min(max(value, range.lowerBound), range.upperBound) },
            set: { newValue in
                let snapped = PelotonSliderMath.snap(newValue, in: range, step: step)
                if snapped != value {
                    value = snapped
                }
            }
        )
    }

    public var body: some View {
        Group {
            if let valueFormatter {
                systemSlider
                    .accessibilityValue(valueFormatter(snappedValue.wrappedValue))
            } else {
                systemSlider
            }
        }
        .labelsHidden()
        .tint(accentColor)
        .accessibilityLabel(label)
    }

    private var systemSlider: some View {
        Slider(value: snappedValue, in: range) {
            Text(label)
        }
    }
}
