import Foundation
import Testing
@testable import CadenceCore

@Suite("RidePassportEngine")
struct RidePassportEngineTests {
    private func makeSampleTrip(
        id: String = "passport-trip-1",
        name: String = "Chevreuse Bakery Loop",
        tag: String = "ESCAPADE",
        distanceKm: Double = 64,
        elevationGainM: Double = 520,
        targetSpeedKmH: Double = 23,
        windSpeedKmH: Double = 14,
        chips: [String] = ["coffee-stop"]
    ) -> TripProfile {
        TripProfile(
            departureDate: "2026-03-24",
            departureTime: "08:30",
            id: id,
            name: name,
            tag: tag,
            route: RouteParams(
                elevationGainM: elevationGainM,
                origin: "Paris",
                destination: "Dampierre",
                distanceKm: distanceKm,
                targetSpeedKmH: targetSpeedKmH,
                coordinates: [
                    LatLon(48.84, 2.25),
                    LatLon(48.78, 2.15),
                    LatLon(48.71, 2.01),
                    LatLon(48.79, 2.09),
                    LatLon(48.84, 2.25),
                ]
            ),
            weather: WeatherCondition(
                isHeadwindActive: windSpeedKmH >= 20,
                baseWindSpeedKmH: windSpeedKmH,
                windDirection: "headwind",
                windDirectionDegrees: 240,
                temperatureC: 15,
                precipitationRiskPercent: 10,
                estuaryGustKmH: windSpeedKmH + 8
            ),
            customChips: chips
        )
    }

    @Test("applying and reading stamp metadata round-trips through JSON cleanly")
    func metadataPersistenceRoundTrip() throws {
        let base = makeSampleTrip()
        let initial = RidePassportEngine.readMetadata(from: base)
        #expect(initial.isStamped == false)

        let updatedMeta = PassportStampMetadata(
            isStamped: true,
            stampedDate: "2026-12-09",
            style: .elevation,
            ink: .amber,
            finish: .holographic,
            note: "Warm almond croissant at Dampierre bakery",
            mood: .bakeryMagic
        )

        let stampedTrip = RidePassportEngine.applying(updatedMeta, to: base)
        let encoded = try JSONEncoder().encode(stampedTrip)
        let decoded = try JSONDecoder().decode(TripProfile.self, from: encoded)
        let readBack = RidePassportEngine.readMetadata(from: decoded)

        #expect(readBack == updatedMeta)
    }

    @Test("legacy vintage stamp styles and ink colors migrate seamlessly without data loss")
    func legacyStyleAndInkMigration() {
        var trip = makeSampleTrip()
        var settings = LogisticsSettings()
        settings.setRuleValue(.bool(true), forKey: RidePassportEngine.StorageKey.isStamped)
        settings.setRuleValue(.string("compass-visa"), forKey: RidePassportEngine.StorageKey.style)
        settings.setRuleValue(.string("terracotta"), forKey: RidePassportEngine.StorageKey.ink)
        settings.setRuleValue(.string("First commute to Saint-Nazaire."), forKey: RidePassportEngine.StorageKey.note)
        trip.ruleSettings = settings

        let readBack = RidePassportEngine.readMetadata(from: trip)
        #expect(readBack.isStamped == true)
        #expect(readBack.style == .speed)
        #expect(readBack.ink == .amber)
        #expect(readBack.note == "First commute to Saint-Nazaire.")

        #expect(PassportStampStyle.fromStoredRaw("brevet-seal") == .distance)
        #expect(PassportStampStyle.fromStoredRaw("alpine-col") == .elevation)
        #expect(PassportStampStyle.fromStoredRaw("cafe-ticket") == .elapsedTime)
        #expect(PassportInkColor.fromStoredRaw("bordeaux") == .rose)
        #expect(PassportInkColor.fromStoredRaw("indigo") == .sky)
        #expect(PassportInkColor.fromStoredRaw("pine") == .emerald)
    }

    @Test("suggestedStyle picks each ride's standout metric automatically")
    func smartStandoutMetricAutoPick() {
        let hilly = makeSampleTrip(distanceKm: 42, elevationGainM: 760, targetSpeedKmH: 20)
        #expect(RidePassportEngine.suggestedStyle(for: hilly) == .elevation)
        #expect(RidePassportEngine.suggestedInk(for: hilly) == .amber)

        let fast = makeSampleTrip(tag: "SPORT", distanceKm: 55, elevationGainM: 180, targetSpeedKmH: 31)
        #expect(RidePassportEngine.suggestedStyle(for: fast) == .speed)
        #expect(RidePassportEngine.suggestedInk(for: fast) == .rose)

        let endurance = makeSampleTrip(distanceKm: 88, elevationGainM: 220, targetSpeedKmH: 20)
        #expect(RidePassportEngine.suggestedStyle(for: endurance) == .elapsedTime)
        #expect(RidePassportEngine.suggestedInk(for: endurance) == .sky)

        let classic = makeSampleTrip(distanceKm: 48, elevationGainM: 160, targetSpeedKmH: 22)
        #expect(RidePassportEngine.suggestedStyle(for: classic) == .distance)
        #expect(RidePassportEngine.suggestedInk(for: classic) == .volt)
    }

    @Test("buildStamp produces Figma dates, year split, elapsed clock, speed, and real-world scale")
    func stampComputation() {
        let trip = makeSampleTrip(distanceKm: 132, elevationGainM: 480, targetSpeedKmH: 25)
        let s1 = RidePassportEngine.buildStamp(for: trip, riderSpecs: .defaultSpecs, lang: .en)
        let s2 = RidePassportEngine.buildStamp(for: trip, riderSpecs: .defaultSpecs, lang: .en)

        #expect(s1.serialCode == s2.serialCode)
        #expect(s1.tiltDegrees == s2.tiltDegrees)
        #expect(s1.tiltDegrees >= -4.0 && s1.tiltDegrees <= 4.0)
        #expect(s1.yearPrefix == "20")
        #expect(s1.yearSuffix == "26")
        #expect(s1.editorialDayMonth == "TUESDAY 24 MARCH")
        #expect(s1.shortWeekdayFullDate == "TUE 24 MARCH 2026")
        #expect(s1.distanceValueOnly == "132")
        #expect(s1.avgSpeedKmH >= 15)
        #expect(s1.elapsedClockFull.contains(":"))
        #expect(s1.elapsedStopwatchDisplay.contains("."))
        #expect(s1.croissantsEarned > 1.0)
        #expect(s1.elevationScaleLabel?.contains("Eiffel Tower") == true)
    }

    @Test("buildBooklet aggregates stamped totals and unlocks milestones accurately")
    func bookletMilestonesAndSorting() {
        let t1 = RidePassportEngine.applying(
            PassportStampMetadata(
                isStamped: true,
                stampedDate: "2026-12-07",
                style: .distance,
                ink: .volt,
                note: "Fast tailwind coming home",
                mood: .tailwindGift
            ),
            to: makeSampleTrip(id: "ride-a", name: "Big Windy Loop", distanceKm: 112, elevationGainM: 420, windSpeedKmH: 26)
        )
        let t2 = makeSampleTrip(id: "ride-b", name: "Planned Sunday Spin", distanceKm: 35, elevationGainM: 180)

        let booklet = RidePassportEngine.buildBooklet(
            trips: [t2, t1],
            riderSpecs: .defaultSpecs,
            riderName: "Mau",
            lang: .en
        )

        #expect(booklet.summary.stampedCount == 1)
        #expect(booklet.summary.totalTripsCount == 2)
        #expect(booklet.summary.totalDistanceKm == 112.0)
        #expect(booklet.summary.totalElevationGainM == 420)
        #expect(booklet.stamps.first?.id == "ride-a")

        let unlockedIds = Set(booklet.summary.milestones.filter(\.isUnlocked).map(\.id))
        #expect(unlockedIds.contains("first-ink"))
        #expect(unlockedIds.contains("century-passport"))
        #expect(unlockedIds.contains("eiffel-climber"))
        #expect(unlockedIds.contains("wind-tamer"))
        #expect(!unlockedIds.contains("ventoux-legend"))
    }

    @Test("bilingual editorial dates format English and French weekdays & months cleanly")
    func localizedStampDates() {
        #expect(RidePassportEngine.formatStampDate("2026-02-14", lang: .en) == "14 FEB 2026")
        #expect(RidePassportEngine.formatStampDate("2026-02-14", lang: .fr) == "14 FÉV 2026")
        #expect(RidePassportEngine.formatEditorialDayMonth("2026-03-24", lang: .en) == "TUESDAY 24 MARCH")
        #expect(RidePassportEngine.formatEditorialDayMonth("2026-03-24", lang: .fr) == "MARDI 24 MARS")
        #expect(RidePassportEngine.formatShortWeekdayFullDate("2026-03-24", lang: .fr) == "MAR 24 MARS 2026")
    }
}
