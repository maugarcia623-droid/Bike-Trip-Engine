import Foundation
import Testing
@testable import CadenceCore

@Suite("RouteConditionsEngine — Wind + Hills Detection & Estimation")
struct RouteConditionsTests {
    private func makeSector(
        index: Int,
        startKm: Double,
        endKm: Double,
        effectiveHeadwindKmH: Double,
        gradePct: Double,
        elevationGainM: Int,
        estimatedSpeedKmH: Double,
        windSpeedKmH: Double = 22.0
    ) -> RouteSectorForecast {
        let distKm = JSCompat.jsToFixedNumber(endKm - startKm, decimals: 1)
        let estMin = max(1, JSCompat.jsRoundInt((distKm / estimatedSpeedKmH) * 60.0))
        let rel = effectiveHeadwindKmH > 2 ? 0.0 : (effectiveHeadwindKmH < -2 ? 180.0 : 90.0)
        return RouteSectorForecast(
            index: index,
            startKm: startKm,
            endKm: endKm,
            distanceKm: distKm,
            lat: 47.2,
            lon: -1.5,
            bearingDeg: effectiveHeadwindKmH >= 0 ? 270 : 90,
            etaHHMM: "09:00",
            temperatureC: 14,
            windChillC: 11,
            windSpeedKmH: windSpeedKmH,
            windDirectionDegrees: 270,
            windCardinal: "W",
            effectiveHeadwindKmH: effectiveHeadwindKmH,
            gradePct: gradePct,
            elevationGainM: elevationGainM,
            relativeWindAngleDeg: rel,
            windCategory: RouteConditionsEngine.classifySectorWind(windSpeedKmH: windSpeedKmH, relativeAngleDeg: rel),
            estimatedSpeedKmH: estimatedSpeedKmH,
            estimatedDurationMin: estMin,
            precipitationRiskPercent: 5,
            visibilityKm: 15,
            airDensityRho: 1.225,
            legWatts: 185,
            aeroPenaltyWatts: 45,
            effectiveSpeedKmH: 25,
            durationMin: JSCompat.jsRoundInt((distKm / 25.0) * 60.0),
            carbsG: 20
        )
    }

    @Test("Classifies relative wind angles cleanly")
    func windAngleClassification() {
        #expect(RouteConditionsEngine.classifySectorWind(windSpeedKmH: 4, relativeAngleDeg: 0) == .calm)
        #expect(RouteConditionsEngine.classifySectorWind(windSpeedKmH: 20, relativeAngleDeg: 0) == .headwind)
        #expect(RouteConditionsEngine.classifySectorWind(windSpeedKmH: 20, relativeAngleDeg: 50) == .crossHeadwind)
        #expect(RouteConditionsEngine.classifySectorWind(windSpeedKmH: 20, relativeAngleDeg: 90) == .crosswind)
        #expect(RouteConditionsEngine.classifySectorWind(windSpeedKmH: 20, relativeAngleDeg: -125) == .crossTailwind)
        #expect(RouteConditionsEngine.classifySectorWind(windSpeedKmH: 20, relativeAngleDeg: 175) == .tailwind)
        #expect(RouteConditionsEngine.normalizeSignedAngleDeg(270) == -90)
    }

    @Test("65 km out-and-back climbing into headwind flags tough first half and estimates slower net time")
    func sixtyFiveKmOutAndBackWindClimb() throws {
        let sectors: [RouteSectorForecast] = [
            makeSector(index: 0, startKm: 0, endKm: 8.1, effectiveHeadwindKmH: 22, gradePct: 0.5, elevationGainM: 40, estimatedSpeedKmH: 17.0),
            makeSector(index: 1, startKm: 8.1, endKm: 16.2, effectiveHeadwindKmH: 22, gradePct: 0.5, elevationGainM: 40, estimatedSpeedKmH: 16.8),
            makeSector(index: 2, startKm: 16.2, endKm: 24.4, effectiveHeadwindKmH: 21, gradePct: 0.6, elevationGainM: 45, estimatedSpeedKmH: 16.5),
            makeSector(index: 3, startKm: 24.4, endKm: 32.5, effectiveHeadwindKmH: 21, gradePct: 0.5, elevationGainM: 35, estimatedSpeedKmH: 17.2),
            makeSector(index: 4, startKm: 32.5, endKm: 40.6, effectiveHeadwindKmH: -21, gradePct: -0.5, elevationGainM: 0, estimatedSpeedKmH: 31.0),
            makeSector(index: 5, startKm: 40.6, endKm: 48.8, effectiveHeadwindKmH: -21, gradePct: -0.6, elevationGainM: 0, estimatedSpeedKmH: 31.5),
            makeSector(index: 6, startKm: 48.8, endKm: 56.9, effectiveHeadwindKmH: -22, gradePct: -0.5, elevationGainM: 0, estimatedSpeedKmH: 31.0),
            makeSector(index: 7, startKm: 56.9, endKm: 65.0, effectiveHeadwindKmH: -22, gradePct: -0.5, elevationGainM: 0, estimatedSpeedKmH: 30.8),
        ]

        let summary = RouteConditionsEngine.summarizeRouteConditions(
            sectors: sectors,
            targetSpeedKmH: 25.0,
            routeShape: .outAndBack,
            calmerWindowHint: CalmerWindowHint(
                shiftHours: -2,
                recommendedDepartureHHMM: "07:00",
                windDropKmH: 8.0,
                avgWindNowKmH: 22.0,
                avgWindAltKmH: 14.0
            )
        )

        #expect(summary.plannedTotalMovingMin == 156)
        #expect(summary.estimatedTotalMovingMin >= 175)
        #expect(summary.netTimeDeltaMin >= 19)
        #expect(summary.estimatedAvgSpeedKmH < 23.0)

        let stretch = try #require(summary.toughestStretch)
        #expect(stretch.phase == .firstHalf)
        #expect(stretch.hasStackedClimbAndWind == true)
        #expect(stretch.hasReliefLater == true)
        #expect(stretch.severity == .heavy)
        #expect(stretch.elevationGainM == 160)

        let copyEn = try #require(RouteConditionsEngine.buildWindTerrainAlertCopy(summary: summary, targetSpeedKmH: 25.0, lang: .en))
        #expect(copyEn.headline.contains("Tough first half"))
        #expect(copyEn.detail.contains("+160 m"))
        #expect(copyEn.calmerWindowNote?.contains("07:00") == true)

        let copyFr = try #require(RouteConditionsEngine.buildWindTerrainAlertCopy(summary: summary, targetSpeedKmH: 25.0, lang: .fr))
        #expect(copyFr.headline.contains("Début exigeant"))
        #expect(copyFr.estimationNote.contains("Estimation"))
    }

    @Test("Mild breezy ride produces no alert")
    func mildBreezeStaysQuiet() {
        let sectors: [RouteSectorForecast] = [
            makeSector(index: 0, startKm: 0, endKm: 10, effectiveHeadwindKmH: 7, gradePct: 0.1, elevationGainM: 10, estimatedSpeedKmH: 23.8, windSpeedKmH: 8),
            makeSector(index: 1, startKm: 10, endKm: 20, effectiveHeadwindKmH: 6, gradePct: 0.0, elevationGainM: 5, estimatedSpeedKmH: 24.0, windSpeedKmH: 8),
            makeSector(index: 2, startKm: 20, endKm: 30, effectiveHeadwindKmH: -6, gradePct: -0.1, elevationGainM: 0, estimatedSpeedKmH: 26.2, windSpeedKmH: 8),
        ]
        let summary = RouteConditionsEngine.summarizeRouteConditions(
            sectors: sectors,
            targetSpeedKmH: 25.0,
            routeShape: .outAndBack
        )
        #expect(RouteConditionsEngine.buildWindTerrainAlertCopy(summary: summary, targetSpeedKmH: 25.0, lang: .en) == nil)
    }
}
