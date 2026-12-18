import Foundation

public enum LiveActivityCueCategory: String, Codable, Hashable, Sendable {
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

public struct LiveActivityPlannedStep: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let sourceStepId: String?
    public let kind: LiveActivityCueCategory
    public let badgeTitle: String
    public let compactLabel: String
    public let headline: String
    public let timeHHMM: String
    public let offsetFromArrivalMinutes: Int?

    public init(
        id: String,
        sourceStepId: String? = nil,
        kind: LiveActivityCueCategory,
        badgeTitle: String,
        compactLabel: String,
        headline: String,
        timeHHMM: String,
        offsetFromArrivalMinutes: Int? = nil
    ) {
        self.id = id
        self.sourceStepId = sourceStepId
        self.kind = kind
        self.badgeTitle = badgeTitle
        self.compactLabel = compactLabel
        self.headline = headline
        self.timeHHMM = timeHHMM
        self.offsetFromArrivalMinutes = offsetFromArrivalMinutes
    }
}

public struct LiveActivityPlannedStopCue: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let kind: LiveActivityCueCategory
    public let badgeTitle: String
    public let compactLabel: String
    public let headline: String
    public let routeKm: Double
    public let timeHHMM: String

    public init(
        id: String,
        kind: LiveActivityCueCategory,
        badgeTitle: String,
        compactLabel: String,
        headline: String,
        routeKm: Double,
        timeHHMM: String
    ) {
        self.id = id
        self.kind = kind
        self.badgeTitle = badgeTitle
        self.compactLabel = compactLabel
        self.headline = headline
        self.routeKm = routeKm
        self.timeHHMM = timeHHMM
    }
}

public struct LiveActivityPlan: Codable, Hashable, Sendable {
    public let beforeSteps: [LiveActivityPlannedStep]
    public let duringMilestoneKinds: [LiveActivityCueCategory]
    public let fuelCueHeadlines: [String]
    public let hydrationCueHeadline: String
    public let requiresOnBikeFuel: Bool
    public let eatIntervalSeconds: Int?
    public let plannedMidRideStops: [LiveActivityPlannedStopCue]
    public let afterSteps: [LiveActivityPlannedStep]
    public let morningNudgeSummary: String
    public let activeStageDepartureDate: String?
    public let hardDepartureTime: String
    public let firstBeforeStepTime: String

    public init(
        beforeSteps: [LiveActivityPlannedStep],
        duringMilestoneKinds: [LiveActivityCueCategory],
        fuelCueHeadlines: [String],
        hydrationCueHeadline: String,
        requiresOnBikeFuel: Bool,
        eatIntervalSeconds: Int?,
        plannedMidRideStops: [LiveActivityPlannedStopCue],
        afterSteps: [LiveActivityPlannedStep],
        morningNudgeSummary: String,
        activeStageDepartureDate: String?,
        hardDepartureTime: String,
        firstBeforeStepTime: String
    ) {
        self.beforeSteps = beforeSteps
        self.duringMilestoneKinds = duringMilestoneKinds
        self.fuelCueHeadlines = fuelCueHeadlines
        self.hydrationCueHeadline = hydrationCueHeadline
        self.requiresOnBikeFuel = requiresOnBikeFuel
        self.eatIntervalSeconds = eatIntervalSeconds
        self.plannedMidRideStops = plannedMidRideStops
        self.afterSteps = afterSteps
        self.morningNudgeSummary = morningNudgeSummary
        self.activeStageDepartureDate = activeStageDepartureDate
        self.hardDepartureTime = hardDepartureTime
        self.firstBeforeStepTime = firstBeforeStepTime
    }
}

/// Pure, deterministic builder that derives every Live Activity step, milestone track dot,
/// fueling cue, hydration cue, planned mid-ride stop, and post-ride step directly from the
/// rider's specific `ReverseTimelineCalculation` and `NutritionPhase` plan.
public enum LiveActivityPlanEngine {
    public static let rolloutStepIds: Set<String> = [
        "hard-departure", "sport-rollout", "bp-departure",
    ]
    public static let arrivalStepIds: Set<String> = [
        "gate-security", "destination-arrival", "bp-destination-arrive", "sport-session-finish",
    ]
    public static let postArrivalStepIds: Set<String> = [
        "locker-refuel", "shower-groom", "shift-start", "sport-post-recovery",
        "bp-camp-settle", "hotel-checkin", "freshen-up", "town-explore",
    ]

    public static func activeStageDepartureDate(for trip: TripProfile) -> String? {
        guard let stages = trip.stages, !stages.isEmpty else { return trip.departureDate }
        let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
        let stageDate = stages[idx].departureDate.trimmingCharacters(in: .whitespacesAndNewlines)
        return stageDate.isEmpty ? trip.departureDate : stageDate
    }

    public static func eatIntervalSeconds(carbsPerHr: Int, requiresOnBikeFuel: Bool) -> Int? {
        guard requiresOnBikeFuel else { return nil }
        return (carbsPerHr >= 70 ? 25 : 30) * 60
    }

    public static func buildPlan(
        trip: TripProfile,
        timeline: ReverseTimelineCalculation,
        nutritionPhases: [NutritionPhase],
        amenities: [StageAmenity] = [],
        climbs: [DetectedClimb] = [],
        carbsPerHr: Int,
        hydrationEnabled: Bool = true,
        lang: CadenceLang
    ) -> LiveActivityPlan {
        let isFr = lang == .fr
        let chips = Set(trip.customChips ?? [])
        let preStyle = trip.ruleSettings?.preRideStyle ?? "full-breakfast"

        let preRidePhase = nutritionPhases.first(where: { $0.phaseId == "pre-ride" })
        let onBikePhase = nutritionPhases.first(where: { $0.phaseId == "on-bike" })
        let lockerPhase = nutritionPhases.first(where: { $0.phaseId == "locker-refuel" })
        let breakRoomPhase = nutritionPhases.first(where: { $0.phaseId == "break-room" })
        let arrivalRecoveryPhase = nutritionPhases.first(where: { $0.phaseId == "arrival-recovery" })

        // Partition timeline.steps with the exact same phase rules as ScheduleChecklistTabView
        let steps = timeline.steps
        let rolloutIdx = steps.firstIndex { rolloutStepIds.contains($0.id) }
        let arrivalIdx = steps.firstIndex { arrivalStepIds.contains($0.id) }

        var rawBefore: [TimelineStep] = []
        var rolloutStep: TimelineStep?
        var rawDuring: [TimelineStep] = []
        var rawAfter: [TimelineStep] = []

        for (idx, step) in steps.enumerated() {
            if postArrivalStepIds.contains(step.id) {
                rawAfter.append(step)
            } else if rolloutStepIds.contains(step.id) {
                rolloutStep = step
            } else if let rIdx = rolloutIdx, idx < rIdx {
                rawBefore.append(step)
            } else if let aIdx = arrivalIdx, idx > aIdx {
                rawAfter.append(step)
            } else if rolloutIdx != nil && (arrivalIdx == nil || idx <= arrivalIdx!) {
                rawDuring.append(step)
            } else if step.category == "ride" || step.category == "transit" {
                rawDuring.append(step)
            } else if step.category == "office" {
                rawAfter.append(step)
            } else {
                rawBefore.append(step)
            }
        }

        // MARK: 1. Before-Ride Steps (strictly from timeline.steps + pre-ride Fuel Plan)
        var beforeSteps: [LiveActivityPlannedStep] = rawBefore.map { step in
            mapBeforeStep(
                step: step,
                preStyle: preStyle,
                preRidePhase: preRidePhase,
                chips: chips,
                isFr: isFr
            )
        }

        let resolvedRolloutTime = rolloutStep?.time ?? timeline.hardDepartureTime
        let rolloutHeadline = rolloutStep.map { conciseRolloutHeadline(step: $0, isFr: isFr) }
            ?? (isFr ? "Prêt à rouler ?" : "Ready to ride?")
        beforeSteps.append(LiveActivityPlannedStep(
            id: rolloutStep?.id ?? "b-ready",
            sourceStepId: rolloutStep?.id,
            kind: .readyToRide,
            badgeTitle: isFr ? "Départ" : "Rollout",
            compactLabel: isFr ? "Prêt ?" : "Ready?",
            headline: rolloutHeadline,
            timeHHMM: resolvedRolloutTime,
            offsetFromArrivalMinutes: nil
        ))

        // MARK: 2. During-Ride Fuel, Hydration, Stops & Dynamic Milestone Dots
        let hasOnBikePhase = (onBikePhase != nil)
        let onBikeCarbsG = onBikePhase?.items.reduce(0.0) { $0 + $1.carbsGrams } ?? 0.0
        let requiresOnBikeFuel = hasOnBikePhase ? (onBikeCarbsG > 0.0) : (carbsPerHr > 0)
        let eatSec = eatIntervalSeconds(carbsPerHr: carbsPerHr, requiresOnBikeFuel: requiresOnBikeFuel)

        let fuelCueHeadlines = buildFuelCueHeadlines(
            onBikePhase: onBikePhase,
            requiresOnBikeFuel: requiresOnBikeFuel,
            isFr: isFr
        )
        let hydrationCueHeadline = buildHydrationCueHeadline(
            onBikePhase: onBikePhase,
            isFr: isFr
        )
        let plannedMidRideStops = extractPlannedMidRideStops(
            rawDuring: rawDuring,
            trip: trip,
            timeline: timeline,
            isFr: isFr
        )

        let pinnedAmenityIds = Set((trip.pinnedAmenities ?? []).map(\.id))
        let allKnownAmenities = amenities + (trip.pinnedAmenities ?? [])
        let hasPinnedWaterStop = allKnownAmenities.contains {
            pinnedAmenityIds.contains($0.id) && ($0.category == .water || $0.category == .cemetery)
        }
        let hasPinnedFoodStop = allKnownAmenities.contains {
            pinnedAmenityIds.contains($0.id) && ($0.category == .food || $0.category == .essentials)
        }

        let duringMilestoneKinds = buildDuringMilestoneKinds(
            requiresOnBikeFuel: requiresOnBikeFuel,
            hydrationEnabled: hydrationEnabled,
            hasWaterStop: hasPinnedWaterStop || plannedMidRideStops.contains(where: { $0.kind == .waterStop }),
            hasFoodStop: hasPinnedFoodStop || plannedMidRideStops.contains(where: { $0.kind == .bakeryStop }),
            hasClimb: !climbs.isEmpty || rawDuring.contains(where: {
                $0.id == "sport-kom-repeats" || $0.id == "bp-mountain-col-clearance" || $0.iconName == "Mountain"
            }),
            movingMinutes: timeline.pureMovingMinutes
        )

        // MARK: 3. After-Ride Steps (strictly from timeline.steps + post-ride Fuel Plan)
        let arrivalMin = TimelineEngine.parseHHMM(timeline.gateArrivalTime)
        let afterSteps: [LiveActivityPlannedStep] = rawAfter.map { step in
            let stepMin = TimelineEngine.parseHHMM(step.time)
            let rawDelta = JSCompat.posMod(stepMin - arrivalMin, 1440)
            let offsetMin = rawDelta <= 360 ? rawDelta : 0
            return mapAfterStep(
                step: step,
                trip: trip,
                chips: chips,
                lockerPhase: lockerPhase,
                breakRoomPhase: breakRoomPhase,
                arrivalRecoveryPhase: arrivalRecoveryPhase,
                offsetFromArrivalMinutes: offsetMin,
                isFr: isFr
            )
        }

        // MARK: 4. Dynamic Morning Notification Summary
        let summaryBadges = Array(beforeSteps.prefix(3).map(\.badgeTitle))
        let morningNudgeSummary = formatList(summaryBadges, isFr: isFr)

        let firstBeforeTime = beforeSteps.first?.timeHHMM ?? timeline.hardDepartureTime

        return LiveActivityPlan(
            beforeSteps: beforeSteps,
            duringMilestoneKinds: duringMilestoneKinds,
            fuelCueHeadlines: fuelCueHeadlines,
            hydrationCueHeadline: hydrationCueHeadline,
            requiresOnBikeFuel: requiresOnBikeFuel,
            eatIntervalSeconds: eatSec,
            plannedMidRideStops: plannedMidRideStops,
            afterSteps: afterSteps,
            morningNudgeSummary: morningNudgeSummary,
            activeStageDepartureDate: activeStageDepartureDate(for: trip),
            hardDepartureTime: timeline.hardDepartureTime,
            firstBeforeStepTime: firstBeforeTime
        )
    }

    // MARK: - Before-Ride Step Mapping

    private static func mapBeforeStep(
        step: TimelineStep,
        preStyle: String,
        preRidePhase: NutritionPhase?,
        chips: Set<String>,
        isFr: Bool
    ) -> LiveActivityPlannedStep {
        switch step.id {
        case "wake-prep":
            let stepMin = TimelineEngine.parseHHMM(step.time)
            if stepMin >= 12 * 60 {
                return LiveActivityPlannedStep(
                    id: step.id,
                    sourceStepId: step.id,
                    kind: .hydration,
                    badgeTitle: isFr ? "Hydratation" : "Hydration",
                    compactLabel: isFr ? "Eau" : "Hydrate",
                    headline: isFr ? "300 ml d’eau + pincée de sel" : "300 ml water + pinch of salt",
                    timeHHMM: step.time
                )
            }
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .wakeUp,
                badgeTitle: isFr ? "Réveil" : "Wake up",
                compactLabel: isFr ? "Réveil" : "Wake up",
                headline: step.title,
                timeHHMM: step.time
            )

        case "prep-hydration":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .hydration,
                badgeTitle: isFr ? "Hydratation" : "Hydration",
                compactLabel: isFr ? "Eau" : "Hydrate",
                headline: isFr ? "Sacoches & 400 ml électrolytes" : "Balance bags + 400 ml electrolytes",
                timeHHMM: step.time
            )

        case "sport-fuel-primer":
            return mapPreRideNutritionStep(
                step: step,
                preStyle: preStyle,
                preRidePhase: preRidePhase,
                isSportPrimer: true,
                isFr: isFr
            )

        case "pre-ride-fuel":
            return mapPreRideNutritionStep(
                step: step,
                preStyle: preStyle,
                preRidePhase: preRidePhase,
                isSportPrimer: false,
                isFr: isFr
            )

        case "bp-stowage-check":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .prep,
                badgeTitle: isFr ? "Sacoches" : "Pack bags",
                compactLabel: isFr ? "Sacoches" : "Pack",
                headline: isFr ? "Équilibrer sacoches & repas" : "Balance bags & pack meals",
                timeHHMM: step.time
            )

        case "bp-harness-inspection":
            if chips.contains("gravel-trail-master") {
                return LiveActivityPlannedStep(
                    id: step.id,
                    sourceStepId: step.id,
                    kind: .prep,
                    badgeTitle: isFr ? "Pression TT" : "Trail check",
                    compactLabel: isFr ? "Pneus" : "Tyres",
                    headline: isFr ? "Pression 2,4 bar & mèches" : "Trail pressure & tubeless kit",
                    timeHHMM: step.time
                )
            }
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .prep,
                badgeTitle: isFr ? "Contrôle" : "Bike check",
                compactLabel: isFr ? "Vélo" : "Bike",
                headline: isFr ? "Sacoches, freins & kit répa" : "Check bags, brakes & repair kit",
                timeHHMM: step.time
            )

        case "sport-cockpit-check":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .prep,
                badgeTitle: isFr ? "Vélo" : "Bike check",
                compactLabel: isFr ? "Vélo" : "Bike",
                headline: isFr ? "Pression pneus & bidons" : "Tire pressure & bike check",
                timeHHMM: step.time
            )

        case "garage-rollout":
            if chips.contains("night-ride") {
                return LiveActivityPlannedStep(
                    id: step.id,
                    sourceStepId: step.id,
                    kind: .prep,
                    badgeTitle: isFr ? "Feux nuit" : "Night prep",
                    compactLabel: isFr ? "Feux" : "Lights",
                    headline: isFr ? "Phare 800+ lm, gilet & radar" : "800+ lm light, hi-vis & radar",
                    timeHHMM: step.time
                )
            }
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .prep,
                badgeTitle: isFr ? "Vélo" : "Bike check",
                compactLabel: isFr ? "Vélo" : "Bike",
                headline: step.title,
                timeHHMM: step.time
            )

        default:
            let inferredKind: LiveActivityCueCategory = {
                if step.iconName == "AlarmClock" { return .wakeUp }
                if step.iconName == "Droplets" { return .hydration }
                if step.category == "nutrition" { return .fuel }
                return .prep
            }()
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: inferredKind,
                badgeTitle: inferredKind == .fuel
                    ? (isFr ? "Nutrition" : "Fuel")
                    : (isFr ? "Prépa" : "Prep"),
                compactLabel: isFr ? "Prépa" : "Prep",
                headline: step.title,
                timeHHMM: step.time
            )
        }
    }

    private static func mapPreRideNutritionStep(
        step: TimelineStep,
        preStyle: String,
        preRidePhase: NutritionPhase?,
        isSportPrimer: Bool,
        isFr: Bool
    ) -> LiveActivityPlannedStep {
        if preStyle == "fasted-rollout" {
            let fastedHeadline = buildFastedHeadline(from: preRidePhase, isFr: isFr)
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .hydration,
                badgeTitle: isSportPrimer
                    ? (isFr ? "Départ léger" : "Light start")
                    : (isFr ? "À jeun" : "Fasted start"),
                compactLabel: isFr ? "Eau" : "Hydrate",
                headline: fastedHeadline,
                timeHHMM: step.time
            )
        }

        if preStyle == "light-liquid" {
            let lightHeadline = buildLightLiquidHeadline(from: preRidePhase, isFr: isFr)
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .hydration,
                badgeTitle: isSportPrimer
                    ? (isFr ? "Pré-départ" : "Pre-ride")
                    : (isFr ? "Boisson" : "Light drink"),
                compactLabel: isFr ? "Boisson" : "Drink",
                headline: lightHeadline,
                timeHHMM: step.time
            )
        }

        // Full pre-ride meal / primer
        let fuelItemHeadline = preRidePhase?.items.first.map { conciseNutritionItemHeadline($0) }
        if isSportPrimer {
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .fuel,
                badgeTitle: isFr ? "Pré-charge" : "Fuel primer",
                compactLabel: isFr ? "Prépa" : "Primer",
                headline: fuelItemHeadline ?? step.title,
                timeHHMM: step.time
            )
        }
        return LiveActivityPlannedStep(
            id: step.id,
            sourceStepId: step.id,
            kind: .breakfast,
            badgeTitle: isFr ? "Petit-déj" : "Breakfast",
            compactLabel: isFr ? "Petit-déj" : "Breakfast",
            headline: fuelItemHeadline ?? step.title,
            timeHHMM: step.time
        )
    }

    private static func conciseRolloutHeadline(step: TimelineStep, isFr: Bool) -> String {
        switch step.id {
        case "sport-rollout":
            return isFr ? "Départ & échauffement" : "Start ride & gentle warmup"
        case "bp-departure":
            return step.title
        case "hard-departure":
            return step.title
        default:
            return step.title.isEmpty ? (isFr ? "Prêt à rouler ?" : "Ready to ride?") : step.title
        }
    }

    // MARK: - During-Ride Fuel & Hydration Cues

    private static func buildFuelCueHeadlines(
        onBikePhase: NutritionPhase?,
        requiresOnBikeFuel: Bool,
        isFr: Bool
    ) -> [String] {
        guard requiresOnBikeFuel else { return [] }

        guard let onBikePhase else {
            return [isFr ? "Apport glucides" : "Carb intake"]
        }

        let solidItems = onBikePhase.items.filter { $0.isLiquid != true }
        if solidItems.isEmpty {
            // Liquid-only carb strategy (e.g., isotonic/high-carb drink mix with 0 solids)
            if let carbLiquid = onBikePhase.items.first(where: { $0.isLiquid == true && $0.carbsGrams > 0 }) {
                let shortName = conciseItemName(carbLiquid.name)
                return [isFr ? "Boire · \(shortName)" : "Sip · \(shortName)"]
            }
            return [isFr ? "Apport glucides" : "Carb intake"]
        }

        // Expand multi-unit solid items into single-serving queues and interleave them naturally
        var sweetQueues: [[String]] = []
        var savoryQueues: [[String]] = []

        for item in solidItems {
            let servings = resolveServingCount(for: item)
            let shortName = conciseItemName(item.name)
            var cues: [String] = []
            for idx in 1...servings {
                let base: String
                if item.isSavoryReset == true {
                    base = isFr ? "Salé : \(shortName)" : "Savory: \(shortName)"
                } else {
                    base = shortName
                }
                if servings > 1 {
                    cues.append("\(base) (\(idx)/\(servings))")
                } else {
                    cues.append(base)
                }
            }
            if item.isSavoryReset == true {
                savoryQueues.append(cues)
            } else {
                sweetQueues.append(cues)
            }
        }

        var interleaved: [String] = []
        let maxSweetLen = sweetQueues.map(\.count).max() ?? 0
        for row in 0..<maxSweetLen {
            for queue in sweetQueues where row < queue.count {
                interleaved.append(queue[row])
            }
        }

        // Splice savory palate resets evenly into the sweet sequence (not right at cue #0)
        let savoryFlat = savoryQueues.flatMap { $0 }
        if !savoryFlat.isEmpty {
            if interleaved.isEmpty {
                interleaved = savoryFlat
            } else {
                let stride = max(2, interleaved.count / (savoryFlat.count + 1))
                var insertionOffset = 0
                for (i, savoryCue) in savoryFlat.enumerated() {
                    let targetIndex = min(interleaved.count, (i + 1) * stride + insertionOffset)
                    interleaved.insert(savoryCue, at: targetIndex)
                    insertionOffset += 1
                }
            }
        }

        return interleaved
    }

    private static func buildHydrationCueHeadline(
        onBikePhase: NutritionPhase?,
        isFr: Bool
    ) -> String {
        guard let liquid = onBikePhase?.items.first(where: { $0.isLiquid == true }) else {
            return isFr ? "Boire 200 ml (bidon)" : "Sip 200 ml from bottle"
        }
        if liquid.carbsGrams > 0 {
            let shortLiquid = conciseLiquidName(liquid.name, isFr: isFr)
            return isFr ? "Boire 200 ml · \(shortLiquid)" : "Sip 200 ml · \(shortLiquid)"
        }
        return isFr ? "Boire 200 ml eau + électrolytes" : "Sip 200 ml water + electrolytes"
    }

    private static func extractPlannedMidRideStops(
        rawDuring: [TimelineStep],
        trip: TripProfile,
        timeline: ReverseTimelineCalculation,
        isFr: Bool
    ) -> [LiveActivityPlannedStopCue] {
        let totalKm = max(1.0, trip.route.distanceKm)
        let depMin = TimelineEngine.parseHHMM(timeline.hardDepartureTime)
        let totalRideMin = max(1, timeline.pureMovingMinutes + timeline.bufferMinutes)

        var stops: [LiveActivityPlannedStopCue] = []
        for step in rawDuring {
            if arrivalStepIds.contains(step.id) { continue }
            if step.id.hasPrefix("carb-intake-") || step.id.hasPrefix("savory-palate-reset-") { continue }
            if step.id == "sport-mid-fuel" || step.id == "bp-mid-refuel" || step.id == "mid-ride-transit" || step.id == "estuary-transit" {
                continue
            }
            if step.id == "sport-kom-repeats" || step.id == "sport-threshold-intervals" || step.id == "sport-paceline-echelon" || step.id == "bp-mountain-col-clearance" {
                continue
            }
            // Pinned POI stops are already tracked live with exact opening hours & ETA via LiveUpcomingSnapshot
            if step.id.hasPrefix("intermediate-stop-poi-") { continue }
            // Off-hours closed commercial replacements don't represent an actual physical stop
            if step.iconName == "Zap" { continue }

            let isWater = step.iconName == "Droplets" || step.iconName == "Cemetery"
            let kind: LiveActivityCueCategory = isWater ? .waterStop : .bakeryStop

            let badgeTitle: String
            let compactLabel: String
            switch step.id {
            case "commute-coffee-pause":
                badgeTitle = isFr ? "Pause café" : "Coffee stop"
                compactLabel = isFr ? "Café" : "Coffee"
            case "esc-picnic-lunch":
                badgeTitle = isFr ? "Pique-nique" : "Picnic"
                compactLabel = isFr ? "Déjeuner" : "Picnic"
            case "planned-long-stop":
                badgeTitle = isFr ? "Pause prévue" : "Planned stop"
                compactLabel = isFr ? "Pause" : "Stop"
            case "bp-resupply-stop":
                badgeTitle = isFr ? "Ravito" : "Resupply"
                compactLabel = isFr ? "Ravito" : "Resupply"
            default:
                badgeTitle = isWater ? (isFr ? "Point d’eau" : "Water stop") : (isFr ? "Étape" : "Stop")
                compactLabel = isWater ? (isFr ? "Eau" : "Water") : (isFr ? "Étape" : "Stop")
            }

            let parsedKm: Double
            if let explicitKm = parseKmFromLocation(step.location) {
                parsedKm = max(0.0, min(totalKm, explicitKm))
            } else {
                let elapsedMin = JSCompat.posMod(TimelineEngine.parseHHMM(step.time) - depMin, 1440)
                let fraction = max(0.05, min(0.95, Double(elapsedMin) / Double(totalRideMin)))
                parsedKm = fraction * totalKm
            }

            stops.append(LiveActivityPlannedStopCue(
                id: step.id,
                kind: kind,
                badgeTitle: badgeTitle,
                compactLabel: compactLabel,
                headline: step.title,
                routeKm: parsedKm,
                timeHHMM: step.time
            ))
        }

        return stops.sorted { $0.routeKm < $1.routeKm }
    }

    private static func buildDuringMilestoneKinds(
        requiresOnBikeFuel: Bool,
        hydrationEnabled: Bool,
        hasWaterStop: Bool,
        hasFoodStop: Bool,
        hasClimb: Bool,
        movingMinutes: Int
    ) -> [LiveActivityCueCategory] {
        var dots: [LiveActivityCueCategory] = []

        if requiresOnBikeFuel {
            dots.append(.fuel)
        } else if hydrationEnabled {
            dots.append(.hydration)
        }

        if requiresOnBikeFuel && hydrationEnabled {
            dots.append(.hydration)
        } else if requiresOnBikeFuel && movingMinutes >= 60 {
            dots.append(.fuel)
        }

        if hasClimb && dots.count < 4 {
            dots.append(.climb)
        }
        if hasFoodStop && dots.count < 4 {
            dots.append(.bakeryStop)
        }
        if hasWaterStop && dots.count < 4 {
            dots.append(.waterStop)
        }

        // Fill remaining slots based on ride duration (up to 5 dots) only with cues that are actually enabled
        if movingMinutes >= 45 && dots.count < 5 {
            if requiresOnBikeFuel {
                dots.append(.fuel)
            } else if hydrationEnabled {
                dots.append(.hydration)
            }
        }
        if movingMinutes >= 90 && dots.count < 5 {
            if hydrationEnabled && dots.last != .hydration {
                dots.append(.hydration)
            } else if requiresOnBikeFuel {
                dots.append(.fuel)
            }
        }

        if dots.isEmpty {
            dots = [.complete]
        }
        return Array(dots.prefix(5))
    }

    // MARK: - After-Ride Step Mapping

    private static func mapAfterStep(
        step: TimelineStep,
        trip: TripProfile,
        chips: Set<String>,
        lockerPhase: NutritionPhase?,
        breakRoomPhase: NutritionPhase?,
        arrivalRecoveryPhase: NutritionPhase?,
        offsetFromArrivalMinutes: Int,
        isFr: Bool
    ) -> LiveActivityPlannedStep {
        let primaryRecoveryItem = lockerPhase?.items.first ?? arrivalRecoveryPhase?.items.first
        let recoveryFoodLabel = primaryRecoveryItem.map { conciseNutritionItemHeadline($0) }

        switch step.id {
        case "locker-refuel":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .recovery,
                badgeTitle: isFr ? "Collation" : "Arrival snack",
                compactLabel: isFr ? "Collation" : "Snack",
                headline: recoveryFoodLabel ?? step.title,
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "shower-groom":
            let durSuffix = step.formattedDuration.map { " (\($0))" } ?? ""
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .shower,
                badgeTitle: isFr ? "Douche" : "Shower",
                compactLabel: isFr ? "Douche" : "Shower",
                headline: isFr ? "Douche & tenue\(durSuffix)" : "Shower & change\(durSuffix)",
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "shift-start":
            let breakRoomLabel: String? = {
                guard trip.office.breakRoomBreakfastMinutes > 0,
                      let item = breakRoomPhase?.items.first else { return nil }
                return conciseNutritionItemHeadline(item)
            }()
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .complete,
                badgeTitle: isFr ? "Bureau" : "At work",
                compactLabel: isFr ? "Bureau" : "Work",
                headline: breakRoomLabel ?? step.title,
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "sport-post-recovery":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .recovery,
                badgeTitle: isFr ? "Récup" : "Recovery",
                compactLabel: isFr ? "Récup" : "Recovery",
                headline: recoveryFoodLabel ?? step.title,
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "bp-camp-settle":
            let isWild = chips.contains("bivouac-camp")
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .hotel,
                badgeTitle: isFr ? "Bivouac" : "Camp",
                compactLabel: isFr ? "Bivouac" : "Camp",
                headline: isWild
                    ? (isFr ? "Bivouac sauvage & filtration" : "Wild bivouac & water filter")
                    : (isFr ? "Bivouac, recharge & dîner" : "Camp setup, charge & dinner"),
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "hotel-checkin":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .hotel,
                badgeTitle: isFr ? "Hôtel" : "Check-in",
                compactLabel: isFr ? "Hôtel" : "Hotel",
                headline: isFr ? "Check-in & local vélo" : "Hotel check-in & bike storage",
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "freshen-up":
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .shower,
                badgeTitle: isFr ? "Douche" : "Freshen up",
                compactLabel: isFr ? "Douche" : "Shower",
                headline: isFr ? "Douche, recharge & récup" : "Shower, charge & recovery",
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        case "town-explore":
            let isGastronomy = chips.contains("local-gastronomy") || chips.contains("wine-tasting")
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: .recovery,
                badgeTitle: isFr ? "Dîner" : "Dinner",
                compactLabel: isFr ? "Dîner" : "Dinner",
                headline: isGastronomy
                    ? (isFr ? "Dîner gastronomique & terroir" : "Regional gastronomy dining")
                    : step.title,
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )

        default:
            let kind: LiveActivityCueCategory = {
                if step.iconName == "ShowerHead" { return .shower }
                if step.iconName == "Briefcase" { return .hotel }
                if step.category == "nutrition" { return .recovery }
                return .complete
            }()
            return LiveActivityPlannedStep(
                id: step.id,
                sourceStepId: step.id,
                kind: kind,
                badgeTitle: kind == .recovery ? (isFr ? "Récup" : "Recovery") : (isFr ? "Après" : "After"),
                compactLabel: kind == .recovery ? (isFr ? "Récup" : "Recovery") : (isFr ? "Après" : "After"),
                headline: step.title,
                timeHHMM: step.time,
                offsetFromArrivalMinutes: offsetFromArrivalMinutes
            )
        }
    }

    // MARK: - Formatting Helpers

    private static func buildFastedHeadline(from preRidePhase: NutritionPhase?, isFr: Bool) -> String {
        guard let items = preRidePhase?.items, !items.isEmpty else {
            return isFr ? "Expresso + 350 ml eau salée" : "Espresso + 350 ml salted water"
        }
        let hasCoffee = items.contains { $0.name.lowercased().contains("expresso") || $0.name.lowercased().contains("espresso") }
        let hasWater = items.contains { $0.name.lowercased().contains("eau") || $0.name.lowercased().contains("water") }
        if hasCoffee && hasWater {
            return isFr ? "Expresso + 350 ml eau salée" : "Espresso + 350 ml salted water"
        }
        return conciseNutritionItemHeadline(items[0])
    }

    private static func buildLightLiquidHeadline(from preRidePhase: NutritionPhase?, isFr: Bool) -> String {
        guard let first = preRidePhase?.items.first else {
            return isFr ? "Boisson glucidique (250 ml)" : "Light carb drink (250 ml)"
        }
        let lower = first.name.lowercased()
        if lower.contains("boisson glucidique") || lower.contains("light carb drink") {
            return isFr ? "Boisson glucidique (250 ml)" : "Light carb drink (250 ml)"
        }
        return conciseNutritionItemHeadline(first)
    }

    private static func conciseNutritionItemHeadline(_ item: NutritionItem) -> String {
        if let portion = item.portionLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
           !portion.isEmpty,
           portion.count <= 38 {
            return capitalizeFirst(portion)
        }
        return conciseItemName(item.name)
    }

    private static func conciseItemName(_ raw: String) -> String {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // Strip parenthetical clarifications to keep Dynamic Island headlines crisp
        if let range = cleaned.range(of: #"\s*\([^)]*\)"#, options: .regularExpression) {
            let withoutParens = cleaned.replacingCharacters(in: range, with: "").trimmingCharacters(in: .whitespaces)
            if withoutParens.count >= 6 {
                cleaned = withoutParens
            }
        }
        return cleaned
    }

    private static func conciseLiquidName(_ raw: String, isFr: Bool) -> String {
        let lower = raw.lowercased()
        if lower.contains("50/50") || lower.contains("jus") || lower.contains("juice") {
            return isFr ? "jus 50/50" : "50/50 juice"
        }
        if lower.contains("cluster") {
            return isFr ? "boisson haute énergie" : "high-carb mix"
        }
        if lower.contains("isoton") {
            return isFr ? "boisson isotonique" : "isotonic mix"
        }
        if lower.contains("érable") || lower.contains("maple") {
            return isFr ? "bidon érable-citron" : "maple citrus mix"
        }
        return conciseItemName(raw)
    }

    private static func resolveServingCount(for item: NutritionItem) -> Int {
        if let explicit = item.unitCount, explicit > 0 {
            return min(8, explicit)
        }
        let trimmed = item.quantity.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.prefix(while: { $0.isNumber })
        if let parsed = Int(digits), parsed > 0 {
            return min(8, parsed)
        }
        return 1
    }

    private static func parseKmFromLocation(_ location: String) -> Double? {
        let pattern = #"(?i)\bkm\s*([0-9]+(?:\.[0-9]+)?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: location, range: NSRange(location.startIndex..., in: location)),
              let numRange = Range(match.range(at: 1), in: location) else {
            return nil
        }
        return Double(location[numRange])
    }

    private static func capitalizeFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }

    private static func formatList(_ items: [String], isFr: Bool) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return "\(items[0]) \(isFr ? "et" : "&") \(items[1])"
        default:
            let head = items.dropLast().joined(separator: ", ")
            return "\(head) \(isFr ? "et" : "&") \(items.last!)"
        }
    }
}
