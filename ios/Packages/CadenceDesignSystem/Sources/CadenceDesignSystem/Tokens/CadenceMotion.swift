import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Fluid, interruptible Apple spring presets with automatic Reduce Motion support.
public enum CadenceMotion {
    /// Critically damped Apple default (`response: 0.34, dampingFraction: 1.0`).
    public static let standardSpring: Animation = .spring(response: 0.34, dampingFraction: 1.0)
    /// Snappy control / segmented-pill spring.
    public static let snappySpring: Animation = .spring(response: 0.3, dampingFraction: 0.88)
    /// Momentum-driven release spring (slight natural overshoot).
    public static let momentumSpring: Animation = .spring(response: 0.4, dampingFraction: 0.8)
    /// Checkmark / confirmation pop bounce.
    public static let checkPopSpring: Animation = .spring(response: 0.25, dampingFraction: 0.65)
    /// Calm fallback when Reduce Motion is enabled in iOS Accessibility settings.
    public static let reducedMotionAnimation: Animation = .easeInOut(duration: 0.16)
}

public extension View {
    /// Applies `animation` normally, or `CadenceMotion.reducedMotionAnimation` when Reduce Motion is active.
    func cadenceAnimation<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(CadenceReduceMotionModifier(animation: animation, value: value))
    }
}

private struct CadenceReduceMotionModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? CadenceMotion.reducedMotionAnimation : animation, value: value)
    }
}

/// Tactile haptic feedback wrapper for iOS (safe no-op on macOS tests).
public enum CadenceHaptics {
    public enum ImpactStyle: Sendable {
        case light
        case medium
        case rigid
    }

    @MainActor
    public static func selection() {
        #if os(iOS)
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
        #endif
    }

    @MainActor
    public static func impact(_ style: ImpactStyle = .light) {
        #if os(iOS)
        let uiStyle: UIImpactFeedbackGenerator.FeedbackStyle = switch style {
        case .light: .light
        case .medium: .medium
        case .rigid: .rigid
        }
        let generator = UIImpactFeedbackGenerator(style: uiStyle)
        generator.prepare()
        generator.impactOccurred()
        #endif
    }

    @MainActor
    public static func success() {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
        #endif
    }

    @MainActor
    public static func warning() {
        #if os(iOS)
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.warning)
        #endif
    }
}

/// Immediate pointer-down tactile scale (`0.98`) with zero tap delay and Reduce Motion support.
public struct CadencePressScaleButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.98) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed && reduceMotion ? 0.78 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
