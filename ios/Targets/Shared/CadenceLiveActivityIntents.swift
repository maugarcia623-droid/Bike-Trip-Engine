import Foundation
import AppIntents

public enum CadenceLiveActivityIntentAction: String, Sendable {
    case primary     // Taken / Done / Start ride
    case secondary   // Skipped / Skip / Not yet
    case snooze      // Defer / Snooze (+5m during ride, +10m pre-ride) from User Prompt banner
    case leftControl // Pause-Resume / +10m Delay / Dismiss from Expanded view
}

/// Main-app bridge for interactive `LiveActivityIntent` buttons inside the Dynamic Island
/// and Lock Screen. Because `LiveActivityIntent` executes inside the host app process on
/// iOS 17/18+, no App Group entitlement is required.
@MainActor
public final class CadenceLiveActivityIntentRouter {
    public static let shared = CadenceLiveActivityIntentRouter()
    public var onAction: ((CadenceLiveActivityIntentAction) async -> Void)?

    private init() {}

    public func dispatch(_ action: CadenceLiveActivityIntentAction) async {
        // On a headless background cold-launch from a Dynamic Island button tap,
        // wait briefly if the host app's router registration is still completing.
        if onAction == nil {
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(50))
                if onAction != nil { break }
            }
        }
        await onAction?(action)
    }
}

public struct CadencePrimaryCueIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Confirm Cue"
    public static let description = IntentDescription("Marks the current Cadence ride cue as taken, done, or ready to ride.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        await CadenceLiveActivityIntentRouter.shared.dispatch(.primary)
        return .result()
    }
}

public struct CadenceSecondaryCueIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Skip Cue"
    public static let description = IntentDescription("Skips the current Cadence ride cue and advances calmly.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        await CadenceLiveActivityIntentRouter.shared.dispatch(.secondary)
        return .result()
    }
}

public struct CadenceLeftControlIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Ride Timeline Control"
    public static let description = IntentDescription("Delays pre-ride prep, pauses or resumes the active ride, or dismisses after-ride.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        await CadenceLiveActivityIntentRouter.shared.dispatch(.leftControl)
        return .result()
    }
}

public struct CadenceSnoozeCueIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Snooze Cue"
    public static let description = IntentDescription("Defers the current Cadence reminder by a few minutes and returns to the countdown.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        await CadenceLiveActivityIntentRouter.shared.dispatch(.snooze)
        return .result()
    }
}
