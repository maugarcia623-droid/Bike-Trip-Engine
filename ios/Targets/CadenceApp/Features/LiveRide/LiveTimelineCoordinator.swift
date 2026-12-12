import Foundation
import ActivityKit
import UserNotifications
import SwiftUI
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
    var state: RideActivityDotState
}

@Observable
@MainActor
public final class LiveTimelineCoordinator: NSObject {
    private static let autoLaunchDefaultsKey = "cadence.autoLaunchLiveActivities"
    private static let hydrationCadenceDefaultsKey = "cadence.hydrationCadence"
    private static let morningNotificationId = "cadence.morning.liveactivity"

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
    public var onRequestTogglePause: (() -> Void)?
    public var onRequestLogSnack: (() -> Void)?
    public var onRequestLogSip: (() -> Void)?
    public var onRequestSkipSnack: ((Int?) -> Void)?
    public var onRequestSkipSip: (() -> Void)?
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
    private var consecutiveSkippedFuelCount: Int = 0
    private var isOffRouteAlerted: Bool = false
    private var lastAlertedCueSignature: String?
    private var lastAlertedStopId: String?
    private var lastWasDueNow: Bool = false

    private var countdownMonitorTask: Task<Void, Never>?
    private var confirmationClearTask: Task<Void, Never>?
    private var currentActivityId: String?

    // Track last known live session metrics (wall-clock deadlines!)
    private var liveProgressKm: Double = 0
    private var liveTotalKm: Double = 1
    private var liveIsPaused: Bool = false
    private var liveEatIntervalSec: Int = 1800
    private var liveSipIntervalSec: Int? = 1500
    private var liveEatDueAt: Date = Date().addingTimeInterval(1800)
    private var liveSipDueAt: Date? = Date().addingTimeInterval(1500)
    private var liveEatRemainingWhenPaused: Int = 1800
    private var liveSipRemainingWhenPaused: Int = 1500
    private var liveUpcoming: LiveUpcomingSnapshot = .empty
    private var liveIsOffRoute: Bool = false
    private var liveOffRouteMeters: Double = 0

    // Confirmation banner & ActivityKit throttle state
    private var activeConfirmation: RideActivityConfirmation?
    private var lastIntentActionAt: Date?
    private var lastPushedState: CadenceRideActivityAttributes.ContentState?
    private var lastPushedProgressKm: Double = -1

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
                guard let depDate = Self.parseDateTime(dateStr: trip.departureDate, timeHHMM: trip.departureTime ?? "08:00"),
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
        let activeStageDate: String? = {
            guard let stages = trip.stages, !stages.isEmpty else { return trip.departureDate }
            let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
            return stages[idx].departureDate.isEmpty ? trip.departureDate : stages[idx].departureDate
        }()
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

        guard let wakeDate = Self.parseDateTime(dateStr: trip.departureDate, timeHHMM: timeline.wakeUpTime),
              wakeDate > now else { return }

        let content = UNMutableNotificationContent()
        content.title = lang == .fr
            ? "Jour de sortie — \(trip.name)"
            : "Ride day — \(trip.name)"
        content.body = lang == .fr
            ? "Appuie pour lancer ta timeline en direct (eau, petit-déj et compte à rebours)."
            : "Tap to launch your live Cadence timeline (water, breakfast & rollout)."
        content.sound = .default
        content.userInfo = [
            "tripId": trip.id,
            "action": "startLiveTimeline"
        ]

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: wakeDate)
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
        guard let trip = trips.first(where: { $0.departureDate == todayStr }) else { return }

        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let activeStageDate: String? = {
            guard let stages = trip.stages, !stages.isEmpty else { return trip.departureDate }
            let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
            return stages[idx].departureDate.isEmpty ? trip.departureDate : stages[idx].departureDate
        }()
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

        guard let wakeDate = Self.parseDateTime(dateStr: trip.departureDate, timeHHMM: timeline.wakeUpTime),
              let depDate = Self.parseDateTime(dateStr: trip.departureDate, timeHHMM: timeline.hardDepartureTime) else { return }

        let now = Date()
        // Auto-arm if we are between 2 hours before wake-up and 30 minutes past rollout
        guard now >= wakeDate.addingTimeInterval(-7200),
              now <= depDate.addingTimeInterval(1800) else { return }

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
        let eatSec = (carbsPerHr >= 70 ? 25 : 30) * 60
        let sipSec = HydrationReminderCadence.resolvedIntervalSeconds(
            cadence: hydrationCadence,
            temperatureC: trip.weather.temperatureC
        )
        liveEatIntervalSec = eatSec
        liveSipIntervalSec = sipSec
        let now = Date()
        liveEatDueAt = now.addingTimeInterval(TimeInterval(eatSec))
        liveEatRemainingWhenPaused = eatSec
        if let sipSec {
            let staggeredSipSec = abs(sipSec - eatSec) < 240 ? max(600, sipSec - 300) : sipSec
            liveSipDueAt = now.addingTimeInterval(TimeInterval(staggeredSipSec))
            liveSipRemainingWhenPaused = staggeredSipSec
        } else {
            liveSipDueAt = nil
            liveSipRemainingWhenPaused = 0
        }
        liveIsOffRoute = false
        consecutiveSkippedFuelCount = 0
        lastWasDueNow = false
        lastAlertedCueSignature = nil
        lastAlertedStopId = nil
        activeConfirmation = nil
        confirmationClearTask?.cancel()
        confirmationClearTask = nil
        lastPushedState = nil
        lastPushedProgressKm = -1

        buildPhaseQueues(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutritionPhases,
            lang: lang
        )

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

        launchOrReplaceActivity(for: trip, state: buildContentState(), alert: nil)
        startCountdownMonitor()
    }

    public func syncFromLiveSession(_ session: LiveRideSessionManager) {
        guard activeTripId == session.trip.id, activePhase == .during else { return }

        liveProgressKm = session.progressKm
        liveTotalKm = max(0.1, session.trip.route.distanceKm)
        liveIsPaused = session.isPaused
        liveEatIntervalSec = session.eatIntervalSeconds
        liveSipIntervalSec = session.sipIntervalSeconds
        liveEatDueAt = session.eatDueAt
        liveSipDueAt = session.sipDueAt
        liveEatRemainingWhenPaused = max(0, session.eatCountdownSeconds)
        liveSipRemainingWhenPaused = max(0, session.sipCountdownSeconds)
        liveUpcoming = session.upcoming
        liveIsOffRoute = session.isFreeRideMode ? false : session.isOffRoute
        liveOffRouteMeters = session.isFreeRideMode ? 0 : session.distanceFromRouteM
        if !liveIsOffRoute && lastAlertedCueSignature == "\(RideActivityPhase.during.rawValue)-offRoute" {
            lastAlertedCueSignature = nil
        }

        if session.isFinished {
            transitionToAfterRide()
            return
        }

        // Don't overwrite the 2.4s visual confirmation banner mid-flash
        guard activeConfirmation == nil else { return }

        let state = buildContentState()
        guard shouldPushActivityUpdate(newState: state, currentProgressKm: session.progressKm) else { return }

        let alert = evaluateAttentionPulse(for: state)
        lastPushedState = state
        lastPushedProgressKm = session.progressKm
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
            || prev.statusPillText != newState.statusPillText
            || prev.isDueNow != newState.isDueNow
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

        activePhase = .after
        currentAfterIndex = 0
        afterSteps[0].state = .active

        let state = buildContentState()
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
        confirmationClearTask?.cancel()
        confirmationClearTask = nil
        activeConfirmation = nil
        lastPushedState = nil
        activeTripId = nil
        activePhase = nil
        currentActivityId = nil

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
        guard let phase = activePhase else { return }

        // Debounce accidental winter-glove double-taps on Taken / Skipped
        if action == .primary || action == .secondary {
            if activeConfirmation != nil {
                return
            }
            if let last = lastIntentActionAt, Date().timeIntervalSince(last) < 1.5 {
                return
            }
            lastIntentActionAt = Date()
        }

        switch phase {
        case .before:
            await handleBeforeAction(action)
        case .during:
            await handleDuringAction(action)
        case .after:
            await handleAfterAction(action)
        }
    }

    private func showConfirmation(title: String, cueKind: RideActivityCueKind, isSkipped: Bool) {
        confirmationClearTask?.cancel()
        if isSkipped {
            CadenceHaptics.impact(.light)
        } else {
            CadenceHaptics.success()
        }
        activeConfirmation = RideActivityConfirmation(title: title, cueKind: cueKind, isSkipped: isSkipped)
        let confirmedState = buildContentState()
        lastPushedState = confirmedState

        Task {
            await updateCurrentActivity(state: confirmedState, alert: nil)
        }

        confirmationClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self else { return }
                self.activeConfirmation = nil
                let nextState = self.buildContentState()
                self.lastPushedState = nextState
                Task {
                    await self.updateCurrentActivity(state: nextState, alert: nil)
                }
            }
        }
    }

    private func handleBeforeAction(_ action: CadenceLiveActivityIntentAction) async {
        guard currentBeforeIndex < beforeSteps.count else { return }
        let current = beforeSteps[currentBeforeIndex]

        switch action {
        case .leftControl:
            // +10m delay on current pre-ride target
            if let existing = current.targetDate {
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
                    state: .active
                )
            }
            await updateCurrentActivity(state: buildContentState(), alert: nil)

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
                    state: .active
                )
                await updateCurrentActivity(state: buildContentState(), alert: nil)
            } else {
                beforeSteps[currentBeforeIndex].state = .skipped
                advanceBeforeStep()
            }

        case .primary:
            beforeSteps[currentBeforeIndex].state = .done
            if current.kind == .readyToRide {
                // Seamless handoff: reset Apple's 8-hour Live Activity clock and start background GPS quietly!
                promoteToDuringRideFreshActivity()
            } else {
                advanceBeforeStep()
            }
        }
    }

    private func advanceBeforeStep() {
        currentBeforeIndex += 1
        if currentBeforeIndex < beforeSteps.count {
            beforeSteps[currentBeforeIndex].state = .active
            Task {
                await updateCurrentActivity(state: buildContentState(), alert: nil)
            }
        } else {
            promoteToDuringRideFreshActivity()
        }
    }

    private func promoteToDuringRideFreshActivity() {
        guard let trip = currentTrip else { return }

        for i in beforeSteps.indices where beforeSteps[i].state != .skipped {
            beforeSteps[i].state = .done
        }

        activePhase = .during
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

        // End Before-Ride Activity and start a fresh During-Ride Activity to reset the 8-hour timer
        launchOrReplaceActivity(for: trip, state: buildContentState(), alert: nil)
    }

    private func handleDuringAction(_ action: CadenceLiveActivityIntentAction) async {
        let isFr = currentLang == .fr
        switch action {
        case .leftControl:
            liveIsPaused.toggle()
            if liveIsPaused {
                liveEatRemainingWhenPaused = max(0, Int(ceil(liveEatDueAt.timeIntervalSinceNow)))
                liveSipRemainingWhenPaused = liveSipDueAt.map { max(0, Int(ceil($0.timeIntervalSinceNow))) } ?? 0
            } else {
                liveEatDueAt = Date().addingTimeInterval(TimeInterval(liveEatRemainingWhenPaused))
                if liveSipIntervalSec != nil {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(liveSipRemainingWhenPaused))
                }
            }
            onRequestTogglePause?()
            let state = buildContentState()
            lastPushedState = state
            await updateCurrentActivity(state: state, alert: nil)

        case .secondary:
            // Calm adaptive skip: advance immediately without incrementing logged counts!
            let activeCue = resolveDuringCueKind()
            if activeCue == .fuel {
                consecutiveSkippedFuelCount += 1
                fuelLabelIndex += 1
                let nextEatSec = consecutiveSkippedFuelCount >= 2 ? max(600, liveEatIntervalSec - 300) : liveEatIntervalSec
                liveEatDueAt = Date().addingTimeInterval(TimeInterval(nextEatSec))
                liveEatRemainingWhenPaused = nextEatSec
                onRequestSkipSnack?(nextEatSec)
            } else if activeCue == .hydration {
                if let sipSec = liveSipIntervalSec {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(sipSec))
                    liveSipRemainingWhenPaused = sipSec
                }
                onRequestSkipSip?()
            } else if activeCue == .waterStop || activeCue == .bakeryStop {
                lastAlertedStopId = liveUpcoming.nextWater?.amenity.id ?? liveUpcoming.nextFood?.amenity.id
            } else if activeCue == .offRoute {
                liveIsOffRoute = false
                liveOffRouteMeters = 0
                onRequestIgnoreOffRoute?()
                let state = buildContentState()
                lastPushedState = state
                await updateCurrentActivity(state: state, alert: nil)
                return
            }
            markDuringDot(state: .skipped)
            showConfirmation(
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
                onRequestLogSnack?()
                liveEatDueAt = Date().addingTimeInterval(TimeInterval(liveEatIntervalSec))
                liveEatRemainingWhenPaused = liveEatIntervalSec
                confirmTitle = isFr ? "1 ravito\npris" : "1 fuel\ntaken"
            case .hydration:
                onRequestLogSip?()
                if let sipSec = liveSipIntervalSec {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(sipSec))
                    liveSipRemainingWhenPaused = sipSec
                }
                confirmTitle = isFr ? "1 gorgée\nprise" : "1 sip\ntaken"
            case .waterStop:
                onRequestLogSip?()
                if let sipSec = liveSipIntervalSec {
                    liveSipDueAt = Date().addingTimeInterval(TimeInterval(sipSec))
                    liveSipRemainingWhenPaused = sipSec
                }
                lastAlertedStopId = liveUpcoming.nextWater?.amenity.id
                confirmTitle = isFr ? "Bidon\nrempli" : "Water\ntaken"
            case .bakeryStop:
                onRequestLogSnack?()
                liveEatDueAt = Date().addingTimeInterval(TimeInterval(liveEatIntervalSec))
                liveEatRemainingWhenPaused = liveEatIntervalSec
                lastAlertedStopId = liveUpcoming.nextFood?.amenity.id
                confirmTitle = isFr ? "Arrêt\nvalidé" : "Stop\nlogged"
            case .offRoute:
                liveIsOffRoute = false
                liveOffRouteMeters = 0
                onRequestIgnoreOffRoute?()
                let state = buildContentState()
                lastPushedState = state
                await updateCurrentActivity(state: state, alert: nil)
                return
            default:
                confirmTitle = isFr ? "Étape\nvalidée" : "Step\nlogged"
            }
            markDuringDot(state: .done)
            showConfirmation(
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

        switch action {
        case .leftControl:
            endActivity(immediately: true)
        case .secondary:
            afterSteps[currentAfterIndex].state = .skipped
            advanceAfterStep()
        case .primary:
            afterSteps[currentAfterIndex].state = .done
            advanceAfterStep()
        }
    }

    private func advanceAfterStep() {
        currentAfterIndex += 1
        if currentAfterIndex < afterSteps.count {
            afterSteps[currentAfterIndex].state = .active
            Task {
                await updateCurrentActivity(state: buildContentState(), alert: nil)
            }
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
            // Sliding window: shift completed dots left and append the next upcoming fuel/hydration dot
            let nextKind: RideActivityCueKind = (duringDots.last?.kind == .fuel && liveSipDueAt != nil) ? .hydration : .fuel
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
        areActivitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        guard areActivitiesEnabled else { return }

        let attributes = CadenceRideActivityAttributes(
            tripId: trip.id,
            tripName: trip.name,
            totalDistanceKm: max(0.1, trip.route.distanceKm),
            routeSilhouette: Self.makeRouteSilhouette(from: trip.route.coordinates ?? [])
        )
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
        let alertTitle = alert.map { _ in state.cueBadgeTitle }
        let alertBody = alert.map { _ in state.cueHeadline }

        Task {
            if let newId = await Self.performLaunchActivity(
                attributes: attributes,
                content: content,
                alertTitle: alertTitle,
                alertBody: alertBody
            ) {
                self.currentActivityId = newId
            }
        }
    }

    private func updateCurrentActivity(
        state: CadenceRideActivityAttributes.ContentState,
        alert: AlertConfiguration?
    ) async {
        let activityId = currentActivityId
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))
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
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.checkCountdownDueTransition()
                }
            }
        }
    }

    private func checkCountdownDueTransition() {
        guard activePhase != nil else { return }
        let state = buildContentState()
        if state.isDueNow && !lastWasDueNow {
            lastWasDueNow = true
            let alert = evaluateAttentionPulse(for: state)
            Task {
                await updateCurrentActivity(state: state, alert: alert)
            }
        } else if !state.isDueNow {
            lastWasDueNow = false
        }
    }

    private func evaluateAttentionPulse(for state: CadenceRideActivityAttributes.ContentState) -> AlertConfiguration? {
        // Off-route distance changes every meter; key only on the off-route state itself so it pulses at most once.
        let signature: String
        if state.cueKind == .offRoute {
            signature = "\(state.phase.rawValue)-offRoute"
        } else {
            signature = "\(state.phase.rawValue)-\(state.cueKind.rawValue)-\(state.cueHeadline)-\(state.isDueNow)"
        }
        let shouldPulse = state.isDueNow || state.cueKind == .offRoute || state.cueKind == .waterStop || state.cueKind == .bakeryStop
        guard shouldPulse, signature != lastAlertedCueSignature else { return nil }
        lastAlertedCueSignature = signature
        return AlertConfiguration(
            title: LocalizedStringResource(stringLiteral: state.cueBadgeTitle),
            body: LocalizedStringResource(stringLiteral: state.cueHeadline),
            sound: .default
        )
    }

    // MARK: - Queue Builders & ContentState Assembly

    private func buildPhaseQueues(
        trip: TripProfile,
        timeline: ReverseTimelineCalculation,
        nutritionPhases: [NutritionPhase],
        lang: CadenceLang
    ) {
        let isFr = lang == .fr
        let today = trip.departureDate

        let preMealName = nutritionPhases.first?.items.first?.name
        let breakfastHeadline = preMealName ?? (isFr ? "Petit-déjeuner" : "Pre-ride breakfast")

        var before: [TimelineQueueStep] = []
        let wakeDate = Self.parseDateTime(dateStr: today, timeHHMM: timeline.wakeUpTime)
        let mealDate = Self.parseDateTime(dateStr: today, timeHHMM: timeline.preRideMealTime)
        let depDate = Self.parseDateTime(dateStr: today, timeHHMM: timeline.hardDepartureTime)

        before.append(TimelineQueueStep(
            id: "b-wake",
            kind: .wakeUp,
            badgeTitle: isFr ? "Réveil" : "Wake up",
            compactLabel: isFr ? "Réveil" : "Wake up",
            headline: isFr ? "Grand verre d'eau" : "Wake up + large glass of water",
            targetDate: wakeDate,
            timeHHMM: timeline.wakeUpTime,
            state: .active
        ))
        before.append(TimelineQueueStep(
            id: "b-meal",
            kind: .breakfast,
            badgeTitle: isFr ? "Repas" : "Breakfast",
            compactLabel: isFr ? "Repas" : "Breakfast",
            headline: breakfastHeadline,
            targetDate: mealDate,
            timeHHMM: timeline.preRideMealTime,
            state: .upcoming
        ))
        before.append(TimelineQueueStep(
            id: "b-prep",
            kind: .prep,
            badgeTitle: isFr ? "Prépa" : "Kit check",
            compactLabel: isFr ? "Prépa" : "Kit check",
            headline: isFr ? "Bidons, pression & feux" : "Bottles, tyres & lights",
            targetDate: depDate?.addingTimeInterval(-600),
            timeHHMM: timeline.hardDepartureTime,
            state: .upcoming
        ))
        before.append(TimelineQueueStep(
            id: "b-ready",
            kind: .readyToRide,
            badgeTitle: isFr ? "Départ" : "Rollout",
            compactLabel: isFr ? "Prêt ?" : "Ready?",
            headline: isFr ? "Prêt à rouler ?" : "Are you ready to ride?",
            targetDate: depDate,
            timeHHMM: timeline.hardDepartureTime,
            state: .upcoming
        ))
        beforeSteps = before
        currentBeforeIndex = 0

        // During dots (5 clear milestones across the ride)
        duringDots = [
            RideActivityMilestoneDot(id: "d-1", kind: .fuel, state: .upcoming),
            RideActivityMilestoneDot(id: "d-2", kind: .hydration, state: .upcoming),
            RideActivityMilestoneDot(id: "d-3", kind: .fuel, state: .upcoming),
            RideActivityMilestoneDot(id: "d-4", kind: .waterStop, state: .upcoming),
            RideActivityMilestoneDot(id: "d-5", kind: .fuel, state: .upcoming)
        ]

        // Real-food labels from NutritionEngine
        let onBikeItems = nutritionPhases.dropFirst().flatMap(\.items).filter { $0.isLiquid != true }
        let extractedLabels = onBikeItems.map { item -> String in
            let qty = item.quantity.trimmingCharacters(in: .whitespacesAndNewlines)
            return qty.isEmpty ? item.name : "\(qty) \(item.name)"
        }
        fuelLabels = extractedLabels.isEmpty
            ? [isFr ? "Apport glucides : 1 gel" : "Carb intake : 1 gel",
               isFr ? "1 banane ou barre" : "1 banana or oat bar"]
            : extractedLabels
        fuelLabelIndex = 0

        // After-Ride steps based on trip archetype
        let isCommute = trip.tag.lowercased().contains("commute")
        let isTour = (trip.stages?.count ?? 1) > 1 || trip.tag.lowercased().contains("tour") || trip.tag.lowercased().contains("bikepack")
        var after: [TimelineQueueStep] = []
        if isCommute {
            after.append(TimelineQueueStep(
                id: "a-shower",
                kind: .shower,
                badgeTitle: isFr ? "Douche" : "Shower",
                compactLabel: isFr ? "Douche" : "Shower",
                headline: isFr ? "Douche & tenue bureau" : "Shower & change at office",
                targetDate: Date().addingTimeInterval(900),
                timeHHMM: timeline.gateArrivalTime,
                state: .upcoming
            ))
            after.append(TimelineQueueStep(
                id: "a-rec",
                kind: .recovery,
                badgeTitle: isFr ? "Récup" : "Recovery",
                compactLabel: isFr ? "Récup" : "Recovery",
                headline: isFr ? "Collation post-sortie" : "Post-ride recovery meal",
                targetDate: nil,
                timeHHMM: timeline.shiftStartTime,
                state: .upcoming
            ))
        } else if isTour {
            after.append(TimelineQueueStep(
                id: "a-rec",
                kind: .recovery,
                badgeTitle: isFr ? "Récup" : "Recovery",
                compactLabel: isFr ? "Récup" : "Recovery",
                headline: isFr ? "Repas récupération" : "Post-ride recovery meal",
                targetDate: Date().addingTimeInterval(1800),
                timeHHMM: timeline.gateArrivalTime,
                state: .upcoming
            ))
            after.append(TimelineQueueStep(
                id: "a-hotel",
                kind: .hotel,
                badgeTitle: isFr ? "Hôtel" : "Check-in",
                compactLabel: isFr ? "Hôtel" : "Hotel",
                headline: isFr ? "Check-in hébergement" : "Hotel / camp check-in",
                targetDate: nil,
                timeHHMM: timeline.gateArrivalTime,
                state: .upcoming
            ))
        } else {
            after.append(TimelineQueueStep(
                id: "a-rec",
                kind: .recovery,
                badgeTitle: isFr ? "Récup" : "Recovery",
                compactLabel: isFr ? "Récup" : "Recovery",
                headline: isFr ? "Boisson & repas récup" : "Recovery drink & meal",
                targetDate: Date().addingTimeInterval(1200),
                timeHHMM: timeline.gateArrivalTime,
                state: .upcoming
            ))
        }
        afterSteps = after
        currentAfterIndex = 0
    }

    private func resolveDuringCueKind() -> RideActivityCueKind {
        if liveIsOffRoute { return .offRoute }
        if let water = liveUpcoming.nextWater, water.isPinned, water.distanceAheadKm <= 2.0 {
            return .waterStop
        }
        if let food = liveUpcoming.nextFood, food.isPinned, food.distanceAheadKm <= 2.0 {
            return .bakeryStop
        }
        if let climb = liveUpcoming.nextClimb, climb.isCurrentlyClimbing || climb.distanceToStartKm <= 1.5 {
            return .climb
        }
        let eatRemaining = liveIsPaused ? liveEatRemainingWhenPaused : Int(ceil(liveEatDueAt.timeIntervalSinceNow))
        guard let sipDueAt = liveSipDueAt else {
            return .fuel
        }
        let sipRemaining = liveIsPaused ? liveSipRemainingWhenPaused : Int(ceil(sipDueAt.timeIntervalSinceNow))
        if eatRemaining <= sipRemaining || eatRemaining <= 0 {
            return .fuel
        }
        return .hydration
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
            return CadenceRideActivityAttributes.ContentState(
                phase: .before,
                cueKind: step?.kind ?? .prep,
                cueBadgeTitle: step?.badgeTitle ?? (isFr ? "Prépa" : "Prep"),
                compactLeadingLabel: step?.compactLabel ?? (isFr ? "Départ" : "Prep"),
                cueHeadline: step?.headline ?? (isFr ? "Prêt à rouler ?" : "Ready to ride?"),
                nextPreviewLabel: nextStep.map { "\($0.badgeTitle) · \($0.timeHHMM)" }
                    ?? (isFr ? "Départ à \(currentTrip?.departureTime ?? "08:00")" : "Rollout at \(currentTrip?.departureTime ?? "08:00")"),
                statusPillText: dueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "AVANT" : "PRE-RIDE"),
                targetDate: step?.targetDate,
                compactCountdownFallback: step?.timeHHMM,
                confirmation: activeConfirmation,
                isDueNow: dueNow,
                isPaused: false,
                distanceDisplay: step?.timeHHMM ?? (currentTrip?.departureTime ?? "08:00"),
                routeProgress: 0.0,
                beforeDots: beforeDots,
                duringDots: duringDots,
                afterDots: afterDots,
                hasBeforePhase: !beforeDots.isEmpty,
                hasAfterPhase: !afterDots.isEmpty,
                leftAction: .delayTenMin,
                secondaryButtonTitle: isReady ? (isFr ? "Pas encore" : "Not yet") : (isFr ? "Passer" : "Skip"),
                primaryButtonTitle: isReady ? (isFr ? "Oui !" : "Yes") : (isFr ? "Fait" : "Done"),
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
            let nextPreview: String
            let statusPill: String?
            let targetDate: Date?
            let pausedText: String?
            let isDueNow: Bool

            switch cueKind {
            case .offRoute:
                badgeTitle = isFr ? "Hors trace" : "Off route"
                compactLabel = isFr ? "Hors trace" : "Off route"
                headline = isFr
                    ? "À \(Int(liveOffRouteMeters.rounded())) m du tracé"
                    : "\(Int(liveOffRouteMeters.rounded())) m from route"
                nextPreview = isFr ? "Rejoins la trace" : "Rejoin planned line"
                statusPill = isFr ? "ALERTE" : "ALERT"
                targetDate = nil
                pausedText = nil
                isDueNow = true

            case .waterStop:
                let water = liveUpcoming.nextWater!
                badgeTitle = isFr ? "Eau" : "Water"
                compactLabel = String(format: "%@ %.1fk", isFr ? "Eau" : "Water", water.distanceAheadKm)
                headline = water.amenity.name
                nextPreview = "ETA \(water.etaHHMM)"
                statusPill = String(format: "%.1f km", water.distanceAheadKm)
                targetDate = nil
                pausedText = nil
                isDueNow = water.distanceAheadKm <= 0.3

            case .bakeryStop:
                let food = liveUpcoming.nextFood!
                badgeTitle = isFr ? "Boulangerie" : "Bakery"
                compactLabel = String(format: "%.1f km", food.distanceAheadKm)
                headline = food.amenity.name
                nextPreview = food.openingDetail ?? "ETA \(food.etaHHMM)"
                statusPill = food.openingStatus == .closingSoon ? (isFr ? "FERME TÔT" : "CLOSING") : (isFr ? "OUVERT" : "OPEN")
                targetDate = nil
                pausedText = nil
                isDueNow = food.distanceAheadKm <= 0.3

            case .climb:
                let climb = liveUpcoming.nextClimb!
                badgeTitle = isFr ? "Montée" : "Climb"
                compactLabel = climb.climb.name
                headline = climb.climb.name
                nextPreview = String(format: "+%d m · %.1f%%", climb.climb.elevationGainM, climb.climb.avgGradePct)
                statusPill = climb.isCurrentlyClimbing
                    ? String(format: "%.1f km", climb.distanceToSummitKm)
                    : String(format: "%.1f km", climb.distanceToStartKm)
                targetDate = nil
                pausedText = nil
                isDueNow = climb.isCurrentlyClimbing

            case .fuel:
                badgeTitle = isFr ? "Ravito" : "Fuel"
                compactLabel = isFr ? "Suiv : Ravito" : "Next : Fuel"
                let baseFood = fuelLabels.isEmpty
                    ? (isFr ? "Apport glucides : 1 gel" : "Carb intake : 1 gel")
                    : fuelLabels[fuelLabelIndex % fuelLabels.count]
                headline = consecutiveSkippedFuelCount >= 2 ? "\(baseFood) (+extra)" : baseFood
                if let sipDueAt = liveSipDueAt {
                    let sipSec = liveIsPaused ? liveSipRemainingWhenPaused : max(0, Int(ceil(sipDueAt.timeIntervalSinceNow)))
                    let sipMin = max(1, sipSec / 60)
                    nextPreview = isFr ? "Hydratation dans \(sipMin) min" : "Hydration in \(sipMin) min"
                } else {
                    nextPreview = isFr ? "Hydratation manuelle" : "Manual hydration"
                }
                let eatSec = liveIsPaused ? liveEatRemainingWhenPaused : Int(ceil(liveEatDueAt.timeIntervalSinceNow))
                isDueNow = eatSec <= 0
                statusPill = liveIsPaused
                    ? (isFr ? "PAUSE" : "PAUSED")
                    : (isDueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "À VENIR" : "UP NEXT"))
                targetDate = liveIsPaused ? nil : (isDueNow ? nil : liveEatDueAt)
                pausedText = liveIsPaused ? Self.formatMS(max(0, liveEatRemainingWhenPaused)) : nil

            default:
                badgeTitle = isFr ? "Eau" : "Hydration"
                compactLabel = isFr ? "Suiv : Eau" : "Next : Sip"
                headline = isFr ? "Boire 200 ml (bidon)" : "Sip 200 ml from bottle"
                let eatSec = liveIsPaused ? liveEatRemainingWhenPaused : max(0, Int(ceil(liveEatDueAt.timeIntervalSinceNow)))
                let eatMin = max(1, eatSec / 60)
                nextPreview = isFr ? "Ravito dans \(eatMin) min" : "Fuel in \(eatMin) min"
                let sipSec = liveIsPaused
                    ? liveSipRemainingWhenPaused
                    : (liveSipDueAt.map { Int(ceil($0.timeIntervalSinceNow)) } ?? 900)
                isDueNow = sipSec <= 0
                statusPill = liveIsPaused
                    ? (isFr ? "PAUSE" : "PAUSED")
                    : (isDueNow ? (isFr ? "MAINT." : "NOW") : (isFr ? "À VENIR" : "UP NEXT"))
                targetDate = liveIsPaused ? nil : (isDueNow ? nil : liveSipDueAt)
                pausedText = liveIsPaused ? Self.formatMS(max(0, liveSipRemainingWhenPaused)) : nil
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
                nextPreviewLabel: nextPreview,
                statusPillText: statusPill,
                targetDate: targetDate,
                pausedCountdownText: pausedText,
                confirmation: activeConfirmation,
                isDueNow: isDueNow,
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
            return CadenceRideActivityAttributes.ContentState(
                phase: .after,
                cueKind: step?.kind ?? .recovery,
                cueBadgeTitle: step?.badgeTitle ?? (isFr ? "Récup" : "Recovery"),
                compactLeadingLabel: step?.compactLabel ?? (isFr ? "Récup" : "After"),
                cueHeadline: step?.headline ?? (isFr ? "Récupération terminée" : "Recovery complete"),
                nextPreviewLabel: nextStep?.headline ?? (isFr ? "Fin de journée" : "All set for today"),
                statusPillText: isFr ? "APRÈS" : "AFTER",
                targetDate: step?.targetDate,
                compactCountdownFallback: step?.timeHHMM,
                confirmation: activeConfirmation,
                isDueNow: step?.targetDate == nil,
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
