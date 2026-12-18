import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// MARK: - Spring Segmented Control

public struct CadenceSegmentedControl<Option: Hashable & Identifiable>: View {
    @Binding private var selection: Option
    private let options: [Option]
    private let compact: Bool
    private let titleProvider: (Option) -> String

    @Namespace private var pillNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        selection: Binding<Option>,
        options: [Option],
        compact: Bool = false,
        titleProvider: @escaping (Option) -> String
    ) {
        self._selection = selection
        self.options = options
        self.compact = compact
        self.titleProvider = titleProvider
    }

    public var body: some View {
        let pillHeight: CGFloat = compact ? 32 : 38
        let trackPadding: CGFloat = compact ? 3 : 4
        let horizontalPadding: CGFloat = compact ? 8 : 10

        HStack(spacing: 4) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    guard !isSelected else { return }
                    Task { @MainActor in
                        CadenceHaptics.selection()
                    }
                    if reduceMotion {
                        selection = option
                    } else {
                        withAnimation(CadenceMotion.snappySpring) {
                            selection = option
                        }
                    }
                } label: {
                    Text(titleProvider(option))
                        .cadenceFont(.chip)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                        .padding(.horizontal, horizontalPadding)
                        .foregroundStyle(isSelected ? CadenceColors.ink : CadenceColors.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: pillHeight)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(CadenceColors.elevated)
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(CadenceColors.hairlineStrong, lineWidth: 1)
                                    )
                                    .shadow(color: Color.black.opacity(0.08), radius: 3, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "active-pill", in: pillNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(trackPadding)
        .background(CadenceColors.well)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .strokeBorder(CadenceColors.hairline, lineWidth: 1)
        )
    }
}

// MARK: - Hold-to-Confirm Button

public struct HoldToConfirmButton: View {
    private let title: String
    private let systemImage: String
    private let duration: TimeInterval
    private let onConfirm: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHolding = false
    @State private var progress: CGFloat = 0
    @State private var holdTask: Task<Void, Never>?

    public init(
        _ title: String,
        systemImage: String = "checkmark.circle.fill",
        duration: TimeInterval = 0.85,
        onConfirm: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.duration = max(0.25, duration)
        self.onConfirm = onConfirm
    }

    public var body: some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(CadenceColors.chip)

            GeometryReader { geo in
                Capsule()
                    .fill(CadenceColors.volt)
                    .frame(width: geo.size.width * progress)
            }
            .clipShape(Capsule())

            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 15, weight: .bold))
                Text(title)
                    .cadenceFont(.sectionHeading)
            }
            .foregroundStyle(progress > 0.5 ? CadenceColors.hex("#4D5200") : CadenceColors.ink)
            .frame(maxWidth: .infinity, minHeight: CadenceGeometry.minTouchTarget)
        }
        .frame(height: CadenceGeometry.minTouchTarget)
        .overlay(
            Capsule()
                .strokeBorder(CadenceColors.hex("#A3B300").opacity(isHolding ? 1 : 0.35), lineWidth: 2)
        )
        .scaleEffect(isHolding && !reduceMotion ? 0.98 : 1.0)
        .contentShape(Capsule())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !isHolding else { return }
                    startHold()
                }
                .onEnded { _ in
                    cancelHold()
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            Task { @MainActor in
                CadenceHaptics.success()
            }
            onConfirm()
        }
    }

    private func startHold() {
        isHolding = true
        Task { @MainActor in
            CadenceHaptics.impact(.light)
        }
        withAnimation(.linear(duration: duration)) {
            progress = 1.0
        }
        holdTask?.cancel()
        let waitNanoseconds = UInt64(duration * 1_000_000_000)
        holdTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: waitNanoseconds)
            guard !Task.isCancelled, isHolding else { return }
            CadenceHaptics.success()
            onConfirm()
            resetHold()
        }
    }

    private func cancelHold() {
        holdTask?.cancel()
        holdTask = nil
        resetHold()
    }

    private func resetHold() {
        isHolding = false
        withAnimation(CadenceMotion.snappySpring) {
            progress = 0
        }
    }
}

// MARK: - Copy Morph Button

public struct CopyMorphButton: View {
    private let title: String
    private let copiedTitle: String
    private let textToCopy: String

    @State private var copied = false

    public init(
        title: String = "Copy",
        copiedTitle: String = "Copied",
        textToCopy: String
    ) {
        self.title = title
        self.copiedTitle = copiedTitle
        self.textToCopy = textToCopy
    }

    public var body: some View {
        Button {
            copyToPasteboard(textToCopy)
            Task { @MainActor in
                CadenceHaptics.success()
            }
            copied = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                copied = false
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 13, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(copied ? copiedTitle : title)
                    .cadenceFont(.chip)
            }
            .foregroundStyle(copied ? CadenceColors.hex("#047857") : CadenceColors.ink)
            .padding(.horizontal, 14)
            .frame(minHeight: CadenceGeometry.minTouchTarget)
            .background(copied ? CadenceChipTokens.tokens(for: LayeredTokenTheme.emerald).surface : CadenceColors.chip)
            .clipShape(Capsule())
        }
        .buttonStyle(CadencePressScaleButtonStyle())
        .cadenceAnimation(CadenceMotion.checkPopSpring, value: copied)
    }

    private func copyToPasteboard(_ string: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = string
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        #endif
    }
}

// MARK: - Collapsible Container

public struct CadenceCollapsible<Content: View>: View {
    private let isOpen: Bool
    private let content: Content

    public init(isOpen: Bool, @ViewBuilder content: () -> Content) {
        self.isOpen = isOpen
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: 0) {
            if isOpen {
                content
                    .transition(.opacity.combined(with: .scale(scale: 0.985, anchor: .top)))
            }
        }
        .clipped()
        .cadenceAnimation(CadenceMotion.standardSpring, value: isOpen)
    }
}

// MARK: - Adaptive Apple Liquid Glass (iOS 26+ Native, Frosted Fallback on iOS 18–25)

/// Uncolored standard Apple Liquid Glass that automatically adapts its frost, contrast,
/// and vibrancy to the user's system Appearance settings (Light/Dark, glass frost, and
/// Reduce Transparency), with a native `.regularMaterial` fallback on older OS versions.
public struct CadenceLiquidGlassModifier<S: InsettableShape>: ViewModifier {
    private let shape: S

    public init(shape: S) {
        self.shape = shape
    }

    public func body(content: Content) -> some View {
        #if !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            content
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            fallbackGlass(content)
        }
        #else
        fallbackGlass(content)
        #endif
    }

    private func fallbackGlass(_ content: Content) -> some View {
        content
            .background(.regularMaterial, in: shape)
            .overlay(
                shape
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.10), radius: 10, x: 0, y: 4)
    }
}

public extension View {
    func cadenceLiquidGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(CadenceLiquidGlassModifier(shape: shape))
    }

    /// Hosts a floating top navigation bar using Apple's native iOS 26+ `safeAreaBar`
    /// paired with `.scrollEdgeEffectStyle(.hard, for: .top)`. The scroll edge effect is
    /// hidden while static at the top (`isAtTop == true`) and appears smoothly once content
    /// scrolls underneath. Falls back to `safeAreaInset` on iOS 18–25.
    @ViewBuilder
    func cadenceTopScrollBar<BarContent: View>(
        isAtTop: Bool = false,
        @ViewBuilder content: @escaping () -> BarContent
    ) -> some View {
        #if !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            self
                .scrollEdgeEffectStyle(.hard, for: .top)
                .scrollEdgeEffectHidden(isAtTop, for: .top)
                .safeAreaBar(edge: .top, spacing: 0) {
                    content()
                }
        } else {
            self.safeAreaInset(edge: .top, spacing: 0) {
                content()
                    .background(isAtTop ? AnyShapeStyle(.clear) : AnyShapeStyle(.bar))
            }
        }
        #else
        self.safeAreaInset(edge: .top, spacing: 0) {
            content()
                .background(isAtTop ? AnyShapeStyle(.clear) : AnyShapeStyle(.bar))
        }
        #endif
    }
}

/// Wraps sibling Liquid Glass controls in `GlassEffectContainer` on iOS 26+ so their
/// glass refraction and press interactions coordinate smoothly.
public struct CadenceGlassContainer<Content: View>: View {
    private let spacing: CGFloat?
    private let content: Content

    public init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        #if !os(visionOS)
        if #available(iOS 26.0, macOS 26.0, tvOS 26.0, watchOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}
