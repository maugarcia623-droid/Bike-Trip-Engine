import SwiftUI

/// Blueprint 3: Cycling Metric Pill (`MetricPillView`) inside Bento cards for KPIs, units, and beacon status.
public struct MetricPillView: View {
    public enum Variant: Sendable {
        case volt
        case lime
        case amber
        case red
        case zinc
    }

    private let label: String
    private let value: String
    private let unit: String?
    private let subValue: String?
    private let variant: Variant
    private let systemImage: String?

    public init(
        label: String,
        value: String,
        unit: String? = nil,
        subValue: String? = nil,
        variant: Variant = .zinc,
        systemImage: String? = nil
    ) {
        self.label = label
        self.value = value
        self.unit = unit
        self.subValue = subValue
        self.variant = variant
        self.systemImage = systemImage
    }

    private var backgroundColor: Color {
        switch variant {
        case .volt:
            return CadenceColors.adaptive(lightHex: "#F2F455", darkHex: "#202023")
        case .lime:
            return CadenceColors.adaptive(lightHex: "#CAF164", darkHex: "#202023")
        case .amber, .red, .zinc:
            return CadenceColors.pod
        }
    }

    private var primaryColor: Color {
        switch variant {
        case .volt, .lime:
            return CadenceColors.adaptive(lightHex: "#111111", darkHex: "#F5F5F7")
        case .red:
            return CadenceColors.beaconRed
        case .amber, .zinc:
            return CadenceColors.ink
        }
    }

    private var secondaryColor: Color {
        switch variant {
        case .volt, .lime:
            return CadenceColors.adaptive(lightHex: "#111111", lightAlpha: 0.72, darkHex: "#84848C", darkAlpha: 1.0)
        case .amber, .red, .zinc:
            return CadenceColors.inkMuted
        }
    }

    private var beaconTone: BeaconDot.Tone {
        switch variant {
        case .volt: return .volt
        case .lime: return .lime
        case .amber: return .amber
        case .red: return .red
        case .zinc: return .muted
        }
    }

    public var body: some View {
        let isVoltOrLime = (variant == .volt || variant == .lime)
        ConcentricPod(backgroundColor: backgroundColor, showsBorder: !isVoltOrLime) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    BeaconDot(tone: beaconTone, size: 6)
                    Text(label)
                        .cadenceFont(.caption, voice: .rounded)
                        .foregroundStyle(secondaryColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    Spacer(minLength: 4)
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(secondaryColor)
                            .accessibilityHidden(true)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(value)
                            .cadenceFont(.kpi)
                            .foregroundStyle(primaryColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if let unit {
                            Text(unit)
                                .cadenceFont(.caption)
                                .foregroundStyle(secondaryColor)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }

                    if let subValue {
                        Text(subValue)
                            .cadenceFont(.caption)
                            .foregroundStyle(secondaryColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.78)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .overlay {
            if isVoltOrLime {
                RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                    .strokeBorder(
                        CadenceColors.adaptive(
                            lightHex: "#A3B300", lightAlpha: 0.45,
                            darkHex: "#FFFFFF", darkAlpha: 0.08
                        ),
                        lineWidth: 1
                    )
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        var parts = [label, value]
        if let unit { parts.append(unit) }
        if let subValue { parts.append(subValue) }
        return parts.joined(separator: ", ")
    }
}
