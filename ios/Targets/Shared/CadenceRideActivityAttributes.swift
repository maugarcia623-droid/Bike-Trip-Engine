import Foundation
import ActivityKit

// MARK: - Phase & Cue Models

public enum RideActivityPhase: String, Codable, Hashable, Sendable {
    case before
    case during
    case after
}

public enum RideActivityCueKind: String, Codable, Hashable, Sendable {
    // Before ride
    case wakeUp
    case breakfast
    case prep
    case readyToRide

    // During ride
    case fuel
    case hydration
    case waterStop
    case bakeryStop
    case climb
    case offRoute

    // After ride
    case shower
    case recovery
    case hotel
    case complete
}

public enum RideActivityDotState: String, Codable, Hashable, Sendable {
    case done
    case active
    case upcoming
    case skipped
}

public struct RideActivityMilestoneDot: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let kind: RideActivityCueKind
    public let state: RideActivityDotState

    public init(id: String, kind: RideActivityCueKind, state: RideActivityDotState) {
        self.id = id
        self.kind = kind
        self.state = state
    }
}

public enum RideActivityLeftAction: String, Codable, Hashable, Sendable {
    case delayTenMin
    case pause
    case resume
    case dismiss
}

/// Compact normalized (0...1) point for rendering the miniature vector route trace
/// inside the Dynamic Island and Lock Screen without loading heavy map tiles.
public struct RouteSilhouettePoint: Codable, Hashable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct RideActivityConfirmation: Codable, Hashable, Sendable {
    public let title: String
    public let cueKind: RideActivityCueKind
    public let isSkipped: Bool
    public let isSnoozed: Bool

    public init(title: String, cueKind: RideActivityCueKind, isSkipped: Bool, isSnoozed: Bool = false) {
        self.title = title
        self.cueKind = cueKind
        self.isSkipped = isSkipped
        self.isSnoozed = isSnoozed
    }
}

// MARK: - ActivityAttributes

public struct CadenceRideActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var phase: RideActivityPhase
        public var cueKind: RideActivityCueKind
        public var cueBadgeTitle: String
        public var compactLeadingLabel: String
        public var cueHeadline: String
        public var promptTitle: String?
        public var nextPreviewLabel: String
        public var statusPillText: String?
        public var targetDate: Date?
        public var pausedCountdownText: String?
        public var compactCountdownFallback: String?
        public var confirmation: RideActivityConfirmation?
        public var isDueNow: Bool
        public var isActionPrompt: Bool
        public var isPaused: Bool
        public var distanceDisplay: String
        public var routeProgress: Double
        public var beforeDots: [RideActivityMilestoneDot]
        public var duringDots: [RideActivityMilestoneDot]
        public var afterDots: [RideActivityMilestoneDot]
        public var hasBeforePhase: Bool
        public var hasAfterPhase: Bool
        public var leftAction: RideActivityLeftAction
        public var secondaryButtonTitle: String
        public var primaryButtonTitle: String
        public var langRaw: String

        public init(
            phase: RideActivityPhase,
            cueKind: RideActivityCueKind,
            cueBadgeTitle: String,
            compactLeadingLabel: String,
            cueHeadline: String,
            promptTitle: String? = nil,
            nextPreviewLabel: String,
            statusPillText: String?,
            targetDate: Date?,
            pausedCountdownText: String? = nil,
            compactCountdownFallback: String? = nil,
            confirmation: RideActivityConfirmation? = nil,
            isDueNow: Bool,
            isActionPrompt: Bool = false,
            isPaused: Bool,
            distanceDisplay: String,
            routeProgress: Double,
            beforeDots: [RideActivityMilestoneDot],
            duringDots: [RideActivityMilestoneDot],
            afterDots: [RideActivityMilestoneDot],
            hasBeforePhase: Bool,
            hasAfterPhase: Bool,
            leftAction: RideActivityLeftAction,
            secondaryButtonTitle: String,
            primaryButtonTitle: String,
            langRaw: String
        ) {
            self.phase = phase
            self.cueKind = cueKind
            self.cueBadgeTitle = cueBadgeTitle
            self.compactLeadingLabel = compactLeadingLabel
            self.cueHeadline = cueHeadline
            self.promptTitle = promptTitle
            self.nextPreviewLabel = nextPreviewLabel
            self.statusPillText = statusPillText
            self.targetDate = targetDate
            self.pausedCountdownText = pausedCountdownText
            self.compactCountdownFallback = compactCountdownFallback
            self.confirmation = confirmation
            self.isDueNow = isDueNow
            self.isActionPrompt = isActionPrompt
            self.isPaused = isPaused
            self.distanceDisplay = distanceDisplay
            self.routeProgress = routeProgress
            self.beforeDots = beforeDots
            self.duringDots = duringDots
            self.afterDots = afterDots
            self.hasBeforePhase = hasBeforePhase
            self.hasAfterPhase = hasAfterPhase
            self.leftAction = leftAction
            self.secondaryButtonTitle = secondaryButtonTitle
            self.primaryButtonTitle = primaryButtonTitle
            self.langRaw = langRaw
        }
    }

    public var tripId: String
    public var tripName: String
    public var totalDistanceKm: Double
    public var routeSilhouette: [RouteSilhouettePoint]

    public init(
        tripId: String,
        tripName: String,
        totalDistanceKm: Double,
        routeSilhouette: [RouteSilhouettePoint]
    ) {
        self.tripId = tripId
        self.tripName = tripName
        self.totalDistanceKm = totalDistanceKm
        self.routeSilhouette = routeSilhouette
    }
}
