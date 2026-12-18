import SwiftUI

/// Concentric geometry and Apple HIG touch-target constants.
public enum CadenceGeometry {
    public static let cardRadius: CGFloat = 32
    public static let cardPadding: CGFloat = 16
    public static let podRadius: CGFloat = 16
    public static let podPadding: CGFloat = 8
    public static let subPodRadius: CGFloat = 8

    /// Apple Human Interface Guidelines minimum interactive hit target (44 × 44 pt).
    public static let minTouchTarget: CGFloat = 44
    /// Glove-friendly Ride Mode minimum hit target (48 × 48 pt).
    public static let rideModeTouchTarget: CGFloat = 48

    /// Concentric corner formula: `Inner Radius = Outer Radius - Padding`.
    public static func innerRadius(outerRadius: CGFloat, padding: CGFloat) -> CGFloat {
        max(0, outerRadius - padding)
    }
}

/// Primary outer Bento card (`32pt` continuous corners, `16pt` padding, `CadenceColors.card`).
public struct ConcentricCard<Content: View>: View {
    private let padding: CGFloat
    private let backgroundColor: Color
    private let showsBorder: Bool
    private let content: Content

    public init(
        padding: CGFloat = CadenceGeometry.cardPadding,
        backgroundColor: Color = CadenceColors.card,
        showsBorder: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.showsBorder = showsBorder
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous))
            .overlay {
                if showsBorder {
                    RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous)
                        .strokeBorder(CadenceColors.hairline, lineWidth: 1)
                }
            }
    }
}

/// Nested Bento pod (`16pt` continuous corners, `CadenceColors.pod`).
public struct ConcentricPod<Content: View>: View {
    private let padding: CGFloat
    private let backgroundColor: Color
    private let showsBorder: Bool
    private let content: Content

    public init(
        padding: CGFloat = CadenceGeometry.cardPadding,
        backgroundColor: Color = CadenceColors.pod,
        showsBorder: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.showsBorder = showsBorder
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
            .overlay {
                if showsBorder {
                    RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous)
                        .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                }
            }
    }
}

/// Tertiary nested sub-pod (`8pt` continuous corners, `CadenceColors.chip`).
public struct ConcentricSubPod<Content: View>: View {
    private let padding: CGFloat
    private let backgroundColor: Color
    private let showsBorder: Bool
    private let content: Content

    public init(
        padding: CGFloat = CadenceGeometry.podPadding,
        backgroundColor: Color = CadenceColors.chip,
        showsBorder: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.showsBorder = showsBorder
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.subPodRadius, style: .continuous))
            .overlay {
                if showsBorder {
                    RoundedRectangle(cornerRadius: CadenceGeometry.subPodRadius, style: .continuous)
                        .strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1)
                }
            }
    }
}

/// Blueprint 1: Standard Cadence Bento Card with optional circular pod icon or tinted rounded-square Keyline icon, title, subtitle, badge, and trailing action.
public struct CadenceCard<HeaderIcon: View, Badge: View, Action: View, Content: View>: View {
    private let title: String?
    private let subtitle: String?
    private let headerIcon: HeaderIcon
    private let wrapHeaderIcon: Bool
    private let badge: Badge
    private let action: Action
    private let content: Content

    public init(
        title: String? = nil,
        subtitle: String? = nil,
        wrapHeaderIcon: Bool = true,
        @ViewBuilder headerIcon: () -> HeaderIcon = { EmptyView() },
        @ViewBuilder badge: () -> Badge = { EmptyView() },
        @ViewBuilder action: () -> Action = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.wrapHeaderIcon = wrapHeaderIcon
        self.headerIcon = headerIcon()
        self.badge = badge()
        self.action = action()
        self.content = content()
    }

    public var body: some View {
        ConcentricCard {
            VStack(alignment: .leading, spacing: 14) {
                if title != nil || subtitle != nil || HeaderIcon.self != EmptyView.self || Badge.self != EmptyView.self || Action.self != EmptyView.self {
                    HStack(alignment: subtitle == nil ? .center : .top, spacing: 12) {
                        if HeaderIcon.self != EmptyView.self {
                            if wrapHeaderIcon {
                                headerIcon
                                    .frame(width: 36, height: 36)
                                    .background(CadenceColors.pod)
                                    .clipShape(Circle())
                                    .overlay(Circle().strokeBorder(CadenceColors.hairlineSubtle, lineWidth: 1))
                                    .foregroundStyle(CadenceColors.ink)
                            } else {
                                headerIcon
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            if let title {
                                Text(title)
                                    .cadenceFont(.cardTitle)
                                    .foregroundStyle(CadenceColors.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if let subtitle {
                                Text(subtitle)
                                    .cadenceFont(.cardSubtitle, tabular: false)
                                    .foregroundStyle(CadenceColors.inkMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        HStack(spacing: 8) {
                            badge
                            action
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }

                content
            }
        }
    }
}

public extension CadenceCard where HeaderIcon == CadenceIconBadge {
    init(
        title: String? = nil,
        subtitle: String? = nil,
        icon: CadenceIconName,
        iconTheme: LayeredTokenTheme,
        @ViewBuilder badge: () -> Badge = { EmptyView() },
        @ViewBuilder action: () -> Action = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title: title,
            subtitle: subtitle,
            wrapHeaderIcon: false,
            headerIcon: {
                CadenceIconBadge(theme: iconTheme, icon: icon, size: .md, shape: .rounded)
            },
            badge: badge,
            action: action,
            content: content
        )
    }
}

/// Wrapping flow layout for chips and pills so multi-option rows never truncate or clip.
public struct CadenceFlowLayout: Layout {
    public var spacing: CGFloat
    public var lineSpacing: CGFloat

    public init(spacing: CGFloat = 8, lineSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, min(maxWidth, x - spacing))
        }
        return CGSize(
            width: proposal.width ?? usedWidth,
            height: y + rowHeight
        )
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
