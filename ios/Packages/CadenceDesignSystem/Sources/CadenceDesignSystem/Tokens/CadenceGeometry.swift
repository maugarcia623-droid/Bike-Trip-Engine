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
    private let content: Content

    public init(
        padding: CGFloat = CadenceGeometry.cardPadding,
        backgroundColor: Color = CadenceColors.card,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.cardRadius, style: .continuous))
    }
}

/// Nested Bento pod (`16pt` continuous corners, `CadenceColors.pod`).
public struct ConcentricPod<Content: View>: View {
    private let padding: CGFloat
    private let backgroundColor: Color
    private let content: Content

    public init(
        padding: CGFloat = CadenceGeometry.cardPadding,
        backgroundColor: Color = CadenceColors.pod,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.podRadius, style: .continuous))
    }
}

/// Tertiary nested sub-pod (`8pt` continuous corners, `CadenceColors.chip`).
public struct ConcentricSubPod<Content: View>: View {
    private let padding: CGFloat
    private let backgroundColor: Color
    private let content: Content

    public init(
        padding: CGFloat = CadenceGeometry.podPadding,
        backgroundColor: Color = CadenceColors.chip,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.backgroundColor = backgroundColor
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: CadenceGeometry.subPodRadius, style: .continuous))
    }
}

/// Blueprint 1: Standard Cadence Bento Card with optional circular pod icon, title, subtitle, badge, and trailing action.
public struct CadenceCard<HeaderIcon: View, Badge: View, Action: View, Content: View>: View {
    private let title: String?
    private let subtitle: String?
    private let headerIcon: HeaderIcon
    private let badge: Badge
    private let action: Action
    private let content: Content

    public init(
        title: String? = nil,
        subtitle: String? = nil,
        @ViewBuilder headerIcon: () -> HeaderIcon = { EmptyView() },
        @ViewBuilder badge: () -> Badge = { EmptyView() },
        @ViewBuilder action: () -> Action = { EmptyView() },
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.headerIcon = headerIcon()
        self.badge = badge()
        self.action = action()
        self.content = content()
    }

    public var body: some View {
        ConcentricCard {
            VStack(alignment: .leading, spacing: 14) {
                if title != nil || subtitle != nil || HeaderIcon.self != EmptyView.self || Badge.self != EmptyView.self || Action.self != EmptyView.self {
                    HStack(alignment: .top, spacing: 12) {
                        if HeaderIcon.self != EmptyView.self {
                            headerIcon
                                .frame(width: 36, height: 36)
                                .background(CadenceColors.pod)
                                .clipShape(Circle())
                                .foregroundStyle(CadenceColors.ink)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            if let title {
                                Text(title)
                                    .cadenceFont(.cardTitle)
                                    .foregroundStyle(CadenceColors.ink)
                            }
                            if let subtitle {
                                Text(subtitle)
                                    .cadenceFont(.cardSubtitle, tabular: false)
                                    .foregroundStyle(CadenceColors.inkMuted)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        HStack(spacing: 8) {
                            badge
                            action
                        }
                    }
                }

                content
            }
        }
    }
}
