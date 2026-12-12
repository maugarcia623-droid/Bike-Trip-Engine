import Foundation
import AppIntents

public enum CadenceLiveActivityIntentAction: String, Sendable {
    case primary     // Taken / Done / Yes, ride!
    case secondary   // Skipped / Skip / Not yet
    case leftControl // Pause-Resume / +10m Delay / Dismiss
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
