import Foundation
import Testing
@testable import CadenceCore

@Suite("ShareTelemetryEngine Parity")
struct ShareTelemetryEngineTests {
    @Test("resolveCogganZone maps FTP percentages accurately across Z1..Z5")
    func cogganZoneResolution() {
        #expect(ShareTelemetryEngine.resolveCogganZone(watts: 100, ftpWatts: 0) == .Z1)
        #expect(ShareTelemetryEngine.resolveCogganZone(watts: 100, ftpWatts: 200) == .Z1) // 50%
        #expect(ShareTelemetryEngine.resolveCogganZone(watts: 140, ftpWatts: 200) == .Z2) // 70%
        #expect(ShareTelemetryEngine.resolveCogganZone(watts: 170, ftpWatts: 200) == .Z3) // 85%
        #expect(ShareTelemetryEngine.resolveCogganZone(watts: 200, ftpWatts: 200) == .Z4) // 100%
        #expect(ShareTelemetryEngine.resolveCogganZone(watts: 230, ftpWatts: 200) == .Z5) // 115%
    }

    @Test("formatEditorialDate formats EN ordinals and FR calendar dates cleanly")
    func editorialDateFormatting() {
        #expect(ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-01", lang: .en) == "TUESDAY, DECEMBER 1ST")
        #expect(ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-02", lang: .en) == "WEDNESDAY, DECEMBER 2ND")
        #expect(ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-03", lang: .en) == "THURSDAY, DECEMBER 3RD")
        #expect(ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-11", lang: .en) == "FRIDAY, DECEMBER 11TH")
        #expect(ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-22", lang: .en) == "TUESDAY, DECEMBER 22ND")
        #expect(ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-03", lang: .fr) == "JEUDI 3 DÉCEMBRE")
        #expect(
            ShareTelemetryEngine.formatEditorialDate(rawDate: "2026-12-03", customTimestamp: "Spring Classic", lang: .en)
                == "SPRING CLASSIC"
        )
    }

    @Test("extract respects locked carb pacing, bottle count, and real route geometry")
    func extractShareData() {
        var specs = RiderBikeSpecs.defaultSpecs
        specs.ftpWatts = 240
        specs.bidonSizeMl = 750
        specs.carbPacingMode = "locked"
        specs.carbTargetGPerHr = 85

        var trip = TripProfile(
            departureDate: "2026-12-03",
            departureTime: "08:30",
            id: "share-test-1",
            name: "Loire Gravel Loop",
            tag: "ESCAPADE"
        )
        trip.arriveAtMode = false
        trip.route.origin = "Nantes"
        trip.route.destination = "Clisson"
        trip.route.distanceKm = 72.4
        trip.route.elevationGainM = 520
        trip.route.targetSpeedKmH = 27.0
        trip.route.coordinates = [
            LatLon(47.2184, -1.5536),
            LatLon(47.1500, -1.4200),
            LatLon(47.0869, -1.2836),
        ]
        trip.weather.temperatureC = 16
        trip.weather.airDensityRho = 1.224
        trip.physics.rho = 1.224

        let data = ShareTelemetryEngine.extract(trip: trip, riderSpecs: specs, lang: .en)
        #expect(data.routeName == "Loire Gravel Loop")
        #expect(data.distanceKm == 72.4)
        #expect(data.elevationGainM == 520)
        #expect(data.carbBurnGramsPerHour == 85)
        #expect(data.bottleCount == 2)
        #expect(data.bottleVolumeMl == 750)
        #expect(data.airDensityRho == 1.22)
        #expect(data.editorialDate == "THURSDAY, DECEMBER 3RD")
        #expect(data.coordinates.count == 3)
        #expect(data.bottlesLabel(lang: .en) == "2× Bottles")
        #expect(data.bottlesLabel(lang: .fr) == "2× Bidons")
    }

    @Test("projectRouteTrace auto-orients east-to-west tracks left-to-right and clamps badge anchors")
    func routeTraceProjectionAndDownsampling() {
        // Dense track (>1200 pts) moving east-to-west
        let dense: [[Double]] = (0..<1500).map { i in
            let t = Double(i) / 1499.0
            return [48.85 + sin(t * .pi) * 0.08, 2.50 - t * 0.40]
        }

        let normalized = ShareTelemetryEngine.normalizeCoordinates(dense)
        #expect(normalized.count <= 1002)
        #expect(normalized.first == dense.first)
        #expect(normalized.last == dense.last)

        let layout = ShareTelemetryEngine.projectRouteTrace(coordinates: normalized)
        #expect(layout.points.count == normalized.count)
        #expect(layout.points.first!.x < layout.points.last!.x)
        #expect(layout.badgeLeftY >= 700 && layout.badgeLeftY <= 790)
        #expect(layout.badgeRightY >= 700 && layout.badgeRightY <= 790)

        for pt in layout.points {
            #expect(pt.x >= 184.5 && pt.x <= 895.5)
            #expect(pt.y >= 664.5 && pt.y <= 825.5)
        }
    }
}
