import Foundation
import Testing
@testable import CadenceCore

@Suite("LiveActivityPlanEngine Ride Plan Fidelity")
struct LiveActivityPlanEngineTests {
    private let frozenNow = ISO8601DateFormatter().date(from: "2026-07-10T06:00:00Z") ?? Date()

    private func buildFullPlan(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs = .defaultSpecs,
        amenities: [StageAmenity] = [],
        climbs: [DetectedClimb] = [],
        hydrationEnabled: Bool = true,
        lang: CadenceLang = .en
    ) -> (ReverseTimelineCalculation, [NutritionPhase], LiveActivityPlan) {
        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let activeDate = LiveActivityPlanEngine.activeStageDepartureDate(for: trip)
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
                departureDate: activeDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs,
            now: frozenNow
        )
        let movingHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let nutrition = NutritionEngine.getRealFoodNutritionPlan(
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
            amenities: amenities,
            hasWaterScan: !amenities.isEmpty,
            lang: lang
        )
        let plan = LiveActivityPlanEngine.buildPlan(
            trip: trip,
            timeline: timeline,
            nutritionPhases: nutrition,
            amenities: amenities,
            climbs: climbs,
            carbsPerHr: brief.carbsPerHr,
            hydrationEnabled: hydrationEnabled,
            lang: lang
        )
        return (timeline, nutrition, plan)
    }

    @Test("Sport ride never displays Wake up or Breakfast and follows Sport timeline + fuel plan")
    func sportRideBeforeAndAfterMatchPlan() {
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:00",
            id: "sport-1",
            name: "Sunday Tempo Loop",
            tag: "SPORT",
            route: RouteParams(
                elevationGainM: 650,
                origin: "Home",
                destination: "Chevreuse",
                distanceKm: 75,
                targetSpeedKmH: 30
            ),
            arriveAtMode: false
        )

        let (timeline, _, plan) = buildFullPlan(trip: trip, lang: .en)

        #expect(plan.beforeSteps.map(\.id) == ["sport-fuel-primer", "sport-cockpit-check", "sport-rollout"])
        #expect(!plan.beforeSteps.contains(where: { $0.kind == .wakeUp }))
        #expect(!plan.beforeSteps.contains(where: { $0.kind == .breakfast }))
        #expect(plan.beforeSteps[0].badgeTitle == "Fuel primer")
        #expect(plan.beforeSteps[0].timeHHMM == timeline.wakeUpTime)
        #expect(plan.beforeSteps[1].badgeTitle == "Bike check")
        #expect(plan.beforeSteps[1].timeHHMM == TimelineEngine.subtractMinutesFromTime(timeline.hardDepartureTime, 15))
        #expect(plan.beforeSteps[2].kind == .readyToRide)
        #expect(plan.beforeSteps[2].timeHHMM == timeline.hardDepartureTime)

        // Morning nudge does not hardcode "water, breakfast & rollout"
        #expect(!plan.morningNudgeSummary.lowercased().contains("breakfast"))
        #expect(plan.morningNudgeSummary == "Fuel primer, Bike check & Rollout")

        // After-ride reflects Sport recovery only (no office shower or hotel check-in)
        #expect(plan.afterSteps.map(\.id) == ["sport-post-recovery"])
        #expect(plan.afterSteps[0].kind == .recovery)
        #expect(plan.afterSteps[0].offsetFromArrivalMinutes == 15)
    }

    @Test("Bikepacking ride with gravel & bivouac chips never displays Wake up or Breakfast")
    func bikepackingRideMatchesPlanAndChips() {
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:30",
            id: "bp-1",
            name: "Loire Gravel Overnight",
            tag: "BIKEPACKING",
            route: RouteParams(
                elevationGainM: 920,
                origin: "Orléans",
                destination: "Blois",
                distanceKm: 95,
                targetSpeedKmH: 19
            ),
            customChips: ["gravel-trail-master", "bivouac-camp"],
            arriveAtMode: false
        )

        let (_, _, plan) = buildFullPlan(trip: trip, lang: .en)

        #expect(plan.beforeSteps.map(\.id) == ["bp-stowage-check", "bp-harness-inspection", "bp-departure"])
        #expect(!plan.beforeSteps.contains(where: { $0.kind == .wakeUp || $0.kind == .breakfast }))
        #expect(plan.beforeSteps[0].badgeTitle == "Pack bags")
        #expect(plan.beforeSteps[1].badgeTitle == "Trail check")
        #expect(plan.beforeSteps[1].headline.contains("Trail pressure"))

        #expect(plan.afterSteps.map(\.id) == ["bp-camp-settle"])
        #expect(plan.afterSteps[0].kind == .hotel)
        #expect(plan.afterSteps[0].headline.contains("Wild bivouac"))
    }

    @Test("Fasted & Light-liquid pre-ride styles replace Breakfast with hydration/drink cues")
    func preRideStylesReflectFuelPlan() {
        var fastedTrip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:00",
            id: "esc-fasted",
            name: "Chevreuse Gravel",
            tag: "ESCAPADE",
            route: RouteParams(
                elevationGainM: 420,
                origin: "Paris",
                destination: "Chevreuse",
                distanceKm: 60,
                targetSpeedKmH: 22
            ),
            ruleSettings: LogisticsSettings(preRideStyle: "fasted-rollout"),
            arriveAtMode: false
        )

        let (_, _, fastedPlan) = buildFullPlan(trip: fastedTrip, lang: .en)
        #expect(!fastedPlan.beforeSteps.contains(where: { $0.kind == .wakeUp }))
        #expect(!fastedPlan.beforeSteps.contains(where: { $0.kind == .breakfast }))
        let fastedFuelStep = fastedPlan.beforeSteps.first(where: { $0.id == "pre-ride-fuel" })
        #expect(fastedFuelStep?.kind == .hydration)
        #expect(fastedFuelStep?.badgeTitle == "Fasted start")
        #expect(fastedFuelStep?.headline.lowercased().contains("espresso") == true)

        fastedTrip.ruleSettings = LogisticsSettings(preRideStyle: "light-liquid")
        let (_, _, lightPlan) = buildFullPlan(trip: fastedTrip, lang: .en)
        let lightFuelStep = lightPlan.beforeSteps.first(where: { $0.id == "pre-ride-fuel" })
        #expect(lightFuelStep?.kind == .hydration)
        #expect(lightFuelStep?.badgeTitle == "Light drink")
        #expect(lightFuelStep?.headline.lowercased().contains("light carb drink") == true)
    }

    @Test("French VÉLOTAF commute respects showerChangeMinutes == 0, night-ride chip, and afternoon hydration")
    func frenchVelotafCommuteParity() {
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "17:30",
            id: "velotaf-fr",
            name: "Retour Bureau",
            tag: "VÉLOTAF",
            route: RouteParams(
                elevationGainM: 90,
                origin: "Bureau",
                destination: "Maison",
                distanceKm: 18,
                targetSpeedKmH: 24
            ),
            office: OfficeConstraints(
                shiftStartTime: "18:30",
                targetGateArrivalTime: "18:20",
                gateName: "Porte Nord",
                lockerRefuelMinutes: 10,
                showerChangeMinutes: 0,
                breakRoomBreakfastMinutes: 0
            ),
            customChips: ["night-ride"],
            ruleSettings: LogisticsSettings(preRideStyle: "fasted-rollout"),
            arriveAtMode: false
        )

        let (_, _, plan) = buildFullPlan(trip: trip, lang: .fr)

        // Afternoon commute swaps "Wake up" for calm hydration
        #expect(plan.beforeSteps[0].kind == .hydration)
        #expect(plan.beforeSteps[0].badgeTitle == "Hydratation")
        #expect(plan.beforeSteps.first(where: { $0.id == "garage-rollout" })?.badgeTitle == "Feux nuit")

        // No shower step when showerChangeMinutes == 0, and French VÉLOTAF still builds commute after-ride steps
        #expect(plan.afterSteps.map(\.id) == ["locker-refuel", "shift-start"])
        #expect(!plan.afterSteps.contains(where: { $0.kind == .shower }))
    }

    @Test("During-ride fuel cues NEVER pull post-ride meals (oats, sandwiches, walnuts, filter coffee)")
    func duringRideFuelUsesOnlyOnBikePhase() {
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "07:30",
            id: "long-commute",
            name: "Long Morning Commute",
            tag: "COMMUTE",
            route: RouteParams(
                elevationGainM: 320,
                origin: "Home",
                destination: "Office",
                distanceKm: 42,
                targetSpeedKmH: 24
            ),
            customChips: ["shower-locker"],
            arriveAtMode: false
        )

        let (_, nutrition, plan) = buildFullPlan(trip: trip, lang: .en)
        #expect(nutrition.contains(where: { $0.phaseId == "break-room" }))
        #expect(plan.requiresOnBikeFuel == true)
        #expect(plan.eatIntervalSeconds != nil)
        #expect(!plan.fuelCueHeadlines.isEmpty)

        // Post-ride break-room items must NEVER appear in on-bike fuel cues
        let forbiddenPostRideTerms = ["overnight oats", "baguette sandwich", "walnuts", "filter coffee", "recovery portion"]
        for cue in plan.fuelCueHeadlines {
            let lower = cue.lowercased()
            for forbidden in forbiddenPostRideTerms {
                #expect(!lower.contains(forbidden), "Post-ride item '\(forbidden)' leaked into on-bike cue: \(cue)")
            }
            // Should never dump total multi-serving counts like "3 servings ..." in a single cue
            #expect(!lower.contains("servings"), "Cue should represent a single serving, got: \(cue)")
        }
    }

    @Test("Short water-only ride (< 45 min) disables fuel timer and never shows gel/banana or fake water stops")
    func shortHydrationOnlyRideHasNoFakeFuelCues() {
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:00",
            id: "short-commute",
            name: "Quick 10 km Spin",
            tag: "COMMUTE",
            route: RouteParams(
                elevationGainM: 50,
                origin: "Home",
                destination: "Office",
                distanceKm: 10,
                targetSpeedKmH: 25
            ),
            arriveAtMode: false
        )

        let (_, _, plan) = buildFullPlan(trip: trip, hydrationEnabled: true, lang: .en)

        #expect(plan.requiresOnBikeFuel == false)
        #expect(plan.eatIntervalSeconds == nil)
        #expect(plan.fuelCueHeadlines.isEmpty)
        #expect(!plan.duringMilestoneKinds.contains(.fuel))
        #expect(!plan.duringMilestoneKinds.contains(.waterStop))
        #expect(plan.duringMilestoneKinds.contains(.hydration))
    }

    @Test("Multi-day tour resolves activeStageIndex departure date and planned stops")
    func multiDayStageDateAndMidRideStops() {
        let stage1 = TripStage(
            id: "s1",
            dayNumber: 1,
            departureDate: "2026-07-10",
            departureTime: "08:30",
            route: RouteParams(elevationGainM: 500, origin: "A", destination: "B", distanceKm: 80, targetSpeedKmH: 22),
            office: OfficeConstraints(),
            weather: WeatherCondition()
        )
        let stage2 = TripStage(
            id: "s2",
            dayNumber: 2,
            departureDate: "2026-07-11",
            departureTime: "08:30",
            route: RouteParams(elevationGainM: 600, origin: "B", destination: "C", distanceKm: 85, targetSpeedKmH: 22),
            office: OfficeConstraints(),
            weather: WeatherCondition()
        )
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:30",
            id: "tour-2d",
            name: "Two Day Escapade",
            tag: "ESCAPADE",
            route: RouteParams(
                elevationGainM: 600,
                origin: "B",
                destination: "C",
                distanceKm: 85,
                targetSpeedKmH: 22,
                waypoints: [
                    RouteWaypoint(id: "wp-mid", name: "Dampierre", distanceFromStartKm: 32)
                ]
            ),
            customChips: ["local-gastronomy"],
            ruleSettings: LogisticsSettings(plannedLongStopMin: 30, plannedLongStopLabel: "Bakery lunch"),
            arriveAtMode: false,
            stages: [stage1, stage2],
            activeStageIndex: 1
        )

        let (_, _, plan) = buildFullPlan(trip: trip, lang: .en)

        #expect(plan.activeStageDepartureDate == "2026-07-11")
        #expect(plan.plannedMidRideStops.contains(where: { $0.headline.contains("Dampierre") && abs($0.routeKm - 32.0) < 0.1 }))
        #expect(plan.plannedMidRideStops.contains(where: { $0.id == "planned-long-stop" && $0.headline.contains("Bakery lunch") }))
        #expect(plan.duringMilestoneKinds.contains(.bakeryStop))
        #expect(plan.afterSteps.map(\.id) == ["hotel-checkin", "freshen-up", "town-explore"])
        #expect(plan.afterSteps.last?.headline == "Regional gastronomy dining")
    }
}
