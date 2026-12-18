import Foundation
import ActivityKit
import UserNotifications
import SwiftUI
import UIKit
import Observation
import CadenceCore
import CadenceDesignSystem

private struct TimelineQueueStep: Equatable, Sendable {
    let id: String
    let kind: RideActivityCueKind
    let badgeTitle: String
    let compactLabel: String
    let headline: String
    let targetDate: Date?
    let timeHHMM: String
    let offsetFromArrivalMinutes: Int?
    var state: RideActivityDotState
}

@Observable
@MainActor
public final class LiveTimelineCoordinator: NSObject {
    public static let shared = LiveTimelineCoordinator()

    private static let autoLaunchDefaultsKey = "cadence.autoLaunchLiveActivities"
    private static let hydrationCadenceDefaultsKey = "cadence.hydrationCadence"
    private static let morningNotificationId = "cadence.morning.liveactivity"
    private static let backupCueNotificationId = "cadence.cue.backup.liveactivity"
    private static let activityStaleInterval: TimeInterval = 4 * 3600

    // MARK: - Observable Settings & Status
    public var autoLaunchEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoLaunchEnabled, forKey: Self.autoLaunchDefaultsKey)
        }
    }
    public var hydrationCadence: HydrationReminderCadence {
        didSet {
            UserDefaults.standard.set(hydrationCadence.rawValue, forKey: Self.hydrationCadenceDefaultsKey)
        }
    }
    public var notificationAuthStatus: UNAuthorizationStatus = .notDetermined
    public var areActivitiesEnabled: Bool = true
    public var activeTripId: String?
    public var activePhase: RideActivityPhase?
    public var isActivityActive: Bool { activeTripId != nil }

    // MARK: - Host App Callbacks
    public var onRequestStartBackgroundRide: ((TripProfile, [StageAmenity], [DetectedClimb], Double, Int) -> Void)?
    public var onRequestResumeBackgroundRideFromCheckpoint: ((LiveRideCheckpoint) -> Void)?
    public var onRequestTogglePause: (() -> Void)?
    public var onRequestLogSnack: (() -> Void)?
    public var onRequestLogSip: (() -> Void)?
    public var onRequestSkipSnack: ((Int?) -> Void)?
    public var onRequestSkipSip: (() -> Void)?
    public var onRequestSnoozeSnack: ((Int) -> Void)?
    public var onRequestSnoozeSip: ((Int) -> Void)?
    public var onRequestIgnoreOffRoute: (() -> Void)?
    public var onRequestStartFromNotification: ((String) -> Void)?

    // MARK: - Internal Timeline State
    private var currentTrip: TripProfile?
    private var currentRiderSpecs: RiderBikeSpecs = .defaultSpecs
    private var currentAmenities: [StageAmenity] = []
    private var currentClimbs: [DetectedClimb] = []
    private var currentPlannedSpeedKmH: Double = 24.0
    private var currentCarbsPerHr: Int = 60
    private var currentLang: CadenceLang = .en

    private var beforeSteps: [TimelineQueueStep] = []
    private var duringDots: [RideActivityMilestoneDot] = []
    private var afterSteps: [TimelineQueueStep] = []
    private var currentBeforeIndex: Int = 0
    private var currentAfterIndex: Int = 0

    private var fuelLabels: [String] = []
    private var fuelLabelIndex: Int = 0
    private var hydrationCueHeadline: String = "Sip 200 ml from bottle"
    private var requiresOnBikeFuel: Bool = true
    private var plannedMidRideStops: [LiveActivityPlannedStopCue] = []
    private var hardDepartureHHMM: String = "08:00"
    private var consecutiveSkippedFuelCount: Int = 0
    private var isOffRouteAlerted: Bool = false
    private var lastAlertedCueSignature: String?
    private var lastAlertedStopId: String?
    private var lastWasDueNow: Bool = false
    private var cueAlertEpoch: Int = 0

    private var countdownMonitorTask: Task<Void, Never>?
    private var currentActivityId: String?

    // Track last known live session metrics (wall-clock deadlines!)
    private var liveProgressKm: Double = 0
    private var liveTotalKm: Double = 1
    private var liveIsPaused: Bool = false
    private var liveIsSessionRunning: Bool = false
    private var liveRideStartDate: Date?
    private var livePauseStartedAt: Date?
    private var liveAccumulatedPausedSeconds: TimeInterval = 0
    private var liveElapsedSeconds: Int = 0
    private var liveMovingSeconds: Int = 0
    private var liveSnacksLogged: Int = 0
    private var liveSipsLogged: Int = 0
    private var liveIsFreeRideMode: Bool = false
    private var liveEatIntervalSec: Int? = 1800
    private var liveSipIntervalSec: Int? = 1500
    private var liveEatDueAt: Date? = Date().addingTimeInterval(1800)
    private var liveSipDueAt: Date? = Date().addingTimeInterval(1500)
    private var liveEatRemainingWhenPaused: Int = 1800
    private var liveSipRemainingWhenPaused: Int = 1500
    private var liveUpcoming: LiveUpcomingSnapshot = .empty
    private var liveIsOffRoute: Bool = false
    private var liveOffRouteMeters: Double = 0

    // Confirmation banner & ActivityKit throttle state
    private var activeConfirmation: RideActivityConfirmation?
    private var confirmationExpiresAt: Date?
    private var isHandlingIntentAction: Bool = false
    private var lastIntentActionAt: Date?
    private var lastPushedState: CadenceRideActivityAttributes.ContentState?
    private var lastPushedProgressKm: Double = -1
    private var lastCheckpointSavedAt: Date?
    private var lastCheckpointProgressKm: Double = -1

    public override init() {
        self.autoLaunchEnabled = UserDefaults.standard.bool(forKey: Self.autoLaunchDefaultsKey)
        let savedCadenceRaw = UserDefaults.standard.string(forKey: Self.hydrationCadenceDefaultsKey)
        self.hydrationCadence = HydrationReminderCadence(rawValue: savedCadenceRaw ?? "auto") ?? .auto
        self.areActivitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    // MARK: - Permissions & Morning Auto-Launch

    public func refreshAuthorizationStatus() async {
        areActivitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationAuthStatus = settings.authorizationStatus
    }

    @discardableResult
    public func requestNotificationPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshAuthorizationStatus()
        return granted
    }

    public func scheduleMorningNudgeIfNeeded(
        trips: [TripProfile],
        riderSpecs: RiderBikeSpecs,
        lang: CadenceLang
    ) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.morningNotificationId])

        await refreshAuthorizationStatus()
        guard autoLaunchEnabled else { return }

        if notificationAuthStatus == .notDetermined {
            _ = await requestNotificationPermission()
        }
        guard notificationAuthStatus == .authorized || notificationAuthStatus == .provisional else { return }

        let now = Date()
        let upcomingTrip = trips
            .compactMap { trip -> (TripProfile, Date)? in
                let stageDate = LiveActivityPlanEngine.activeStageDepartureDate(for: trip)
                guard let depDate = Self.parseDateTime(dateStr: stageDate, timeHHMM: trip.departureTime ?? "08:00"),
                      depDate.addingTimeInterval(3600) > now else { return nil }
                return (trip, depDate)
            }
            .sorted { $0.1 < $1.1 }
            .first?.0

        guard let trip = upcomingTrip else { return }

        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let activeStageDate = LiveActivityPlanEngine.activeStageDepartureDate(for: trip)
        let timeline = TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: extraBuffer,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
        let movingHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let nutritionPhases = NutritionEngine.getRealFoodNutritionPlan(
            departureTime: timeline.hardDepartureTime,
            lang: lang,
            options: RealFoodNutritionPlanOptions(
                carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
                carbPacingMode: riderSpecs.carbPacingMode,
                riderLevel: riderSpecs.riderLevel,
                rideHours: movingHours,
                nutritionPreference: riderSpecs.nutritionPreference,
                pctFtp: physics.ftpPercent,
                carbOxidationGramPerHour: physics.carbOxidationGramPerHour,
                totalDays: trip.stages?.count ?? 1,
                activeChips: trip.customChips ?? [],
                logistics: trip.ruleSettings
            ),
            riderSpecs: riderSpecs
        )
        let brief = RideBriefEngine.buildRideBrief(
            trip: trip,
            physics: physics,
            timeline: timeline,
            riderSpecs: riderSpecs,
            sectorForecast: nil,
            amenities: [],
            hasWaterScan: false,
            lang: lang
        )
        let plan = LiveActivityPlanEngine.buildPlan(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            amenities: [],
            climbs: [],
            carbsPerHr: brief.carbsPerHr,
            hydrationEnabled: hydrationCadence != .off,
            lang: lang
        )

        guard let firstStepDate = Self.parseStepDateTime(
            dateStr: plan.activeStageDepartureDate,
            timeHHMM: plan.firstBeforeStepTime,
            referenceDepartureHHMM: plan.hardDepartureTime
        ), firstStepDate > now else { return }

        let content = UNMutableNotificationContent()
        content.title = lang == .fr
            ? "Jour de sortie — \(trip.name)"
            : "Ride day — \(trip.name)"
        let stepSummary = plan.morningNudgeSummary
        content.body = lang == .fr
            ? (stepSummary.isEmpty
                ? "Appuie pour lancer ta timeline en direct."
                : "Appuie pour lancer ta timeline en direct : \(stepSummary).")
            : (stepSummary.isEmpty
                ? "Tap to launch your live Cadence timeline."
                : "Tap to launch your live Cadence timeline: \(stepSummary).")
        content.sound = .default
        content.userInfo = [
            "tripId": trip.id,
            "action": "startLiveTimeline"
        ]

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: firstStepDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: Self.morningNotificationId, content: content, trigger: trigger)
        try? await center.add(request)
    }

    public func autoArmForRideDayIfNeeded(
        trips: [TripProfile],
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        lang: CadenceLang
    ) {
        guard autoLaunchEnabled, !isActivityActive else { return }
        let todayStr = Self.todayISOString()
        guard let trip = trips.first(where: { LiveActivityPlanEngine.activeStageDepartureDate(for: $0) == todayStr }) else { return }

        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let activeStageDate = LiveActivityPlanEngine.activeStageDepartureDate(for: trip)
        let timeline = TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: extraBuffer,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )

        let movingHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let nutritionPhases = NutritionEngine.getRealFoodNutritionPlan(
            departureTime: timeline.hardDepartureTime,
            lang: lang,
            options: RealFoodNutritionPlanOptions(
                carbTargetGPerHr: riderSpecs.carbTargetGPerHr,
                carbPacingMode: riderSpecs.carbPacingMode,
                riderLevel: riderSpecs.riderLevel,
                rideHours: movingHours,
                nutritionPreference: riderSpecs.nutritionPreference,
                pctFtp: physics.ftpPercent,
                carbOxidationGramPerHour: physics.carbOxidationGramPerHour,
                totalDays: trip.stages?.count ?? 1,
                activeChips: trip.customChips ?? [],
                logistics: trip.ruleSettings
            ),
            riderSpecs: riderSpecs
        )
        let climbs: [DetectedClimb] = {
            guard let profile = trip.route.elevationProfile, profile.count >= 3 else { return [] }
            return ClimbSplitsEngine.detectClimbs(
                profile,
                options: DetectClimbsOptions(lang: lang)
            )
        }()
        let brief = RideBriefEngine.buildRideBrief(
            trip: trip,
            physics: physics,
            timeline: timeline,
            riderSpecs: riderSpecs,
            sectorForecast: nil,
            amenities: amenities,
            hasWaterScan: !amenities.isEmpty,
            lang: lang
        )
        let plan = LiveActivityPlanEngine.buildPlan(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            amenities: amenities,
            climbs: climbs,
            carbsPerHr: brief.carbsPerHr,
            hydrationEnabled: hydrationCadence != .off,
            lang: lang
        )

        guard let firstStepDate = Self.parseStepDateTime(
                dateStr: activeStageDate,
                timeHHMM: plan.firstBeforeStepTime,
                referenceDepartureHHMM: plan.hardDepartureTime
              ),
              let depDate = Self.parseDateTime(dateStr: activeStageDate, timeHHMM: plan.hardDepartureTime) else { return }

        let now = Date()
        // Auto-arm if we are between 2 hours before first prep step and 30 minutes past rollout
        guard now >= firstStepDate.addingTimeInterval(-7200),
              now <= depDate.addingTimeInterval(1800) else { return }

        startFullTimeline(
            trip: trip,
            riderSpecs: riderSpecs,
            amenities: amenities,
            climbs: climbs,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            plannedSpeedKmH: physics.effectiveSpeedKmH,
            carbsPerHr: brief.carbsPerHr,
            lang: lang,
            startAtPhase: .before
        )
    }

    // MARK: - Start / Update / Transition

    public func startFullTimeline(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        climbs: [DetectedClimb],
        timeline: ReverseTimelineCalculation,
        nutritionPhases: [NutritionPhase],
        plannedSpeedKmH: Double,
        carbsPerHr: Int,
        lang: CadenceLang,
        startAtPhase: RideActivityPhase = .before
    ) {
        currentTrip = trip
        currentRiderSpecs = riderSpecs
        currentAmenities = amenities
        currentClimbs = climbs
        currentPlannedSpeedKmH = max(12.0, plannedSpeedKmH)
        currentCarbsPerHr = carbsPerHr
        currentLang = lang

        liveTotalKm = max(0.1, trip.route.distanceKm)
        liveProgressKm = 0
        liveIsPaused = false
        liveIsSessionRunning = (startAtPhase == .during)
        liveRideStartDate = (startAtPhase == .during) ? Date() : nil
        livePauseStartedAt = nil
        liveAccumulatedPausedSeconds = 0
        liveElapsedSeconds = 0
        liveMovingSeconds = 0
        liveSnacksLogged = 0
        liveSipsLogged = 0
        liveIsFreeRideMode = (trip.customChips ?? []).contains("free-ride") || ((trip.route.coordinates?.count ?? 0) < 2)
        liveIsOffRoute = false
        consecutiveSkippedFuelCount = 0
        lastWasDueNow = false
        lastAlertedCueSignature = nil
        lastAlertedStopId = nil
        cueAlertEpoch += 1
        activeConfirmation = nil
        confirmationExpiresAt = nil
        lastPushedState = nil
        lastPushedProgressKm = -1

        let plan = buildPhaseQueues(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            amenities: amenities,
            climbs: climbs,
            carbsPerHr: carbsPerHr,
            lang: lang
        )

        let eatSec = plan.eatIntervalSeconds
        let sipSec = HydrationReminderCadence.resolvedIntervalSeconds(
            cadence: hydrationCadence,
            temperatureC: trip.weather.temperatureC
        )
        liveEatIntervalSec = eatSec
        liveSipIntervalSec = sipSec
        let now = Date()
        if let eatSec {
            liveEatDueAt = now.addingTimeInterval(TimeInterval(eatSec))
            liveEatRemainingWhenPaused = eatSec
        } else {
            liveEatDueAt = nil
            liveEatRemainingWhenPaused = 0
        }
        if let sipSec {
            let staggeredSipSec: Int
            if let eatSec, abs(sipSec - eatSec) < 240 {
                staggeredSipSec = max(600, sipSec - 300)
            } else {
                staggeredSipSec = sipSec
            }
            liveSipDueAt = now.addingTimeInterval(TimeInterval(staggeredSipSec))
            liveSipRemainingWhenPaused = staggeredSipSec
        } else {
            liveSipDueAt = nil
            liveSipRemainingWhenPaused = 0
        }

        activeTripId = trip.id
        activePhase = startAtPhase

        if startAtPhase == .during {
            for i in beforeSteps.indices {
                beforeSteps[i].state = .done
            }
            if !duringDots.isEmpty {
                duringDots[0] = RideActivityMilestoneDot(id: duringDots[0].id, kind: duringDots[0].kind, state: .active)
            }
        }

        let initialState = buildContentState()
        lastPushedState = initialState
        persistCheckpoint(force: true)
        scheduleBackupCueNotificationIfNeeded(for: initialState)
        launchOrReplaceActivity(for: trip, state: initialState, alert: nil)
        startCountdownMonitor()
    }

    /// Refreshes an already-active Live Activity when the user edits their trip plan,
    /// stops, pre-ride meal style, or rider nutrition preferences — preserving step progress.
    public func refreshActivePlan(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        climbs: [DetectedClimb],
        timeline: ReverseTimelineCalculation,
        nutritionPhases: [NutritionPhase],
        plannedSpeedKmH: Double,
        carbsPerHr: Int,
        lang: CadenceLang
    ) {
        guard isActivityActive, activeTripId == trip.id, let phase = activePhase else { return }

        let priorBeforeStates = Dictionary(uniqueKeysWithValues: beforeSteps.map { ($0.id, $0.state) })
        let priorAfterStates = Dictionary(uniqueKeysWithValues: afterSteps.map { ($0.id, $0.state) })
        let priorDuringActiveIdx = duringDots.firstIndex(where: { $0.state == .active }) ?? 0

        currentTrip = trip
        currentRiderSpecs = riderSpecs
        currentAmenities = amenities
        currentClimbs = climbs
        currentPlannedSpeedKmH = max(12.0, plannedSpeedKmH)
        currentCarbsPerHr = carbsPerHr
        currentLang = lang
        liveTotalKm = max(0.1, trip.route.distanceKm)

        let plan = buildPhaseQueues(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            amenities: amenities,
            climbs: climbs,
            carbsPerHr: carbsPerHr,
            lang: lang
        )

        // Restore completed/skipped states for matching step IDs
        if phase == .before {
            for i in beforeSteps.indices {
                if let prev = priorBeforeStates[beforeSteps[i].id], prev == .done || prev == .skipped {
                    beforeSteps[i].state = prev
                } else {
                    beforeSteps[i].state = .upcoming
                }
            }
            if let nextIdx = beforeSteps.firstIndex(where: { $0.state == .upcoming }) {
                currentBeforeIndex = nextIdx
                beforeSteps[nextIdx].state = .active
            } else if !beforeSteps.isEmpty {
                currentBeforeIndex = beforeSteps.count - 1
                beforeSteps[currentBeforeIndex].state = .active
            }
        } else {
            for i in beforeSteps.indices {
                if priorBeforeStates[beforeSteps[i].id] != .skipped {
                    beforeSteps[i].state = .done
                } else {
                    beforeSteps[i].state = .skipped
                }
            }
        }

        if phase == .during {
            let clampedIdx = min(max(0, priorDuringActiveIdx), max(0, duringDots.count - 1))
            for i in duringDots.indices {
                let state: RideActivityDotState = i < clampedIdx ? .done : (i == clampedIdx ? .active : .upcoming)
                duringDots[i] = RideActivityMilestoneDot(id: duringDots[i].id, kind: duringDots[i].kind, state: state)
            }
            liveEatIntervalSec = plan.eatIntervalSeconds
            if let eatSec = plan.eatIntervalSeconds {
                if liveEatDueAt == nil {
                    liveEatDueAt = Date().addingTimeInterval(TimeInterval(eatSec))
                    liveEatRemainingWhenPaused = eatSec
                }
            } else {
                liveEatDueAt = nil
                liveEatRemainingWhenPaused = 0
            }
        } else if phase == .after {
            for i in duringDots.indices {
                duringDots[i] = RideActivityMilestoneDot(id: duringDots[i].id, kind: duringDots[i].kind, state: .done)
            }
            for i in afterSteps.indices {
                if let prev = priorAfterStates[afterSteps[i].id], prev == .done || prev == .skipped {
                    afterSteps[i].state = prev
                } else {
                    afterSteps[i].state = .upcoming
                }
            }
            if let nextIdx = afterSteps.firstIndex(where: { $0.state == .upcoming }) {
                currentAfterIndex = nextIdx
                afterSteps[nextIdx].state = .active
            } else if !afterSteps.isEmpty {
                currentAfterIndex = afterSteps.count - 1
                afterSteps[currentAfterIndex].state = .active
            }
        }

        let state = buildContentState()
        lastPushedState = state
        persistCheckpoint(force: true)
        scheduleBackupCueNotificationIfNeeded(for: state)
        Task {
            await updateCurrentActivity(state: state, alert: nil)
        }
    }

    /// Restores an in-progress Live Ride + Live Activity timeline from disk after an OS
    /// background termination (jetsam), headless LiveActivityIntent launch, or app restart.
    @discardableResult
    public func restoreFromCheckpointIfNeeded(requireRunningActivity: Bool = false) -> LiveRideCheckpoint? {
        if activePhase != nil, currentTrip != nil {
            return buildCheckpointSnapshot()
        }
        guard let checkpoint = LiveRideCheckpointStore.load() else { return nil }
        let activeActivities = Activity<CadenceRideActivityAttributes>.activities
        if requireRunningActivity && activeActivities.isEmpty {
            return nil
        }

        currentTrip = checkpoint.trip
        currentRiderSpecs = checkpoint.riderSpecs
        currentAmenities = checkpoint.amenities
        currentClimbs = checkpoint.climbs
        currentPlannedSpeedKmH = max(12.0, checkpoint.plannedSpeedKmH)
        currentCarbsPerHr = checkpoint.carbsPerHr
        currentLang = CadenceLang(rawValue: checkpoint.langRaw) ?? .en

        beforeSteps = checkpoint.beforeSteps.map { step in
            TimelineQueueStep(
                id: step.id,
                kind: Self.mapCueKind(step.kind),
                badgeTitle: step.badgeTitle,
                compactLabel: step.compactLabel,
                headline: step.headline,
                targetDate: step.targetDate,
                timeHHMM: step.timeHHMM,
                offsetFromArrivalMinutes: step.offsetFromArrivalMinutes,
                state: RideActivityDotState(rawValue: step.stateRaw) ?? .upcoming
            )
        }
        currentBeforeIndex = max(0, min(checkpoint.currentBeforeIndex, max(0, beforeSteps.count - 1)))

        duringDots = checkpoint.duringDots.map { dot in
            RideActivityMilestoneDot(
                id: dot.id,
                kind: Self.mapCueKind(dot.kind),
                state: RideActivityDotState(rawValue: dot.stateRaw) ?? .upcoming
            )
        }

        afterSteps = checkpoint.afterSteps.map { step in
            TimelineQueueStep(
                id: step.id,
                kind: Self.mapCueKind(step.kind),
                badgeTitle: step.badgeTitle,
                compactLabel: step.compactLabel,
                headline: step.headline,
                targetDate: step.targetDate,
                timeHHMM: step.timeHHMM,
                offsetFromArrivalMinutes: step.offsetFromArrivalMinutes,
                state: RideActivityDotState(rawValue: step.stateRaw) ?? .upcoming
            )
        }
        currentAfterIndex = max(0, min(checkpoint.currentAfterIndex, max(0, afterSteps.count - 1)))

        fuelLabels = checkpoint.fuelLabels
        fuelLabelIndex = max(0, checkpoint.fuelLabelIndex)
        hydrationCueHeadline = checkpoint.hydrationCueHeadline
        requiresOnBikeFuel = checkpoint.requiresOnBikeFuel
        plannedMidRideStops = checkpoint.plannedMidRideStops
        hardDepartureHHMM = checkpoint.hardDepartureHHMM
        consecutiveSkippedFuelCount = checkpoint.consecutiveSkippedFuelCount
        lastAlertedStopId = checkpoint.lastAlertedStopId
        currentActivityId = activeActivities.first(where: { $0.id == checkpoint.currentActivityId })?.id
            ?? activeActivities.first?.id
            ?? checkpoint.currentActivityId

        liveTotalKm = max(0.1, checkpoint.trip.route.distanceKm)
        liveProgressKm = max(0.0, checkpoint.progressKm)
        liveIsPaused = checkpoint.isPaused
        liveIsSessionRunning = checkpoint.isSessionRunning
        liveRideStartDate = checkpoint.rideStartDate
        livePauseStartedAt = checkpoint.pauseStartedAt
        liveAccumulatedPausedSeconds = checkpoint.accumulatedPausedSeconds
        liveElapsedSeconds = checkpoint.elapsedSeconds
        liveMovingSeconds = checkpoint.movingSeconds
        liveSnacksLogged = checkpoint.snacksLogged
        liveSipsLogged = checkpoint.sipsLogged
        liveIsFreeRideMode = checkpoint.isFreeRideMode
        liveEatIntervalSec = checkpoint.eatIntervalSec
        liveSipIntervalSec = checkpoint.sipIntervalSec
        liveEatDueAt = checkpoint.eatDueAt
        liveSipDueAt = checkpoint.sipDueAt
        liveEatRemainingWhenPaused = checkpoint.eatRemainingWhenPaused
        liveSipRemainingWhenPaused = checkpoint.sipRemainingWhenPaused
        liveIsOffRoute = false
        liveOffRouteMeters = 0

        activeConfirmation = nil
        confirmationExpiresAt = nil
        activeTripId = checkpoint.trip.id
        activePhase = RideActivityPhase(rawValue: checkpoint.activePhaseRaw) ?? .during
        lastPushedState = nil
        lastPushedProgressKm = liveProgressKm

        // If the OS had dismissed the Live Activity while user force-quit, re-launch it at their restored progress
        if !requireRunningActivity && activeActivities.isEmpty {
            let restoredState = buildContentState()
            lastPushedState = restoredState
            launchOrReplaceActivity(for: checkpoint.trip, state: restoredState, alert: nil)
        }
        startCountdownMonitor()
        return checkpoint
    }

    public func persistCheckpoint(force: Bool = false) {
        guard let snapshot = buildCheckpointSnapshot() else { return }
        if !force {
            let now = Date()
            let elapsedSinceSave = lastCheckpointSavedAt.map { now.timeIntervalSince($0) } ?? .infinity
            let distDelta = abs(liveProgressKm - lastCheckpointProgressKm)
            guard elapsedSinceSave >= 15.0 || distDelta >= 0.3 else { return }
        }
        lastCheckpointSavedAt = Date()
        lastCheckpointProgressKm = liveProgressKm
        LiveRideCheckpointStore.save(snapshot)
    }

    private func buildCheckpointSnapshot() -> LiveRideCheckpoint? {
        guard let trip = currentTrip, let phase = activePhase else { return nil }
        return LiveRideCheckpoint(
            savedAt: Date(),
            trip: trip,
            riderSpecs: currentRiderSpecs,
            amenities: currentAmenities,
            climbs: currentClimbs,
            langRaw: currentLang.rawValue,
            plannedSpeedKmH: currentPlannedSpeedKmH,
            carbsPerHr: currentCarbsPerHr,
            activePhaseRaw: phase.rawValue,
            beforeSteps: beforeSteps.map {
                LiveRideCheckpointStep(
                    id: $0.id,
                    kind: Self.mapCueCategory($0.kind),
                    badgeTitle: $0.badgeTitle,
                    compactLabel: $0.compactLabel,
                    headline: $0.headline,
                    targetDate: $0.targetDate,
                    timeHHMM: $0.timeHHMM,
                    offsetFromArrivalMinutes: $0.offsetFromArrivalMinutes,
                    stateRaw: $0.state.rawValue
                )
            },
            currentBeforeIndex: currentBeforeIndex,
            duringDots: duringDots.map {
                LiveRideCheckpointDot(
                    id: $0.id,
                    kind: Self.mapCueCategory($0.kind),
                    stateRaw: $0.state.rawValue
                )
            },
            afterSteps: afterSteps.map {
                LiveRideCheckpointStep(
                    id: $0.id,
                    kind: Self.mapCueCategory($0.kind),
                    badgeTitle: $0.badgeTitle,
                    compactLabel: $0.compactLabel,
                    headline: $0.headline,
                    targetDate: $0.targetDate,
                    timeHHMM: $0.timeHHMM,
                    offsetFromArrivalMinutes: $0.offsetFromArrivalMinutes,
                    stateRaw: $0.state.rawValue
                )
            },
            currentAfterIndex: currentAfterIndex,
            fuelLabels: fuelLabels,
            fuelLabelIndex: fuelLabelIndex,
            hydrationCueHeadline: hydrationCueHeadline,
            requiresOnBikeFuel: requiresOnBikeFuel,
            plannedMidRideStops: plannedMidRideStops,
            hardDepartureHHMM: hardDepartureHHMM,
            consecutiveSkippedFuelCount: consecutiveSkippedFuelCount,
            lastAlertedStopId: lastAlertedStopId,
            currentActivityId: currentActivityId,
            isSessionRunning: liveIsSessionRunning,
            isPaused: liveIsPaused,
            rideStartDate: liveRideStartDate,
            pauseStartedAt: livePauseStartedAt,
            accumulatedPausedSeconds: liveAccumulatedPausedSeconds,
            elapsedSeconds: liveElapsedSeconds,
            movingSeconds: liveMovingSeconds,
            progressKm: liveProgressKm,
            snacksLogged: liveSnacksLogged,
            sipsLogged: liveSipsLogged,
            eatIntervalSec: liveEatIntervalSec,
            sipIntervalSec: liveSipIntervalSec,
            eatDueAt: liveEatDueAt,
            sipDueAt: liveSipDueAt,
            eatRemainingWhenPaused: liveEatRemainingWhenPaused,
            sipRemainingWhenPaused: liveSipRemainingWhenPaused,
            isFreeRideMode: liveIsFreeRideMode
        )
    }

    /// Transitions an already-active `.before` Live Activity into `.during` when the rider
    /// taps "Start ride" inside the app (without re-triggering background session creation).
    public func transitionToDuringRideFromAppSession() {
        guard let trip = currentTrip, activePhase == .before else { return }

        for i in beforeSteps.indices where beforeSteps[i].state != .skipped {
            beforeSteps[i].state = .done
        }
        activePhase = .during
        liveIsSessionRunning = true
        liveRideStartDate = Date()
        cueAlertEpoch += 1
        lastAlertedCueSignature = nil
        lastWasDueNow = false
        if !duringDots.isEmpty {
            duringDots[0] = RideActivityMilestoneDot(id: duringDots[0].id, kind: duringDots[0].kind, state: .active)
        }
        let state = buildContentState()
        lastPushedState = state
        lastPushedProgressKm = -1
        persistCheckpoint(force: true)
        scheduleBackupCueNotificationIfNeeded(for: state)
        launchOrReplaceActivity(for: trip, state: state, alert: nil)
    }

    public func syncFromLiveSession(_ session: LiveRideSessionManager) {
        guard activeTripId == session.trip.id, activePhase == .during else { return }

        liveProgressKm = session.progressKm
        liveTotalKm = max(0.1, session.trip.route.distanceKm)
        liveIsPaused = session.isPaused
        liveIsSessionRunning = session.isRunning && !session.isFinished
        liveRideStartDate = session.rideStartDate
        livePauseStartedAt = session.pauseStartedAt
        liveAccumulatedPausedSeconds = session.accumulatedPausedSeconds
        liveElapsedSeconds = session.elapsedSeconds
        liveMovingSeconds = session.movingSeconds
        liveSnacksLogged = session.snacksLogged
        liveSipsLogged = session.sipsLogged
        liveIsFreeRideMode = session.isFreeRideMode
        liveEatIntervalSec = session.eatIntervalSeconds
        liveSipIntervalSec = session.sipIntervalSeconds
        liveEatDueAt = session.eatDueAt
        liveSipDueAt = session.sipDueAt
        liveEatRemainingWhenPaused = session.eatIntervalSeconds != nil ? max(0, session.eatCountdownSeconds) : 0
        liveSipRemainingWhenPaused = session.sipIntervalSeconds != nil ? max(0, session.sipCountdownSeconds) : 0
        liveUpcoming = session.upcoming
        liveIsOffRoute = session.isFreeRideMode ? false : session.isOffRoute
        liveOffRouteMeters = session.isFreeRideMode ? 0 : session.distanceFromRouteM
        if !liveIsOffRoute && lastAlertedCueSignature == "\(RideActivityPhase.during.rawValue)-offRoute-\(cueAlertEpoch)" {
            lastAlertedCueSignature = nil
        }

        if session.isFinished {
            transitionToAfterRide()
            return
        }

        persistCheckpoint(force: false)

        // Auto-clear expired confirmation safety net
        if let exp = confirmationExpiresAt, exp <= Date() {
            activeConfirmation = nil
            confirmationExpiresAt = nil
        }

        // Don't overwrite the 2.0s visual confirmation banner or race an in-flight intent action
        guard activeConfirmation == nil, !isHandlingIntentAction else { return }

        let state = buildContentState()
        guard shouldPushActivityUpdate(newState: state, currentProgressKm: session.progressKm) else { return }

        let alert = evaluateAttentionPulse(for: state)
        lastPushedState = state
        lastPushedProgressKm = session.progressKm
        if alert != nil {
            cancelBackupCueNotification()
        } else {
            scheduleBackupCueNotificationIfNeeded(for: state)
        }
        Task {
            await updateCurrentActivity(state: state, alert: alert)
        }
    }

    private func shouldPushActivityUpdate(
        newState: CadenceRideActivityAttributes.ContentState,
        currentProgressKm: Double
    ) -> Bool {
        guard let prev = lastPushedState else { return true }
        if prev.phase != newState.phase
            || prev.cueKind != newState.cueKind
            || prev.cueHeadline != newState.cueHeadline
            || prev.promptTitle != newState.promptTitle
            || prev.statusPillText != newState.statusPillText
            || prev.isDueNow != newState.isDueNow
            || prev.isActionPrompt != newState.isActionPrompt
            || prev.isPaused != newState.isPaused
            || prev.confirmation != newState.confirmation
            || prev.beforeDots != newState.beforeDots
            || prev.duringDots != newState.duringDots
            || prev.afterDots != newState.afterDots {
            return true
        }
        switch (prev.targetDate, newState.targetDate) {
        case (nil, .some), (.some, nil):
            return true
        case let (a?, b?):
            if abs(a.timeIntervalSince(b)) > 3.0 {
                return true
            }
        case (nil, nil):
            break
        }
        if abs(currentProgressKm - lastPushedProgressKm) >= 0.2 {
            return true
        }
        return false
    }

    public func transitionToAfterRide() {
        guard currentTrip != nil else {
            endActivity(immediately: true)
            return
        }

        if afterSteps.isEmpty {
            endActivity(immediately: true)
            return
        }

        for i in duringDots.indices {
            if duringDots[i].state == .active || duringDots[i].state == .upcoming {
                duringDots[i] = RideActivityMilestoneDot(id: duringDots[i].id, kind: duringDots[i].kind, state: .done)
            }
        }

        // Re-anchor post-ride deadlines to actual ride finish time rather than stale pre-ride start time
        let finishedAt = Date()
        for i in afterSteps.indices {
            let old = afterSteps[i]
            let offsetMin = old.offsetFromArrivalMinutes ?? 0
            let targetDate: Date? = offsetMin > 0
                ? finishedAt.addingTimeInterval(TimeInterval(offsetMin * 60))
                : nil
            let anchoredHHMM = LiveRouteSnapper.formatHHMM(targetDate ?? finishedAt)
            afterSteps[i] = TimelineQueueStep(
                id: old.id,
                kind: old.kind,
                badgeTitle: old.badgeTitle,
                compactLabel: old.compactLabel,
                headline: old.headline,
                targetDate: targetDate,
                timeHHMM: anchoredHHMM,
                offsetFromArrivalMinutes: old.offsetFromArrivalMinutes,
                state: i == 0 ? .active : .upcoming
            )
        }

        activePhase = .after
        liveIsSessionRunning = false
        currentAfterIndex = 0
        cueAlertEpoch += 1
        lastAlertedCueSignature = nil
        lastWasDueNow = false

        let state = buildContentState()
        lastPushedState = state
        persistCheckpoint(force: true)
        cancelBackupCueNotification()
        let alert = AlertConfiguration(
            title: LocalizedStringResource(stringLiteral: currentLang == .fr ? "Sortie terminée !" : "Ride complete!"),
            body: LocalizedStringResource(stringLiteral: afterSteps[0].headline),
            sound: .default
        )
        Task {
            await updateCurrentActivity(state: state, alert: alert)
        }
    }

    public func endActivity(immediately: Bool) {
        countdownMonitorTask?.cancel()
        countdownMonitorTask = nil
        activeConfirmation = nil
        confirmationExpiresAt = nil
        lastPushedState = nil
        activeTripId = nil
        activePhase = nil
        currentActivityId = nil
        liveIsSessionRunning = false
        cancelBackupCueNotification()
        LiveRideCheckpointStore.clear()

        let finalState = buildContentState()
        let policy: ActivityUIDismissalPolicy = immediately ? .immediate : .default

        Task {
            await Self.performEndAllActivities(
                finalContent: ActivityContent(state: finalState, staleDate: nil),
                policy: policy
            )
        }
    }

    // MARK: - Interactive Button Handling (LiveActivityIntent)

    public func handleIntentAction(_ action: CadenceLiveActivityIntentAction) async {
        // Hold a short background assertion so iOS never suspends mid-intent before the 2s feedback clears
        let bgTaskId = UIApplication.shared.beginBackgroundTask(withName: "CadenceLiveActivityIntent")
        defer {
            if bgTaskId != .invalid {
                UIApplication.shared.endBackgroundTask(bgTaskId)
            }
        }

        // Cold-launch recovery: if iOS terminated the suspended app mid-ride and just relaunched
        // us headlessly to deliver this LiveActivityIntent tap, hydrate immediately from disk!
        if activePhase == nil {
            if let restored = restoreFromCheckpointIfNeeded(requireRunningActivity: false),
               restored.activePhaseRaw == RideActivityPhase.during.rawValue {
                onRequestResumeBackgroundRideFromCheckpoint?(restored)
            }
        }
        guard let phase = activePhase else { return }

        // Clear any expired confirmation so buttons can NEVER become permanently locked
        if let exp = confirmationExpiresAt, exp <= Date() {
            activeConfirmation = nil
            confirmationExpiresAt = nil
        }

        // Prevent concurrent overlapping intent animations & accidental winter-glove double-taps
        if isHandlingIntentAction {
            return
        }
        if action == .primary || action == .secondary || action == .snooze {
            if activeConfirmation != nil {
                return
            }
            if let last = lastIntentActionAt, Date().timeIntervalSince(last) < 1.0 {
                return
            }
            lastIntentActionAt = Date()
        }

        isHandlingIntentAction = true
        defer { isHandlingIntentAction = false }

        switch phase {
        case .before:
            await handleBeforeAction(action)
        case .during:
            await handleDuringAction(action)
        case .after:
            await handleAfterAction(action)
        }
    }

    /// Shows the Figma 273:9088 Feedback banner for 2.0 seconds directly inside the awaited
    /// `LiveActivityIntent.perform()` lifecycle, then reverts cleanly back to the live compact
    /// countdown BEFORE returning so iOS can never freeze the banner on screen.
    private func showConfirmationAndRevert(
        title: String,
        cueKind: RideActivityCueKind,
        isSkipped: Bool,
        isSnoozed: Bool = false
    ) async {
        if isSkipped || isSnoozed {
            CadenceHaptics.impact(.light)
        } else {
            CadenceHaptics.success()
        }

        cueAlertEpoch += 1
        lastAlertedCueSignature = nil
        lastWasDueNow = false

        activeConfirmation = RideActivityConfirmation(
            title: title,
            cueKind: cueKind,
            isSkipped: isSkipped,
            isSnoozed: isSnoozed
        )
        confirmationExpiresAt = Date().addingTimeInterval(2.2)

        let confirmedState = buildContentState()
        lastPushedState = confirmedState
        persistCheckpoint(force: true)
        await updateCurrentActivity(state: confirmedState, alert: nil)

        try? await Task.sleep(for: .seconds(2.0))

        // Only clear if we're still active
        activeConfirmation = nil
        confirmationExpiresAt = nil
        guard activePhase != nil else { return }

        let nextState = buildContentState()
        lastPushedState = nextState
        persistCheckpoint(force: true)
        scheduleBackupCueNotificationIfNeeded(for: nextState)
        await updateCurrentActivity(state: nextState, alert: nil)
    }

    private func handleBeforeAction(_ action: CadenceLiveActivityIntentAction) async {
        guard currentBeforeIndex < beforeSteps.count else { return }
        let current = beforeSteps[currentBeforeIndex]
        let isFr = currentLang == .fr

        switch action {
        case .leftControl, .snooze:
            // +10m delay on current pre-ride target
            let existing = current.targetDate ?? Date()
            let shifted = max(Date(), existing).addingTimeInterval(600)
            let old = beforeSteps[currentBeforeIndex]
            beforeSteps[currentBeforeIndex] = TimelineQueueStep(
                id: old.id,
                kind: old.kind,
                badgeTitle: old.badgeTitle,
                compactLabel: old.compactLabel,
                headline: old.headline,
                targetDate: shifted,
                timeHHMM: LiveRouteSnapper.formatHHMM(shifted),
                offsetFromArrivalMinutes: old.offsetFromArrivalMinutes,
                state: .active
            )
            await showConfirmationAndRevert(
                title: isFr ? "Reporté\n+10 min" : "Delayed\n+10 min",
                cueKind: old.kind,
                isSkipped: false,
                isSnoozed: true
            )

        case .secondary:
            if current.kind == .readyToRide {
                // "Not yet" -> push rollout +10 min calmly
                let shifted = Date().addingTimeInterval(600)
                let old = beforeSteps[currentBeforeIndex]
                beforeSteps[currentBeforeIndex] = TimelineQueueStep(
                    id: old.id,
                    kind: old.kind,
                    badgeTitle: old.badgeTitle,
                    compactLabel: old.compactLabel,
                    headline: old.headline,
                    targetDate: shifted,
                    timeHHMM: LiveRouteSnapper.formatHHMM(shifted),
                    offsetFromArrivalMinutes: old.offsetFromArrivalMinutes,
                    state: .active
                )
                await showConfirmationAndRevert(
                    title: isFr ? "Départ\n+10 min" : "Rollout\n+10 min",
                    cueKind: .readyToRide,
                    isSkipped: false,
                    isSnoozed: true
                )
            } else {
                beforeSteps[currentBeforeIndex].state = .skipped
                await advanceBeforeStep(previousKind: current.kind, isSkipped: true)
            }

        case .primary:
            beforeSteps[currentBeforeIndex].state = .done
            if current.kind == .readyToRide {
                // Seamless handoff: reset Apple's 8-hour Live Activity clock and start background GPS quietly!
                await promoteToDuringRideFreshActivity()
            } else {
                await advanceBeforeStep(previousKind: current.kind, isSkipped: false)
            }
        }
    }

    private func advanceBeforeStep(previousKind: RideActivityCueKind, isSkipped: Bool) async {
        let isFr = currentLang == .fr
        currentBeforeIndex += 1
        if currentBeforeIndex < beforeSteps.count {
            beforeSteps[currentBeforeIndex].state = .active
            await showConfirmationAndRevert(
                title: isSkipped
                    ? (isFr ? "Étape\npassée" : "Step\nskipped")
                    : (isFr ? "Étape\nvalidée" : "Step\ndone"),
                cueKind: previousKind,
                isSkipped: isSkipped
            )
        } else {
            await promoteToDuringRideFreshActivity()
        }
    }

    private func promoteToDuringRideFreshActivity() async {
        guard let trip = currentTrip else { return }

        for i in beforeSteps.indices where beforeSteps[i].state != .skipped {
            beforeSteps[i].state = .done
        }

        activePhase = .during
        liveIsSessionRunning = true
        liveRideStartDate = Date()
        cueAlertEpoch += 1
        lastAlertedCueSignature = nil
        lastWasDueNow = false
        if !duringDots.isEmpty {
            duringDots[0] = RideActivityMilestoneDot(id: duringDots[0].id, kind: duringDots[0].kind, state: .active)
        }

        // Start silent background GPS ride session without yanking user out of Apple Workout!
        onRequestStartBackgroundRide?(
            trip,
            currentAmenities,
            currentClimbs,
            currentPlannedSpeedKmH,
            currentCarbsPerHr
        )

        let state = buildContentState()
        lastPushedState = state
        persistCheckpoint(force: true)
        scheduleBackupCueNotificationIfNeeded(for: state)
        // End Before-Ride Activity and start a fresh During-Ride Activity to reset the 8-hour timer
        await launchOrReplaceActivityAsync(for: trip, state: state, alert: nil)
    }

    private func handleDuringAction(_ action: CadenceLiveActivityIntentAction) async {
        let isFr = currentLang == .fr
        switch action {
        case .leftControl:
            liveIsPaused.toggle()
            if liveIsPaused {
                livePauseStartedAt = Date()
                liveEatRemainingWhenPaused = liveEatDueAt.map { max(0, Int(ceil($0.timeIntervalSinceNow))) } ?? 0
                liveSipRemainingWhenPaused = liveSipDueAt.map { max(0, Int(ceil($0.timeIntervalSinceNow))) } ?? 0
                cancelBackupCueNotification()
            } else {
                if let pauseStart = livePauseStartedAt {
                    liveAccumulatedPausedSeconds += Date().timeIntervalSince(pauseStart)
                }
                livePauseStartedAt = nil
                if liveEatIntervalSec != nil {
                    liveEatDueAt = Date().addingTimeInterval(TimeInterval(liveEatRemainingWhenPaused))
                }
                if liveSipIntervalSec != nil {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(liveSipRemainingWhenPaused))
                }
            }
            onRequestTogglePause?()
            let state = buildContentState()
            lastPushedState = state
            persistCheckpoint(force: true)
            if !liveIsPaused {
                scheduleBackupCueNotificationIfNeeded(for: state)
            }
            await updateCurrentActivity(state: state, alert: nil)

        case .snooze:
            // Defer / Snooze (+5 min) from the Figma 291:446 User Prompt orange button
            let activeCue = resolveDuringCueKind()
            let snoozeSec = 300
            let confirmTitle: String
            switch activeCue {
            case .fuel:
                if liveEatIntervalSec != nil {
                    liveEatDueAt = Date().addingTimeInterval(TimeInterval(snoozeSec))
                    liveEatRemainingWhenPaused = snoozeSec
                }
                onRequestSnoozeSnack?(snoozeSec)
                confirmTitle = isFr ? "Reporté\n+5 min" : "Snoozed\n+5 min"
            case .hydration:
                if liveSipIntervalSec != nil {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(snoozeSec))
                    liveSipRemainingWhenPaused = snoozeSec
                }
                onRequestSnoozeSip?(snoozeSec)
                confirmTitle = isFr ? "Reporté\n+5 min" : "Snoozed\n+5 min"
            case .waterStop:
                lastAlertedStopId = activePinnedWaterStop()?.amenity.id ?? activePlannedMidRideStop(matching: .waterStop)?.id
                confirmTitle = isFr ? "Arrêt\nreporté" : "Next\nstop"
            case .bakeryStop:
                lastAlertedStopId = activePinnedFoodStop()?.amenity.id ?? activePlannedMidRideStop(matching: .bakeryStop)?.id
                confirmTitle = isFr ? "Arrêt\nreporté" : "Next\nstop"
            case .offRoute:
                liveIsOffRoute = false
                liveOffRouteMeters = 0
                onRequestIgnoreOffRoute?()
                confirmTitle = isFr ? "Alerte\nignorée" : "Alert\nmuted"
            default:
                confirmTitle = isFr ? "Reporté\n+5 min" : "Snoozed\n+5 min"
            }
            await showConfirmationAndRevert(
                title: confirmTitle,
                cueKind: activeCue,
                isSkipped: false,
                isSnoozed: true
            )

        case .secondary:
            // Calm adaptive skip: advance immediately without incrementing logged counts!
            let activeCue = resolveDuringCueKind()
            if activeCue == .fuel {
                consecutiveSkippedFuelCount += 1
                fuelLabelIndex += 1
                if let eatSec = liveEatIntervalSec {
                    let nextEatSec = consecutiveSkippedFuelCount >= 2 ? max(600, eatSec - 300) : eatSec
                    liveEatDueAt = Date().addingTimeInterval(TimeInterval(nextEatSec))
                    liveEatRemainingWhenPaused = nextEatSec
                    onRequestSkipSnack?(nextEatSec)
                }
            } else if activeCue == .hydration {
                if let sipSec = liveSipIntervalSec {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(sipSec))
                    liveSipRemainingWhenPaused = sipSec
                }
                onRequestSkipSip?()
            } else if activeCue == .waterStop {
                lastAlertedStopId = activePinnedWaterStop()?.amenity.id ?? activePlannedMidRideStop(matching: .waterStop)?.id
            } else if activeCue == .bakeryStop {
                lastAlertedStopId = activePinnedFoodStop()?.amenity.id ?? activePlannedMidRideStop(matching: .bakeryStop)?.id
            } else if activeCue == .offRoute {
                liveIsOffRoute = false
                liveOffRouteMeters = 0
                onRequestIgnoreOffRoute?()
                let state = buildContentState()
                lastPushedState = state
                persistCheckpoint(force: true)
                await updateCurrentActivity(state: state, alert: nil)
                return
            }
            markDuringDot(state: .skipped)
            await showConfirmationAndRevert(
                title: isFr ? "Étape\npassée" : "Step\nskipped",
                cueKind: activeCue,
                isSkipped: true
            )

        case .primary:
            let activeCue = resolveDuringCueKind()
            let confirmTitle: String
            switch activeCue {
            case .fuel:
                consecutiveSkippedFuelCount = 0
                fuelLabelIndex += 1
                liveSnacksLogged += 1
                onRequestLogSnack?()
                if let eatSec = liveEatIntervalSec {
                    liveEatDueAt = Date().addingTimeInterval(TimeInterval(eatSec))
                    liveEatRemainingWhenPaused = eatSec
                }
                confirmTitle = isFr ? "1 ravito\npris" : "1 fuel\ntaken"
            case .hydration:
                liveSipsLogged += 1
                onRequestLogSip?()
                if let sipSec = liveSipIntervalSec {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(sipSec))
                    liveSipRemainingWhenPaused = sipSec
                }
                confirmTitle = isFr ? "1 gorgée\nprise" : "1 sip\ntaken"
            case .waterStop:
                liveSipsLogged += 1
                onRequestLogSip?()
                if let sipSec = liveSipIntervalSec {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(sipSec))
                    liveSipRemainingWhenPaused = sipSec
                }
                lastAlertedStopId = activePinnedWaterStop()?.amenity.id ?? activePlannedMidRideStop(matching: .waterStop)?.id
                confirmTitle = isFr ? "Bidon\nrempli" : "Water\ntaken"
            case .bakeryStop:
                if requiresOnBikeFuel {
                    liveSnacksLogged += 1
                    onRequestLogSnack?()
                    if let eatSec = liveEatIntervalSec {
                        liveEatDueAt = Date().addingTimeInterval(TimeInterval(eatSec))
                        liveEatRemainingWhenPaused = eatSec
                    }
                }
                lastAlertedStopId = activePinnedFoodStop()?.amenity.id ?? activePlannedMidRideStop(matching: .bakeryStop)?.id
                confirmTitle = isFr ? "Arrêt\nvalidé" : "Stop\nlogged"
            case .offRoute:
                liveIsOffRoute = false
                liveOffRouteMeters = 0
                onRequestIgnoreOffRoute?()
                let state = buildContentState()
                lastPushedState = state
                persistCheckpoint(force: true)
                await updateCurrentActivity(state: state, alert: nil)
                return
            default:
                confirmTitle = isFr ? "Étape\nvalidée" : "Step\nlogged"
            }
            markDuringDot(state: .done)
            await showConfirmationAndRevert(
                title: confirmTitle,
                cueKind: activeCue,
                isSkipped: false
            )
        }
    }

    private func handleAfterAction(_ action: CadenceLiveActivityIntentAction) async {
        guard currentAfterIndex < afterSteps.count else {
            endActivity(immediately: true)
            return
        }
        let current = afterSteps[currentAfterIndex]
        let isFr = currentLang == .fr

        switch action {
        case .leftControl:
            endActivity(immediately: true)
        case .snooze:
            let shifted = Date().addingTimeInterval(600)
            afterSteps[currentAfterIndex] = TimelineQueueStep(
                id: current.id,
                kind: current.kind,
                badgeTitle: current.badgeTitle,
                compactLabel: current.compactLabel,
                headline: current.headline,
                targetDate: shifted,
                timeHHMM: LiveRouteSnapper.formatHHMM(shifted),
                offsetFromArrivalMinutes: current.offsetFromArrivalMinutes,
                state: .active
            )
            await showConfirmationAndRevert(
                title: isFr ? "Reporté\n+10 min" : "Delayed\n+10 min",
                cueKind: current.kind,
                isSkipped: false,
                isSnoozed: true
            )
        case .secondary:
            afterSteps[currentAfterIndex].state = .skipped
            await advanceAfterStep(previousKind: current.kind, isSkipped: true)
        case .primary:
            afterSteps[currentAfterIndex].state = .done
            await advanceAfterStep(previousKind: current.kind, isSkipped: false)
        }
    }

    private func advanceAfterStep(previousKind: RideActivityCueKind, isSkipped: Bool) async {
        let isFr = currentLang == .fr
        currentAfterIndex += 1
        if currentAfterIndex < afterSteps.count {
            afterSteps[currentAfterIndex].state = .active
            await showConfirmationAndRevert(
                title: isSkipped
                    ? (isFr ? "Étape\npassée" : "Step\nskipped")
                    : (isFr ? "Étape\nvalidée" : "Step\ndone"),
                cueKind: previousKind,
                isSkipped: isSkipped
            )
        } else {
            endActivity(immediately: true)
        }
    }

    private func markDuringDot(state: RideActivityDotState) {
        guard let activeIdx = duringDots.firstIndex(where: { $0.state == .active }) else { return }
        duringDots[activeIdx] = RideActivityMilestoneDot(id: duringDots[activeIdx].id, kind: duringDots[activeIdx].kind, state: state)
        let nextIdx = activeIdx + 1
        if nextIdx < duringDots.count {
            duringDots[nextIdx] = RideActivityMilestoneDot(id: duringDots[nextIdx].id, kind: duringDots[nextIdx].kind, state: .active)
        } else {
            // Sliding window: shift completed dots left and append only an enabled fuel/hydration dot
            let nextKind: RideActivityCueKind
            if requiresOnBikeFuel && liveSipDueAt != nil {
                nextKind = (duringDots.last?.kind == .fuel) ? .hydration : .fuel
            } else if requiresOnBikeFuel {
                nextKind = .fuel
            } else if liveSipDueAt != nil {
                nextKind = .hydration
            } else {
                nextKind = .complete
            }
            var shifted = Array(duringDots.dropFirst())
            shifted.append(RideActivityMilestoneDot(id: "d-\(UUID().uuidString.prefix(4))", kind: nextKind, state: .active))
            duringDots = shifted
        }
    }

    // MARK: - ActivityKit Lifecycle & Heartbeat

    private func launchOrReplaceActivity(
        for trip: TripProfile,
        state: CadenceRideActivityAttributes.ContentState,
        alert: AlertConfiguration?
    ) {
        Task {
            await launchOrReplaceActivityAsync(for: trip, state: state, alert: alert)
        }
    }

    private func launchOrReplaceActivityAsync(
        for trip: TripProfile,
        state: CadenceRideActivityAttributes.ContentState,
        alert: AlertConfiguration?
    ) async {
        areActivitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        guard areActivitiesEnabled else { return }

        let attributes = CadenceRideActivityAttributes(
            tripId: trip.id,
            tripName: trip.name,
            totalDistanceKm: max(0.1, trip.route.distanceKm),
            routeSilhouette: Self.makeRouteSilhouette(from: trip.route.coordinates ?? [])
        )
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(Self.activityStaleInterval))
        let alertTitle = alert.map { _ in state.cueBadgeTitle }
        let alertBody = alert.map { _ in state.cueHeadline }

        if let newId = await Self.performLaunchActivity(
            attributes: attributes,
            content: content,
            alertTitle: alertTitle,
            alertBody: alertBody
        ) {
            self.currentActivityId = newId
            self.persistCheckpoint(force: true)
        }
    }

    private func updateCurrentActivity(
        state: CadenceRideActivityAttributes.ContentState,
        alert: AlertConfiguration?
    ) async {
        let activityId = currentActivityId
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(Self.activityStaleInterval))
        let alertTitle = alert.map { _ in state.cueBadgeTitle }
        let alertBody = alert.map { _ in state.cueHeadline }
        if let resolvedId = await Self.performUpdateActivity(
            activityId: activityId,
            content: content,
            alertTitle: alertTitle,
            alertBody: alertBody
        ) {
            self.currentActivityId = resolvedId
        }
    }

    nonisolated private static func performLaunchActivity(
        attributes: CadenceRideActivityAttributes,
        content: ActivityContent<CadenceRideActivityAttributes.ContentState>,
        alertTitle: String?,
        alertBody: String?
    ) async -> String? {
        for stale in Activity<CadenceRideActivityAttributes>.activities {
            await stale.end(nil, dismissalPolicy: .immediate)
        }
        do {
            let activity = try Activity.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            if let alertTitle, let alertBody {
                let alertConfig = AlertConfiguration(
                    title: LocalizedStringResource(stringLiteral: alertTitle),
                    body: LocalizedStringResource(stringLiteral: alertBody),
                    sound: .default
                )
                await activity.update(content, alertConfiguration: alertConfig)
            }
            return activity.id
        } catch {
            return nil
        }
    }

    nonisolated private static func performUpdateActivity(
        activityId: String?,
        content: ActivityContent<CadenceRideActivityAttributes.ContentState>,
        alertTitle: String?,
        alertBody: String?
    ) async -> String? {
        let target: Activity<CadenceRideActivityAttributes>? = {
            if let activityId,
               let match = Activity<CadenceRideActivityAttributes>.activities.first(where: { $0.id == activityId }) {
                return match
            }
            return Activity<CadenceRideActivityAttributes>.activities.first
        }()
        guard let target else { return nil }

        if let alertTitle, let alertBody {
            let alertConfig = AlertConfiguration(
                title: LocalizedStringResource(stringLiteral: alertTitle),
                body: LocalizedStringResource(stringLiteral: alertBody),
                sound: .default
            )
            await target.update(content, alertConfiguration: alertConfig)
        } else {
            await target.update(content)
        }
        return target.id
    }

    nonisolated private static func performEndAllActivities(
        finalContent: ActivityContent<CadenceRideActivityAttributes.ContentState>,
        policy: ActivityUIDismissalPolicy
    ) async {
        for activity in Activity<CadenceRideActivityAttributes>.activities {
            await activity.end(finalContent, dismissalPolicy: policy)
        }
    }

    private func startCountdownMonitor() {
        countdownMonitorTask?.cancel()
        countdownMonitorTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.checkCountdownDueTransition()
                }
            }
        }
    }

    private func checkCountdownDueTransition() {
        guard activePhase != nil else { return }

        // Safety net: clear confirmation if it ever outlived its 2.2s window
        if let exp = confirmationExpiresAt, exp <= Date() {
            activeConfirmation = nil
            confirmationExpiresAt = nil
            let clearedState = buildContentState()
            lastPushedState = clearedState
            Task {
                await updateCurrentActivity(state: clearedState, alert: nil)
            }
            return
        }
        guard activeConfirmation == nil, !isHandlingIntentAction else { return }

        let state = buildContentState()
        if state.isActionPrompt && !lastWasDueNow {
            lastWasDueNow = true
            let alert = evaluateAttentionPulse(for: state)
            lastPushedState = state
            if alert != nil {
                cancelBackupCueNotification()
            }
            Task {
                await updateCurrentActivity(state: state, alert: alert)
            }
        } else if !state.isActionPrompt {
            lastWasDueNow = false
        }
    }

    private func evaluateAttentionPulse(for state: CadenceRideActivityAttributes.ContentState) -> AlertConfiguration? {
        // Off-route distance changes every meter; key only on the off-route state itself so it pulses at most once.
        let signature: String
        if state.cueKind == .offRoute {
            signature = "\(state.phase.rawValue)-offRoute-\(cueAlertEpoch)"
        } else {
            signature = "\(state.phase.rawValue)-\(state.cueKind.rawValue)-\(state.cueHeadline)-\(state.isActionPrompt)-\(cueAlertEpoch)"
        }
        let shouldPulse = state.isActionPrompt
        guard shouldPulse, signature != lastAlertedCueSignature else { return nil }
        lastAlertedCueSignature = signature
        return AlertConfiguration(
            title: LocalizedStringResource(stringLiteral: state.cueBadgeTitle),
            body: LocalizedStringResource(stringLiteral: state.cueHeadline),
            sound: .default
        )
    }

    /// Schedules a local notification fallback for upcoming cues so pre-ride steps (when GPS is not
    /// yet running) and worst-case OS suspension during a ride still notify the rider on time.
    /// Cancelled automatically whenever the Live Activity expands in real time.
    private func scheduleBackupCueNotificationIfNeeded(for state: CadenceRideActivityAttributes.ContentState) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.backupCueNotificationId])

        guard !state.isPaused,
              !state.isActionPrompt,
              let target = state.targetDate else { return }

        // In .during phase, offset by +15s so the Live Activity's own alertConfiguration expands first
        // cleanly without double-notifying; in .before / .after (no GPS wake), fire right on time.
        let leadOffset: TimeInterval = (state.phase == .during) ? 15.0 : 0.0
        let fireDate = target.addingTimeInterval(leadOffset)
        let interval = fireDate.timeIntervalSinceNow
        guard interval > 2.0 else { return }

        let content = UNMutableNotificationContent()
        content.title = state.cueBadgeTitle
        content.body = state.cueHeadline
        content.sound = .default
        if let tripId = activeTripId {
            content.userInfo = ["tripId": tripId, "action": "openLiveRide"]
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.backupCueNotificationId,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    private func cancelBackupCueNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.backupCueNotificationId])
    }

    // MARK: - Queue Builders & ContentState Assembly

    @discardableResult
    private func buildPhaseQueues(
        trip: TripProfile,
        timeline: ReverseTimelineCalculation,
        nutritionPhases: [NutritionPhase],
        amenities: [StageAmenity],
        climbs: [DetectedClimb],
        carbsPerHr: Int,
        lang: CadenceLang
    ) -> LiveActivityPlan {
        let plan = LiveActivityPlanEngine.buildPlan(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            amenities: amenities,
            climbs: climbs,
            carbsPerHr: carbsPerHr,
            hydrationEnabled: hydrationCadence != .off,
            lang: lang
        )

        let stageDate = plan.activeStageDepartureDate
        hardDepartureHHMM = plan.hardDepartureTime
        requiresOnBikeFuel = plan.requiresOnBikeFuel
        hydrationCueHeadline = plan.hydrationCueHeadline
        plannedMidRideStops = plan.plannedMidRideStops
        fuelLabels = plan.fuelCueHeadlines
        fuelLabelIndex = 0

        beforeSteps = plan.beforeSteps.enumerated().map { idx, step in
            TimelineQueueStep(
                id: step.id,
                kind: Self.mapCueKind(step.kind),
                badgeTitle: step.badgeTitle,
                compactLabel: step.compactLabel,
                headline: step.headline,
                targetDate: Self.parseStepDateTime(
                    dateStr: stageDate,
                    timeHHMM: step.timeHHMM,
                    referenceDepartureHHMM: plan.hardDepartureTime
                ),
                timeHHMM: step.timeHHMM,
                offsetFromArrivalMinutes: nil,
                state: idx == 0 ? .active : .upcoming
            )
        }
        currentBeforeIndex = 0

        duringDots = plan.duringMilestoneKinds.enumerated().map { idx, category in
            RideActivityMilestoneDot(
                id: "d-\(idx + 1)",
                kind: Self.mapCueKind(category),
                state: .upcoming
            )
        }

        afterSteps = plan.afterSteps.map { step in
            TimelineQueueStep(
                id: step.id,
                kind: Self.mapCueKind(step.kind),
                badgeTitle: step.badgeTitle,
                compactLabel: step.compactLabel,
                headline: step.headline,
                targetDate: Self.parseDateTime(dateStr: stageDate, timeHHMM: step.timeHHMM),
                timeHHMM: step.timeHHMM,
                offsetFromArrivalMinutes: step.offsetFromArrivalMinutes,
                state: .upcoming
            )
        }
        currentAfterIndex = 0

        return plan
    }

    private func activePinnedWaterStop() -> LiveUpcomingStop? {
        guard let water = liveUpcoming.nextWater,
              water.isPinned,
              water.distanceAheadKm <= 2.0,
              water.amenity.id != lastAlertedStopId else { return nil }
        return water
    }

    private func activePinnedFoodStop() -> LiveUpcomingStop? {
        guard let food = liveUpcoming.nextFood,
              food.isPinned,
              food.distanceAheadKm <= 2.0,
              food.amenity.id != lastAlertedStopId else { return nil }
        return food
    }

    private func activePlannedMidRideStop(matching category: LiveActivityCueCategory? = nil) -> LiveActivityPlannedStopCue? {
        plannedMidRideStops.first { stop in
            if let category, stop.kind != category { return false }
            if stop.id == lastAlertedStopId { return false }
            let aheadKm = stop.routeKm - liveProgressKm
            return aheadKm >= -0.15 && aheadKm <= 2.0
        }
    }

    private func resolveDuringCueKind() -> RideActivityCueKind {
        if liveIsOffRoute { return .offRoute }
        if activePinnedWaterStop() != nil {
            return .waterStop
        }
        if activePinnedFoodStop() != nil {
            return .bakeryStop
        }
        if let plannedStop = activePlannedMidRideStop() {
            return Self.mapCueKind(plannedStop.kind)
        }
        if let climb = liveUpcoming.nextClimb, climb.isCurrentlyClimbing || climb.distanceToStartKm <= 1.5 {
            return .climb
        }
        let eatRemaining: Int? = {
            guard requiresOnBikeFuel, let eatDueAt = liveEatDueAt else { return nil }
            return liveIsPaused ? liveEatRemainingWhenPaused : Int(ceil(eatDueAt.timeIntervalSinceNow))
        }()
        let sipRemaining: Int? = {
            guard let sipDueAt = liveSipDueAt else { return nil }
            return liveIsPaused ? liveSipRemainingWhenPaused : Int(ceil(sipDueAt.timeIntervalSinceNow))
        }()

        switch (eatRemaining, sipRemaining) {
        case let (eat?, sip?):
            return (eat <= sip || eat <= 0) ? .fuel : .hydration
        case (.some, nil):
            return .fuel
        case (nil, .some):
            return .hydration
        case (nil, nil):
            return .hydration
        }
    }

    private func buildContentState() -> CadenceRideActivityAttributes.ContentState {
        let isFr = currentLang == .fr
        let phase = activePhase ?? .during
        let beforeDots = beforeSteps.map { RideActivityMilestoneDot(id: $0.id, kind: $0.kind, state: $0.state) }
        let afterDots = afterSteps.map { RideActivityMilestoneDot(id: $0.id, kind: $0.kind, state: $0.state) }

        switch phase {
        case .before:
            let step = currentBeforeIndex < beforeSteps.count ? beforeSteps[currentBeforeIndex] : beforeSteps.last
            let nextStep = (currentBeforeIndex + 1) < beforeSteps.count ? beforeSteps[currentBeforeIndex + 1] : nil
            let isReady = step?.kind == .readyToRide
            let dueNow = (step?.targetDate ?? .distantFuture) <= Date()
            let distSummary = Self.formatPlannedDistance(liveTotalKm)
            let destLabel = (currentTrip?.route.destination ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let finalNextPreview: String
            if !destLabel.isEmpty {
                finalNextPreview = "\(distSummary) · \(destLabel)"
            } else {
                finalNextPreview = isFr ? "Suivi GPS en direct" : "Live GPS ride"
            }
            let beforePromptTitle = step?.badgeTitle ?? (isFr ? "Prépa" : "Prep")
            let beforeCompact = dueNow
                ? (isFr ? "GO · \(step?.compactLabel ?? "Prépa")" : "NOW · \(step?.compactLabel ?? "Prep")")
                : (step?.compactLabel ?? (isFr ? "Prépa" : "Prep"))
            return CadenceRideActivityAttributes.ContentState(
                phase: .before,
                cueKind: step?.kind ?? .prep,
                cueBadgeTitle: step?.badgeTitle ?? (isFr ? "Prépa" : "Prep"),
                compactLeadingLabel: beforeCompact,
                cueHeadline: step?.headline ?? (isFr ? "Prêt à rouler ?" : "Ready to ride?"),
                promptTitle: beforePromptTitle,
                nextPreviewLabel: nextStep.map { "\($0.badgeTitle) · \($0.timeHHMM)" } ?? finalNextPreview,
                statusPillText: dueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "AVANT" : "PRE-RIDE"),
                targetDate: step?.targetDate,
                compactCountdownFallback: step?.timeHHMM,
                confirmation: activeConfirmation,
                isDueNow: dueNow,
                isActionPrompt: dueNow,
                isPaused: false,
                distanceDisplay: distSummary,
                routeProgress: 0.0,
                beforeDots: beforeDots,
                duringDots: duringDots,
                afterDots: afterDots,
                hasBeforePhase: !beforeDots.isEmpty,
                hasAfterPhase: !afterDots.isEmpty,
                leftAction: .delayTenMin,
                secondaryButtonTitle: isReady ? (isFr ? "Pas encore" : "Not yet") : (isFr ? "Passer" : "Skip"),
                primaryButtonTitle: isReady ? (isFr ? "Partir" : "Start") : (isFr ? "Fait" : "Done"),
                langRaw: currentLang.rawValue
            )

        case .during:
            let cueKind = resolveDuringCueKind()
            let progress = min(1.0, max(0.0, liveProgressKm / max(0.1, liveTotalKm)))
            let distText = String(format: "%.1f km", liveProgressKm)
            let leftAction: RideActivityLeftAction = liveIsPaused ? .resume : .pause

            let badgeTitle: String
            let compactLabel: String
            let headline: String
            let promptTitle: String
            let nextPreview: String
            let statusPill: String?
            let targetDate: Date?
            let pausedText: String?
            var compactFallback: String? = nil
            let isDueNow: Bool
            let isActionPrompt: Bool

            switch cueKind {
            case .offRoute:
                badgeTitle = isFr ? "Hors trace" : "Off route"
                compactLabel = isFr ? "Hors trace" : "Off route"
                headline = isFr
                    ? "À \(Int(liveOffRouteMeters.rounded())) m du tracé"
                    : "\(Int(liveOffRouteMeters.rounded())) m from route"
                promptTitle = isFr ? "Hors trace" : "Off route"
                nextPreview = isFr ? "Rejoins la trace" : "Rejoin planned line"
                statusPill = isFr ? "ALERTE" : "ALERT"
                targetDate = nil
                pausedText = nil
                isDueNow = true
                isActionPrompt = true

            case .waterStop:
                if let water = activePinnedWaterStop() {
                    badgeTitle = isFr ? "Eau" : "Water"
                    compactLabel = String(format: "%@ %.1fk", isFr ? "Eau" : "Water", water.distanceAheadKm)
                    headline = water.amenity.name
                    promptTitle = water.amenity.name
                    nextPreview = "ETA \(water.etaHHMM)"
                    statusPill = water.distanceAheadKm <= 0.8
                        ? (isFr ? "MAINT." : "NOW")
                        : String(format: "%.1f km", water.distanceAheadKm)
                    targetDate = nil
                    pausedText = nil
                    compactFallback = water.etaHHMM
                    isDueNow = water.distanceAheadKm <= 0.8
                    isActionPrompt = water.distanceAheadKm <= 0.8
                } else if let planned = activePlannedMidRideStop(matching: .waterStop) {
                    let ahead = max(0.0, planned.routeKm - liveProgressKm)
                    badgeTitle = planned.badgeTitle
                    compactLabel = String(format: "%@ %.1fk", planned.compactLabel, ahead)
                    headline = planned.headline
                    promptTitle = planned.headline
                    nextPreview = planned.timeHHMM
                    statusPill = ahead <= 0.8
                        ? (isFr ? "MAINT." : "NOW")
                        : String(format: "%.1f km", ahead)
                    targetDate = nil
                    pausedText = nil
                    compactFallback = planned.timeHHMM
                    isDueNow = ahead <= 0.8
                    isActionPrompt = ahead <= 0.8
                } else {
                    badgeTitle = isFr ? "Eau" : "Water"
                    compactLabel = isFr ? "Eau" : "Water"
                    headline = hydrationCueHeadline
                    promptTitle = isFr ? "Point d’eau" : "Water stop"
                    nextPreview = isFr ? "Point d’eau proche" : "Water stop ahead"
                    statusPill = isFr ? "PROCHE" : "AHEAD"
                    targetDate = nil
                    pausedText = nil
                    isDueNow = false
                    isActionPrompt = false
                }

            case .bakeryStop:
                if let food = activePinnedFoodStop() {
                    badgeTitle = isFr ? "Boulangerie" : "Bakery"
                    compactLabel = String(format: "%.1f km", food.distanceAheadKm)
                    headline = food.amenity.name
                    promptTitle = food.amenity.name
                    nextPreview = food.openingDetail ?? "ETA \(food.etaHHMM)"
                    statusPill = food.distanceAheadKm <= 0.8
                        ? (isFr ? "MAINT." : "NOW")
                        : (food.openingStatus == .closingSoon ? (isFr ? "FERME TÔT" : "CLOSING") : (isFr ? "OUVERT" : "OPEN"))
                    targetDate = nil
                    pausedText = nil
                    compactFallback = food.etaHHMM
                    isDueNow = food.distanceAheadKm <= 0.8
                    isActionPrompt = food.distanceAheadKm <= 0.8
                } else if let planned = activePlannedMidRideStop(matching: .bakeryStop) {
                    let ahead = max(0.0, planned.routeKm - liveProgressKm)
                    badgeTitle = planned.badgeTitle
                    compactLabel = String(format: "%@ %.1fk", planned.compactLabel, ahead)
                    headline = planned.headline
                    promptTitle = planned.headline
                    nextPreview = planned.timeHHMM
                    statusPill = ahead <= 0.8
                        ? (isFr ? "MAINT." : "NOW")
                        : String(format: "%.1f km", ahead)
                    targetDate = nil
                    pausedText = nil
                    compactFallback = planned.timeHHMM
                    isDueNow = ahead <= 0.8
                    isActionPrompt = ahead <= 0.8
                } else {
                    badgeTitle = isFr ? "Arrêt" : "Stop"
                    compactLabel = isFr ? "Arrêt" : "Stop"
                    headline = isFr ? "Arrêt prévu" : "Planned stop"
                    promptTitle = isFr ? "Arrêt prévu" : "Planned stop"
                    nextPreview = isFr ? "Sur ta trace" : "Along your route"
                    statusPill = isFr ? "PROCHE" : "AHEAD"
                    targetDate = nil
                    pausedText = nil
                    isDueNow = false
                    isActionPrompt = false
                }

            case .climb:
                let climb = liveUpcoming.nextClimb!
                badgeTitle = isFr ? "Montée" : "Climb"
                compactLabel = climb.climb.name
                headline = climb.climb.name
                promptTitle = climb.climb.name
                nextPreview = String(format: "+%d m · %.1f%%", climb.climb.elevationGainM, climb.climb.avgGradePct)
                let climbDist = climb.isCurrentlyClimbing ? climb.distanceToSummitKm : climb.distanceToStartKm
                statusPill = String(format: "%.1f km", climbDist)
                targetDate = nil
                pausedText = nil
                compactFallback = String(format: "%.1f km", climbDist)
                isDueNow = climb.isCurrentlyClimbing
                isActionPrompt = false

            case .fuel:
                badgeTitle = isFr ? "Ravito" : "Fuel"
                let baseFood = fuelLabels.isEmpty
                    ? (isFr ? "1 ravito" : "1 fuel")
                    : fuelLabels[fuelLabelIndex % fuelLabels.count]
                headline = consecutiveSkippedFuelCount >= 2 ? "\(baseFood) (+extra)" : baseFood
                promptTitle = baseFood
                if let sipDueAt = liveSipDueAt {
                    let sipSec = liveIsPaused ? liveSipRemainingWhenPaused : max(0, Int(ceil(sipDueAt.timeIntervalSinceNow)))
                    let sipMin = max(1, sipSec / 60)
                    nextPreview = isFr ? "Hydratation dans \(sipMin) min" : "Hydration in \(sipMin) min"
                } else if fuelLabels.count > 1 {
                    let nextFood = fuelLabels[(fuelLabelIndex + 1) % fuelLabels.count]
                    nextPreview = nextFood
                } else {
                    nextPreview = isFr ? "Hydratation manuelle" : "Manual hydration"
                }
                let eatSec = liveIsPaused
                    ? liveEatRemainingWhenPaused
                    : (liveEatDueAt.map { Int(ceil($0.timeIntervalSinceNow)) } ?? 0)
                isDueNow = !liveIsPaused && liveEatDueAt != nil && eatSec <= 0
                isActionPrompt = isDueNow
                compactLabel = isDueNow
                    ? (isFr ? "GO · Ravito" : "NOW · Fuel")
                    : (isFr ? "Suiv : Ravito" : "Next : Fuel")
                statusPill = liveIsPaused
                    ? (isFr ? "PAUSE" : "PAUSED")
                    : (isDueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "À VENIR" : "UP NEXT"))
                targetDate = liveIsPaused ? nil : (isDueNow ? nil : liveEatDueAt)
                pausedText = liveIsPaused ? Self.formatMS(max(0, liveEatRemainingWhenPaused)) : nil

            default:
                badgeTitle = isFr ? "Eau" : "Hydration"
                headline = hydrationCueHeadline
                promptTitle = isFr ? "1 gorgée" : "1 sip"
                if requiresOnBikeFuel, let eatDueAt = liveEatDueAt {
                    let eatSec = liveIsPaused ? liveEatRemainingWhenPaused : max(0, Int(ceil(eatDueAt.timeIntervalSinceNow)))
                    let eatMin = max(1, eatSec / 60)
                    nextPreview = isFr ? "Ravito dans \(eatMin) min" : "Fuel in \(eatMin) min"
                } else if let nextStop = plannedMidRideStops.first(where: { $0.routeKm > liveProgressKm }) {
                    nextPreview = "\(nextStop.badgeTitle) · \(nextStop.timeHHMM)"
                } else if let climb = liveUpcoming.nextClimb {
                    nextPreview = climb.climb.name
                } else {
                    nextPreview = isFr ? "Hydratation seule" : "Water-only ride"
                }

                if let sipDueAt = liveSipDueAt {
                    let sipSec = liveIsPaused ? liveSipRemainingWhenPaused : Int(ceil(sipDueAt.timeIntervalSinceNow))
                    isDueNow = !liveIsPaused && sipSec <= 0
                    isActionPrompt = isDueNow
                    compactLabel = isDueNow
                        ? (isFr ? "GO · Eau" : "NOW · Sip")
                        : (isFr ? "Suiv : Eau" : "Next : Sip")
                    statusPill = liveIsPaused
                        ? (isFr ? "PAUSE" : "PAUSED")
                        : (isDueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "À VENIR" : "UP NEXT"))
                    targetDate = liveIsPaused ? nil : (isDueNow ? nil : sipDueAt)
                    pausedText = liveIsPaused ? Self.formatMS(max(0, liveSipRemainingWhenPaused)) : nil
                } else {
                    isDueNow = false
                    isActionPrompt = false
                    compactLabel = isFr ? "En route" : "On route"
                    statusPill = liveIsPaused
                        ? (isFr ? "PAUSE" : "PAUSED")
                        : (isFr ? "MANUEL" : "MANUAL")
                    targetDate = nil
                    pausedText = nil
                    compactFallback = Self.formatPlannedDistance(max(0.0, liveTotalKm - liveProgressKm))
                }
            }

            // Keep the active milestone dot icon synced to the actual current cue (e.g. droplet for Hydration, flame for Fuel)
            let syncedDuringDots = duringDots.map { dot -> RideActivityMilestoneDot in
                if dot.state == .active {
                    return RideActivityMilestoneDot(id: dot.id, kind: cueKind, state: .active)
                }
                return dot
            }

            return CadenceRideActivityAttributes.ContentState(
                phase: .during,
                cueKind: cueKind,
                cueBadgeTitle: badgeTitle,
                compactLeadingLabel: compactLabel,
                cueHeadline: headline,
                promptTitle: promptTitle,
                nextPreviewLabel: nextPreview,
                statusPillText: statusPill,
                targetDate: targetDate,
                pausedCountdownText: pausedText,
                compactCountdownFallback: compactFallback,
                confirmation: activeConfirmation,
                isDueNow: isDueNow,
                isActionPrompt: isActionPrompt,
                isPaused: liveIsPaused,
                distanceDisplay: distText,
                routeProgress: progress,
                beforeDots: beforeDots,
                duringDots: syncedDuringDots,
                afterDots: afterDots,
                hasBeforePhase: !beforeDots.isEmpty,
                hasAfterPhase: !afterDots.isEmpty,
                leftAction: leftAction,
                secondaryButtonTitle: cueKind == .offRoute
                    ? (isFr ? "Ignorer" : "Ignore")
                    : (isFr ? "Passé" : "Skipped"),
                primaryButtonTitle: cueKind == .offRoute
                    ? (isFr ? "Trajet libre" : "Free ride")
                    : (isFr ? "Pris" : "Taken"),
                langRaw: currentLang.rawValue
            )

        case .after:
            let step = currentAfterIndex < afterSteps.count ? afterSteps[currentAfterIndex] : afterSteps.last
            let nextStep = (currentAfterIndex + 1) < afterSteps.count ? afterSteps[currentAfterIndex + 1] : nil
            let afterDueNow: Bool = {
                guard let target = step?.targetDate else { return true }
                return target <= Date()
            }()
            let afterPromptTitle = step?.badgeTitle ?? (isFr ? "Récup" : "Recovery")
            return CadenceRideActivityAttributes.ContentState(
                phase: .after,
                cueKind: step?.kind ?? .recovery,
                cueBadgeTitle: step?.badgeTitle ?? (isFr ? "Récup" : "Recovery"),
                compactLeadingLabel: afterDueNow
                    ? (isFr ? "GO · \(step?.compactLabel ?? "Récup")" : "NOW · \(step?.compactLabel ?? "After")")
                    : (step?.compactLabel ?? (isFr ? "Récup" : "After")),
                cueHeadline: step?.headline ?? (isFr ? "Récupération terminée" : "Recovery complete"),
                promptTitle: afterPromptTitle,
                nextPreviewLabel: nextStep.map { "\($0.badgeTitle) · \($0.timeHHMM)" }
                    ?? (isFr ? "Fin de journée" : "All set for today"),
                statusPillText: afterDueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "APRÈS" : "AFTER"),
                targetDate: step?.targetDate,
                compactCountdownFallback: step?.timeHHMM,
                confirmation: activeConfirmation,
                isDueNow: afterDueNow,
                isActionPrompt: afterDueNow,
                isPaused: false,
                distanceDisplay: String(format: "%.1f km", liveTotalKm),
                routeProgress: 1.0,
                beforeDots: beforeDots,
                duringDots: duringDots,
                afterDots: afterDots,
                hasBeforePhase: !beforeDots.isEmpty,
                hasAfterPhase: !afterDots.isEmpty,
                leftAction: .dismiss,
                secondaryButtonTitle: isFr ? "Passer" : "Skip",
                primaryButtonTitle: isFr ? "Fait" : "Done",
                langRaw: currentLang.rawValue
            )
        }
    }

    // MARK: - Helpers

    private static func mapCueKind(_ category: LiveActivityCueCategory) -> RideActivityCueKind {
        switch category {
        case .wakeUp: return .wakeUp
        case .breakfast: return .breakfast
        case .prep: return .prep
        case .readyToRide: return .readyToRide
        case .fuel: return .fuel
        case .hydration: return .hydration
        case .waterStop: return .waterStop
        case .bakeryStop: return .bakeryStop
        case .climb: return .climb
        case .offRoute: return .offRoute
        case .shower: return .shower
        case .recovery: return .recovery
        case .hotel: return .hotel
        case .complete: return .complete
        }
    }

    private static func mapCueCategory(_ kind: RideActivityCueKind) -> LiveActivityCueCategory {
        switch kind {
        case .wakeUp: return .wakeUp
        case .breakfast: return .breakfast
        case .prep: return .prep
        case .readyToRide: return .readyToRide
        case .fuel: return .fuel
        case .hydration: return .hydration
        case .waterStop: return .waterStop
        case .bakeryStop: return .bakeryStop
        case .climb: return .climb
        case .offRoute: return .offRoute
        case .shower: return .shower
        case .recovery: return .recovery
        case .hotel: return .hotel
        case .complete: return .complete
        }
    }

    private static func formatPlannedDistance(_ km: Double) -> String {
        if km >= 10 {
            return "\(Int(km.rounded())) km"
        }
        return String(format: "%.1f km", km)
    }

    public static func makeRouteSilhouette(from coordinates: [LatLon], maxPoints: Int = 32) -> [RouteSilhouettePoint] {
        guard coordinates.count >= 2 else {
            return [
                RouteSilhouettePoint(x: 0.0, y: 0.35),
                RouteSilhouettePoint(x: 0.25, y: 0.72),
                RouteSilhouettePoint(x: 0.55, y: 0.25),
                RouteSilhouettePoint(x: 0.80, y: 0.82),
                RouteSilhouettePoint(x: 1.0, y: 0.45)
            ]
        }

        let step = max(1, coordinates.count / maxPoints)
        var sampled: [LatLon] = []
        for idx in stride(from: 0, to: coordinates.count, by: step) {
            sampled.append(coordinates[idx])
        }
        if let last = coordinates.last, sampled.last != last {
            sampled.append(last)
        }

        let minLat = sampled.map(\.lat).min() ?? 0
        let maxLat = sampled.map(\.lat).max() ?? 1
        let minLon = sampled.map(\.lon).min() ?? 0
        let maxLon = sampled.map(\.lon).max() ?? 1

        let latSpan = max(0.0001, maxLat - minLat)
        let lonSpan = max(0.0001, maxLon - minLon)

        return sampled.map { pt in
            RouteSilhouettePoint(
                x: (pt.lon - minLon) / lonSpan,
                y: (pt.lat - minLat) / latSpan
            )
        }
    }

    private static func formatMS(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    private static func todayISOString() -> String {
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.dateFormat = "yyyy-MM-dd"
        return fmt.string(from: Date())
    }

    private static func parseDateTime(dateStr: String?, timeHHMM: String) -> Date? {
        let baseDateStr = dateStr ?? todayISOString()
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.dateFormat = "yyyy-MM-dd HH:mm"
        return fmt.date(from: "\(baseDateStr) \(timeHHMM)")
    }

    /// Parses a pre-ride step clock time, stepping back one calendar day if a late-night
    /// prep step (e.g. 23:30) precedes an after-midnight rollout (e.g. 00:30).
    private static func parseStepDateTime(
        dateStr: String?,
        timeHHMM: String,
        referenceDepartureHHMM: String
    ) -> Date? {
        guard let parsed = parseDateTime(dateStr: dateStr, timeHHMM: timeHHMM) else { return nil }
        let stepMin = TimelineEngine.parseHHMM(timeHHMM)
        let depMin = TimelineEngine.parseHHMM(referenceDepartureHHMM)
        if stepMin > depMin && (stepMin - depMin) >= 720 {
            return Calendar.current.date(byAdding: .day, value: -1, to: parsed)
        }
        return parsed
    }
}

extension LiveTimelineCoordinator: UNUserNotificationCenterDelegate {
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if let action = userInfo["action"] as? String,
           action == "startLiveTimeline",
           let tripId = userInfo["tripId"] as? String {
            Task { @MainActor [weak self] in
                self?.onRequestStartFromNotification?(tripId)
            }
        }
        completionHandler()
    }
}
