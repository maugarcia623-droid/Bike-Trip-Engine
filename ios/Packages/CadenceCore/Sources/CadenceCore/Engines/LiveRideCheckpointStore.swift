import Foundation

public struct LiveRideCheckpointStep: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let kind: LiveActivityCueCategory
    public let badgeTitle: String
    public let compactLabel: String
    public let headline: String
    public let targetDate: Date?
    public let timeHHMM: String
    public let offsetFromArrivalMinutes: Int?
    public let stateRaw: String

    public init(
        id: String,
        kind: LiveActivityCueCategory,
        badgeTitle: String,
        compactLabel: String,
        headline: String,
        targetDate: Date?,
        timeHHMM: String,
        offsetFromArrivalMinutes: Int? = nil,
        stateRaw: String
    ) {
        self.id = id
        self.kind = kind
        self.badgeTitle = badgeTitle
        self.compactLabel = compactLabel
        self.headline = headline
        self.targetDate = targetDate
        self.timeHHMM = timeHHMM
        self.offsetFromArrivalMinutes = offsetFromArrivalMinutes
        self.stateRaw = stateRaw
    }
}

public struct LiveRideCheckpointDot: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let kind: LiveActivityCueCategory
    public let stateRaw: String

    public init(id: String, kind: LiveActivityCueCategory, stateRaw: String) {
        self.id = id
        self.kind = kind
        self.stateRaw = stateRaw
    }
}

/// Persisted snapshot of an in-progress Live Ride + Live Activity timeline so that
/// background OS termination (jetsam), headless LiveActivityIntent cold-launches,
/// or an app restart mid-ride seamlessly resume right where the rider left off.
public struct LiveRideCheckpoint: Codable, Equatable, Sendable {
    public static let maxAgeSeconds: TimeInterval = 14 * 3600

    public var savedAt: Date
    public var trip: TripProfile
    public var riderSpecs: RiderBikeSpecs
    public var amenities: [StageAmenity]
    public var climbs: [DetectedClimb]
    public var langRaw: String
    public var plannedSpeedKmH: Double
    public var carbsPerHr: Int
    public var activePhaseRaw: String
    public var beforeSteps: [LiveRideCheckpointStep]
    public var currentBeforeIndex: Int
    public var duringDots: [LiveRideCheckpointDot]
    public var afterSteps: [LiveRideCheckpointStep]
    public var currentAfterIndex: Int
    public var fuelLabels: [String]
    public var fuelLabelIndex: Int
    public var hydrationCueHeadline: String
    public var requiresOnBikeFuel: Bool
    public var plannedMidRideStops: [LiveActivityPlannedStopCue]
    public var hardDepartureHHMM: String
    public var consecutiveSkippedFuelCount: Int
    public var lastAlertedStopId: String?
    public var currentActivityId: String?

    public var isSessionRunning: Bool
    public var isPaused: Bool
    public var rideStartDate: Date?
    public var pauseStartedAt: Date?
    public var accumulatedPausedSeconds: TimeInterval
    public var elapsedSeconds: Int
    public var movingSeconds: Int
    public var progressKm: Double
    public var snacksLogged: Int
    public var sipsLogged: Int
    public var eatIntervalSec: Int?
    public var sipIntervalSec: Int?
    public var eatDueAt: Date?
    public var sipDueAt: Date?
    public var eatRemainingWhenPaused: Int
    public var sipRemainingWhenPaused: Int
    public var isFreeRideMode: Bool

    public init(
        savedAt: Date = Date(),
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        climbs: [DetectedClimb],
        langRaw: String,
        plannedSpeedKmH: Double,
        carbsPerHr: Int,
        activePhaseRaw: String,
        beforeSteps: [LiveRideCheckpointStep],
        currentBeforeIndex: Int,
        duringDots: [LiveRideCheckpointDot],
        afterSteps: [LiveRideCheckpointStep],
        currentAfterIndex: Int,
        fuelLabels: [String],
        fuelLabelIndex: Int,
        hydrationCueHeadline: String,
        requiresOnBikeFuel: Bool,
        plannedMidRideStops: [LiveActivityPlannedStopCue],
        hardDepartureHHMM: String,
        consecutiveSkippedFuelCount: Int,
        lastAlertedStopId: String?,
        currentActivityId: String?,
        isSessionRunning: Bool,
        isPaused: Bool,
        rideStartDate: Date?,
        pauseStartedAt: Date?,
        accumulatedPausedSeconds: TimeInterval,
        elapsedSeconds: Int,
        movingSeconds: Int,
        progressKm: Double,
        snacksLogged: Int,
        sipsLogged: Int,
        eatIntervalSec: Int?,
        sipIntervalSec: Int?,
        eatDueAt: Date?,
        sipDueAt: Date?,
        eatRemainingWhenPaused: Int,
        sipRemainingWhenPaused: Int,
        isFreeRideMode: Bool
    ) {
        self.savedAt = savedAt
        self.trip = trip
        self.riderSpecs = riderSpecs
        self.amenities = amenities
        self.climbs = climbs
        self.langRaw = langRaw
        self.plannedSpeedKmH = plannedSpeedKmH
        self.carbsPerHr = carbsPerHr
        self.activePhaseRaw = activePhaseRaw
        self.beforeSteps = beforeSteps
        self.currentBeforeIndex = currentBeforeIndex
        self.duringDots = duringDots
        self.afterSteps = afterSteps
        self.currentAfterIndex = currentAfterIndex
        self.fuelLabels = fuelLabels
        self.fuelLabelIndex = fuelLabelIndex
        self.hydrationCueHeadline = hydrationCueHeadline
        self.requiresOnBikeFuel = requiresOnBikeFuel
        self.plannedMidRideStops = plannedMidRideStops
        self.hardDepartureHHMM = hardDepartureHHMM
        self.consecutiveSkippedFuelCount = consecutiveSkippedFuelCount
        self.lastAlertedStopId = lastAlertedStopId
        self.currentActivityId = currentActivityId
        self.isSessionRunning = isSessionRunning
        self.isPaused = isPaused
        self.rideStartDate = rideStartDate
        self.pauseStartedAt = pauseStartedAt
        self.accumulatedPausedSeconds = accumulatedPausedSeconds
        self.elapsedSeconds = elapsedSeconds
        self.movingSeconds = movingSeconds
        self.progressKm = progressKm
        self.snacksLogged = snacksLogged
        self.sipsLogged = sipsLogged
        self.eatIntervalSec = eatIntervalSec
        self.sipIntervalSec = sipIntervalSec
        self.eatDueAt = eatDueAt
        self.sipDueAt = sipDueAt
        self.eatRemainingWhenPaused = eatRemainingWhenPaused
        self.sipRemainingWhenPaused = sipRemainingWhenPaused
        self.isFreeRideMode = isFreeRideMode
    }

    public func isFresh(now: Date = Date()) -> Bool {
        let age = now.timeIntervalSince(savedAt)
        return age >= -60 && age <= Self.maxAgeSeconds
    }
}

public enum LiveRideCheckpointStore {
    public static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("Cadence", isDirectory: true)
            .appendingPathComponent("live_ride_checkpoint.json", isDirectory: false)
    }

    public static func save(_ checkpoint: LiveRideCheckpoint, to url: URL = defaultFileURL()) {
        do {
            let dir = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(checkpoint)
            try data.write(to: url, options: [.atomic])
        } catch {
            // Non-fatal: never crash ride tracking if storage is temporarily unavailable
        }
    }

    public static func load(from url: URL = defaultFileURL(), now: Date = Date()) -> LiveRideCheckpoint? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let checkpoint = try? decoder.decode(LiveRideCheckpoint.self, from: data) else {
            return nil
        }
        guard checkpoint.isFresh(now: now) else {
            clear(at: url)
            return nil
        }
        return checkpoint
    }

    public static func clear(at url: URL = defaultFileURL()) {
        try? FileManager.default.removeItem(at: url)
    }
}
