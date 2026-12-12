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
        windSpeedKmH: Double = 14,
        chips: [String] = ["coffee-stop"]
    ) -> TripProfile {
        TripProfile(
            departureDate: "2026-12-06",
            departureTime: "08:30",
            id: id,
            name: name,
            tag: tag,
            route: RouteParams(
                elevationGainM: elevationGainM,
                origin: "Paris",
                destination: "Dampierre",
                distanceKm: distanceKm,
                targetSpeedKmH: 23,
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
            style: .alpineCol,
            ink: .terracotta,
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

    @Test("buildStamp produces real-world climbing scale, croissants, route silhouette, and stable tilt")
    func stampComputation() {
        let trip = makeSampleTrip(distanceKm: 74, elevationGainM: 480)
        let s1 = RidePassportEngine.buildStamp(for: trip, riderSpecs: .defaultSpecs, lang: .en)
        let s2 = RidePassportEngine.buildStamp(for: trip, riderSpecs: .defaultSpecs, lang: .en)

        #expect(s1.serialCode == s2.serialCode)
        #expect(s1.tiltDegrees == s2.tiltDegrees)
        #expect(s1.tiltDegrees >= -4.0 && s1.tiltDegrees <= 4.0)
        #expect(s1.displayDate == "06 DEC 2026")
        #expect(s1.croissantsEarned > 1.0)
        #expect(s1.elevationScaleLabel?.contains("Eiffel Tower") == true)
        #expect(s1.routePoints.count == 5)
        for pt in s1.routePoints {
            #expect(pt.x >= 0.0 && pt.x <= 1.0)
            #expect(pt.y >= 0.0 && pt.y <= 1.0)
        }
    }

    @Test("buildBooklet aggregates stamped totals and unlocks milestones accurately")
    func bookletMilestonesAndSorting() {
        let t1 = RidePassportEngine.applying(
            PassportStampMetadata(
                isStamped: true,
                stampedDate: "2026-12-07",
                style: .brevetSeal,
                ink: .bordeaux,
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
        #expect(booklet.stamps.first?.id == "ride-a") // stamped sorted before unstamped

        let unlockedIds = Set(booklet.summary.milestones.filter(\.isUnlocked).map(\.id))
        #expect(unlockedIds.contains("first-ink"))
        #expect(unlockedIds.contains("century-passport"))
        #expect(unlockedIds.contains("eiffel-climber"))
        #expect(unlockedIds.contains("wind-tamer"))
        #expect(!unlockedIds.contains("ventoux-legend"))
    }

    @Test("formatStampDate localizes English and French month codes")
    func localizedStampDates() {
        #expect(RidePassportEngine.formatStampDate("2026-02-14", lang: .en) == "14 FEB 2026")
        #expect(RidePassportEngine.formatStampDate("2026-02-14", lang: .fr) == "14 FÉV 2026")
        #expect(RidePassportEngine.formatStampDate("2026-12-09", lang: .fr) == "09 DÉC 2026")
    }
}
