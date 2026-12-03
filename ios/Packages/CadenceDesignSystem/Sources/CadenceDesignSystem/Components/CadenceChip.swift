import SwiftUI
import CadenceCore

/// Blueprint 2: 4-Layer unified-hue interactive selector chip with zero layout shift
/// and Apple HIG 44pt minimum touch hit area.
public struct CadenceChip: View {
    private let label: String
    private let theme: LayeredTokenTheme
    private let keylineIcon: CadenceIconName?
    private let systemImage: String?
    private let isSelected: Bool
    private let isDisabled: Bool
    private let action: () -> Void

    public init(
        _ label: String,
        theme: LayeredTokenTheme,
        icon: CadenceIconName? = nil,
        systemImage: String? = nil,
        isSelected: Bool,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.theme = theme
        self.keylineIcon = icon
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.isDisabled = isDisabled
        self.action = action
    }

    public init(
        _ label: String,
        chipTheme: ChipTheme,
        icon: CadenceIconName? = nil,
        systemImage: String? = nil,
        isSelected: Bool,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            label,
            theme: LayeredTokenTheme(chipTheme),
            icon: icon,
            systemImage: systemImage,
            isSelected: isSelected,
            isDisabled: isDisabled,
            action: action
        )
    }

    public var body: some View {
        let tokens = CadenceChipTokens.tokens(for: theme)

        Button {
            Task { @MainActor in
                CadenceHaptics.selection()
            }
            action()
        } label: {
            HStack(spacing: 6) {
                if let keylineIcon {
                    CadenceKeylineIcon(keylineIcon, size: 14)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .accessibilityHidden(true)
                }
                Text(label)
                    .cadenceFont(.chip)
                    .lineLimit(1)
            }
            .foregroundStyle(tokens.primary)
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(tokens.surface)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? tokens.selectedRing : .clear, lineWidth: 2)
            )
            .frame(minHeight: CadenceGeometry.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1.0)
        .cadenceAnimation(CadenceMotion.snappySpring, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Non-interactive 4-layer status pill badge.
public struct CadenceBadge: View {
    public enum Size: Sendable {
        case sm
        case md
    }

    private let label: String
    private let theme: LayeredTokenTheme
    private let keylineIcon: CadenceIconName?
    private let systemImage: String?
    private let size: Size

    public init(
        _ label: String,
        theme: LayeredTokenTheme,
        icon: CadenceIconName? = nil,
        systemImage: String? = nil,
        size: Size = .sm
    ) {
        self.label = label
        self.theme = theme
        self.keylineIcon = icon
        self.systemImage = systemImage
        self.size = size
    }

    public var body: some View {
        let tokens = CadenceChipTokens.tokens(for: theme)
        let hPad: CGFloat = size == .sm ? 8 : 10
        let vPad: CGFloat = size == .sm ? 4 : 5

        HStack(spacing: 5) {
            if let keylineIcon {
                CadenceKeylineIcon(keylineIcon, size: size == .sm ? 12 : 14)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: size == .sm ? 11 : 13, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .accessibilityHidden(true)
            }
            Text(label)
                .cadenceFont(size == .sm ? .eyebrow : .chip)
                .lineLimit(1)
        }
        .foregroundStyle(tokens.primary)
        .padding(.horizontal, hPad)
        .padding(.vertical, vPad)
        .background(tokens.surface)
        .clipShape(Capsule())
    }
}

/// Blueprint 4: Icon Badge with optional `solidBacker` so dashed timeline spines never bleed through.
public struct CadenceIconBadge: View {
    public enum Size: Sendable {
        case xs, sm, md, spine, lg, xl

        var boxSize: CGFloat {
            switch self {
            case .xs: return 24
            case .sm: return 28
            case .md: return 32
            case .spine: return 38
            case .lg: return 40
            case .xl: return 48
            }
        }

        var iconSize: CGFloat {
            switch self {
            case .xs: return 12
            case .sm: return 14
            case .md: return 16
            case .spine: return 18
            case .lg: return 20
            case .xl: return 24
            }
        }
    }

    public enum ShapeKind: Sendable {
        case circle
        case rounded
    }

    private let theme: LayeredTokenTheme
    private let keylineIcon: CadenceIconName?
    private let systemImage: String
    private let size: Size
    private let shape: ShapeKind
    private let isSelected: Bool
    private let solidBacker: Bool

    public init(
        theme: LayeredTokenTheme,
        icon: CadenceIconName,
        size: Size = .md,
        shape: ShapeKind = .circle,
        isSelected: Bool = false,
        solidBacker: Bool = false
    ) {
        self.theme = theme
        self.keylineIcon = icon
        self.systemImage = ""
        self.size = size
        self.shape = shape
        self.isSelected = isSelected
        self.solidBacker = solidBacker
    }

    public init(
        theme: LayeredTokenTheme,
        systemImage: String,
        size: Size = .md,
        shape: ShapeKind = .circle,
        isSelected: Bool = false,
        solidBacker: Bool = false
    ) {
        self.theme = theme
        self.keylineIcon = nil
        self.systemImage = systemImage
        self.size = size
        self.shape = shape
        self.isSelected = isSelected
        self.solidBacker = solidBacker
    }

    public var body: some View {
        let tokens = CadenceChipTokens.tokens(for: theme)
        let box = size.boxSize
        let cornerRadius: CGFloat = shape == .circle ? box / 2 : 12

        ZStack {
            if solidBacker {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(CadenceColors.card)
            }
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(tokens.surface)
            if let keylineIcon {
                CadenceKeylineIcon(keylineIcon, size: size.iconSize)
                    .foregroundStyle(tokens.primary)
            } else {
                Image(systemName: systemImage)
                    .font(.system(size: size.iconSize, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tokens.primary)
            }
            if isSelected {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(tokens.selectedRing, lineWidth: 2)
            }
        }
        .frame(width: box, height: box)
        .accessibilityHidden(true)
    }
}

/// Signature high-visibility Volt Yellow-Vest primary CTA button (`#F2F455` fill, `#111111` ink, `#A3B300` 1.5pt ring).
public struct YellowVestButton: View {
    private let title: String
    private let keylineIcon: CadenceIconName?
    private let systemImage: String?
    private let isDisabled: Bool
    private let fullWidth: Bool
    private let action: () -> Void

    public init(
        _ title: String,
        icon: CadenceIconName? = nil,
        systemImage: String? = nil,
        isDisabled: Bool = false,
        fullWidth: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.keylineIcon = icon
        self.systemImage = systemImage
        self.isDisabled = isDisabled
        self.fullWidth = fullWidth
        self.action = action
    }

    public var body: some View {
        Button {
            Task { @MainActor in
                CadenceHaptics.impact(.light)
            }
            action()
        } label: {
            HStack(spacing: 8) {
                if let keylineIcon {
                    CadenceKeylineIcon(keylineIcon, size: 16)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 15, weight: .bold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .cadenceFont(.sectionHeading)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(CadenceColors.hex("#111111"))
            .padding(.horizontal, 18)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: CadenceGeometry.minTouchTarget)
            .background(CadenceColors.volt)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(CadenceColors.hex("#A3B300").opacity(0.7), lineWidth: 1.5)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1.0)
    }
}
