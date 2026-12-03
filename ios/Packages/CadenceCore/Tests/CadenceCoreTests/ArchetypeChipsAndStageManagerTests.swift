import Foundation
import Testing
@testable import CadenceCore

@Suite("Archetype Chips & Multi-Stage Manager")
struct ArchetypeChipsAndStageManagerTests {
    @Test("All 37 canonical archetype chips exist with unique IDs and EN/FR copy")
    func allThirtySevenChipsPresent() {
        #expect(ArchetypeChipsEngine.chips(for: .commute).count == 10)
        #expect(ArchetypeChipsEngine.chips(for: .bikepacking).count == 9)
        #expect(ArchetypeChipsEngine.chips(for: .sport).count == 9)
        #expect(ArchetypeChipsEngine.chips(for: .escapade).count == 9)
        let all = ArchetypeChipsEngine.allDefinitions
        #expect(all.count == 37)
        let uniqueIds = Set(all.map(\.id))
        #expect(uniqueIds.count == 37)
        for def in all {
            #expect(!def.labelEn.isEmpty)
            #expect(!def.labelFr.isEmpty)
            #expect(!def.ruleTitleEn.isEmpty)
            #expect(!def.ruleTitleFr.isEmpty)
        }
    }

    @Test("LogisticsSettings preserves flat JSON wire compatibility for typed and extra rule keys")
    func logisticsSettingsRoundTrip() throws {
        var settings = LogisticsSettings(preRideStyle: "light-liquid", coffeeDurationMin: 20, cafeName: "Le Peloton")
        settings.setRuleValue(.number(2.6), forKey: "tirePressureBar")
        settings.setRuleValue(.bool(true), forKey: "medicalKitChecked")
        settings.setRuleValue(.string("800+ lm (High beam)"), forKey: "headlightLumens")

        let data = try JSONEncoder().encode(settings)
        let rawObject = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        #expect(rawObject?["coffeeDurationMin"] as? Double == 20)
        #expect(rawObject?["tirePressureBar"] as? Double == 2.6)
        #expect(rawObject?["medicalKitChecked"] as? Bool == true)
        #expect(rawObject?["headlightLumens"] as? String == "800+ lm (High beam)")

        let decoded = try JSONDecoder().decode(LogisticsSettings.self, from: data)
        #expect(decoded == settings)
        #expect(decoded.ruleValue(forKey: "tirePressureBar") == .number(2.6))
        #expect(decoded.ruleValue(forKey: "medicalKitChecked") == .bool(true))
    }

    @Test("Toggling chips applies presets, extra buffers, and reverts cleanly")
    func chipToggleAndBufferMath() {
        var trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:00",
            id: "t1",
            name: "Morning Ride",
            tag: "COMMUTE"
        )
        trip.route.distanceKm = 25
        trip.route.targetSpeedKmH = 24

        let withCoffee = ArchetypeChipsEngine.applyChipToggle(trip: trip, chipId: "coffee-stop")
        #expect(withCoffee.customChips?.contains("coffee-stop") == true)
        #expect(withCoffee.ruleSettings?.coffeeDurationMin == 15)
        #expect(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: withCoffee) >= 15)

        let withRain = ArchetypeChipsEngine.applyChipToggle(trip: withCoffee, chipId: "bad-weather-prep")
        #expect(withRain.physics.gearWeightKg > withCoffee.physics.gearWeightKg)

        let revertedRain = ArchetypeChipsEngine.applyChipToggle(trip: withRain, chipId: "bad-weather-prep")
        #expect(abs(revertedRain.physics.gearWeightKg - withCoffee.physics.gearWeightKg) < 0.01)
    }

    @Test("StageManagerEngine adds, switches, removes stages and computes tour summary")
    func multiStageLifecycleAndSummary() {
        var trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:00",
            id: "tour-1",
            name: "Loire Tour",
            tag: "BIKEPACKING"
        )
        trip.route.origin = "Orléans"
        trip.route.destination = "Blois"
        trip.route.distanceKm = 65
        trip.route.elevationGainM = 420
        trip.route.targetSpeedKmH = 22

        let day2Added = StageManagerEngine.addNextStage(trip)
        #expect(day2Added.stages?.count == 2)
        #expect(day2Added.activeStageIndex == 1)
        #expect(day2Added.route.origin == "Blois")
        #expect(day2Added.departureDate == "2026-07-11")

        let summary = StageManagerEngine.getTourAggregateSummary(day2Added, lang: .en)
        #expect(summary.totalDays == 2)
        #expect(summary.totalDistanceKm == 110.0)
        #expect(summary.stages.count == 2)
        #expect(summary.stages[1].overnightRecoveryMinutes != nil)

        let switchedBack = StageManagerEngine.switchActiveStage(day2Added, targetIndex: 0)
        #expect(switchedBack.activeStageIndex == 0)
        #expect(switchedBack.route.origin == "Orléans")

        let removed = StageManagerEngine.removeStage(switchedBack, indexToRemove: 1)
        #expect(removed.stages?.count == 1)
        #expect(removed.activeStageIndex == 0)
    }
}
