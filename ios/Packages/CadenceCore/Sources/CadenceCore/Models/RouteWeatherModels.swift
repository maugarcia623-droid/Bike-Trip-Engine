import Foundation

public enum LoopDirection: String, Codable, Sendable, CaseIterable, Equatable {
    case clockwise
    case anticlockwise
    case outAndBack = "out-and-back"
    case linear
    case unknown
}

public enum LoopRecommendedDirection: String, Codable, Sendable, CaseIterable, Equatable {
    case forward
    case reverse
    case neutral
}

public enum RouteWeatherSource: String, Codable, Sendable, CaseIterable, Equatable {
    case live
    case planned
    case simulated
}

public enum RouteSectorWindCategory: String, Codable, Sendable, CaseIterable, Equatable {
    case headwind
    case crossHeadwind = "cross-headwind"
    case crosswind
    case crossTailwind = "cross-tailwind"
    case tailwind
    case calm
}

public enum RouteShapeKind: String, Codable, Sendable, CaseIterable, Equatable {
    case outAndBack = "out-and-back"
    case loop
    case pointToPoint = "point-to-point"
}

public enum ToughestStretchPhase: String, Codable, Sendable, CaseIterable, Equatable {
    case firstHalf = "first-half"
    case secondHalf = "second-half"
    case midRide = "mid-ride"
    case mostOfRide = "most-of-ride"
}

public enum WindTerrainAlertSeverity: String, Codable, Sendable, CaseIterable, Equatable {
    case none
    case notable
    case heavy
}

public struct CalmerWindowHint: Codable, Sendable, Equatable {
    public var shiftHours: Int
    public var recommendedDepartureHHMM: String
    public var windDropKmH: Double
    public var avgWindNowKmH: Double
    public var avgWindAltKmH: Double

    public init(
        shiftHours: Int,
        recommendedDepartureHHMM: String,
        windDropKmH: Double,
        avgWindNowKmH: Double,
        avgWindAltKmH: Double
    ) {
        self.shiftHours = shiftHours
        self.recommendedDepartureHHMM = recommendedDepartureHHMM
        self.windDropKmH = windDropKmH
        self.avgWindNowKmH = avgWindNowKmH
        self.avgWindAltKmH = avgWindAltKmH
    }
}

public struct ToughestStretchSummary: Codable, Sendable, Equatable {
    public var startKm: Double
    public var endKm: Double
    public var distanceKm: Double
    public var phase: ToughestStretchPhase
    public var elevationGainM: Int
    public var avgGradePct: Double
    public var avgHeadwindKmH: Double
    public var estimatedSpeedKmH: Double
    public var speedDropKmH: Double
    public var extraMinutes: Int
    public var hasStackedClimbAndWind: Bool
    public var hasReliefLater: Bool
    public var reliefSpeedKmH: Double?
    public var severity: WindTerrainAlertSeverity

    public init(
        startKm: Double,
        endKm: Double,
        distanceKm: Double,
        phase: ToughestStretchPhase,
        elevationGainM: Int,
        avgGradePct: Double,
        avgHeadwindKmH: Double,
        estimatedSpeedKmH: Double,
        speedDropKmH: Double,
        extraMinutes: Int,
        hasStackedClimbAndWind: Bool,
        hasReliefLater: Bool,
        reliefSpeedKmH: Double? = nil,
        severity: WindTerrainAlertSeverity
    ) {
        self.startKm = startKm
        self.endKm = endKm
        self.distanceKm = distanceKm
        self.phase = phase
        self.elevationGainM = elevationGainM
        self.avgGradePct = avgGradePct
        self.avgHeadwindKmH = avgHeadwindKmH
        self.estimatedSpeedKmH = estimatedSpeedKmH
        self.speedDropKmH = speedDropKmH
        self.extraMinutes = extraMinutes
        self.hasStackedClimbAndWind = hasStackedClimbAndWind
        self.hasReliefLater = hasReliefLater
        self.reliefSpeedKmH = reliefSpeedKmH
        self.severity = severity
    }
}

public struct RouteConditionsSummary: Codable, Sendable, Equatable {
    public var estimatedTotalMovingMin: Int
    public var plannedTotalMovingMin: Int
    public var netTimeDeltaMin: Int
    public var estimatedAvgSpeedKmH: Double
    public var routeShape: RouteShapeKind
    public var toughestStretch: ToughestStretchSummary?
    public var calmerWindowHint: CalmerWindowHint?

    public init(
        estimatedTotalMovingMin: Int,
        plannedTotalMovingMin: Int,
        netTimeDeltaMin: Int,
        estimatedAvgSpeedKmH: Double,
        routeShape: RouteShapeKind,
        toughestStretch: ToughestStretchSummary? = nil,
        calmerWindowHint: CalmerWindowHint? = nil
    ) {
        self.estimatedTotalMovingMin = estimatedTotalMovingMin
        self.plannedTotalMovingMin = plannedTotalMovingMin
        self.netTimeDeltaMin = netTimeDeltaMin
        self.estimatedAvgSpeedKmH = estimatedAvgSpeedKmH
        self.routeShape = routeShape
        self.toughestStretch = toughestStretch
        self.calmerWindowHint = calmerWindowHint
    }
}

public struct WindTerrainAlertCopy: Codable, Sendable, Equatable {
    public var headline: String
    public var shortTitle: String
    public var detail: String
    public var pacingTip: String
    public var calmerWindowNote: String?
    public var estimationNote: String

    public init(
        headline: String,
        shortTitle: String,
        detail: String,
        pacingTip: String,
        calmerWindowNote: String? = nil,
        estimationNote: String
    ) {
        self.headline = headline
        self.shortTitle = shortTitle
        self.detail = detail
        self.pacingTip = pacingTip
        self.calmerWindowNote = calmerWindowNote
        self.estimationNote = estimationNote
    }
}

public struct RouteSectorForecast: Codable, Sendable, Equatable {
    public var index: Int
    public var startKm: Double
    public var endKm: Double
    public var distanceKm: Double
    public var lat: Double
    public var lon: Double
    public var bearingDeg: Double
    public var etaHHMM: String
    public var temperatureC: Double
    public var windChillC: Double
    public var windSpeedKmH: Double
    public var windDirectionDegrees: Double
    public var windCardinal: String
    public var effectiveHeadwindKmH: Double
    public var gradePct: Double?
    public var elevationGainM: Int?
    public var relativeWindAngleDeg: Double?
    public var windCategory: RouteSectorWindCategory?
    public var estimatedSpeedKmH: Double?
    public var estimatedDurationMin: Int?
    public var precipitationRiskPercent: Double
    public var visibilityKm: Double
    public var airDensityRho: Double
    public var legWatts: Int
    public var aeroPenaltyWatts: Int
    public var effectiveSpeedKmH: Double
    public var durationMin: Int
    public var carbsG: Int

    public init(
        index: Int,
        startKm: Double,
        endKm: Double,
        distanceKm: Double,
        lat: Double,
        lon: Double,
        bearingDeg: Double,
        etaHHMM: String,
        temperatureC: Double,
        windChillC: Double,
        windSpeedKmH: Double,
        windDirectionDegrees: Double,
        windCardinal: String,
        effectiveHeadwindKmH: Double,
        gradePct: Double? = nil,
        elevationGainM: Int? = nil,
        relativeWindAngleDeg: Double? = nil,
        windCategory: RouteSectorWindCategory? = nil,
        estimatedSpeedKmH: Double? = nil,
        estimatedDurationMin: Int? = nil,
        precipitationRiskPercent: Double,
        visibilityKm: Double,
        airDensityRho: Double,
        legWatts: Int,
        aeroPenaltyWatts: Int,
        effectiveSpeedKmH: Double,
        durationMin: Int,
        carbsG: Int
    ) {
        self.index = index
        self.startKm = startKm
        self.endKm = endKm
        self.distanceKm = distanceKm
        self.lat = lat
        self.lon = lon
        self.bearingDeg = bearingDeg
        self.etaHHMM = etaHHMM
        self.temperatureC = temperatureC
        self.windChillC = windChillC
        self.windSpeedKmH = windSpeedKmH
        self.windDirectionDegrees = windDirectionDegrees
        self.windCardinal = windCardinal
        self.effectiveHeadwindKmH = effectiveHeadwindKmH
        self.gradePct = gradePct
        self.elevationGainM = elevationGainM
        self.relativeWindAngleDeg = relativeWindAngleDeg
        self.windCategory = windCategory
        self.estimatedSpeedKmH = estimatedSpeedKmH
        self.estimatedDurationMin = estimatedDurationMin
        self.precipitationRiskPercent = precipitationRiskPercent
        self.visibilityKm = visibilityKm
        self.airDensityRho = airDensityRho
        self.legWatts = legWatts
        self.aeroPenaltyWatts = aeroPenaltyWatts
        self.effectiveSpeedKmH = effectiveSpeedKmH
        self.durationMin = durationMin
        self.carbsG = carbsG
    }
}

public struct LoopDirectionComparison: Codable, Sendable, Equatable {
    public var isLoop: Bool
    public var forwardOrientation: LoopDirection
    public var recommendedDirection: LoopRecommendedDirection
    public var forwardTotalMin: Int
    public var reverseTotalMin: Int
    public var forwardAvgWatts: Int
    public var reverseAvgWatts: Int
    public var minutesSaved: Int
    public var wattsSaved: Int

    public init(
        isLoop: Bool,
        forwardOrientation: LoopDirection,
        recommendedDirection: LoopRecommendedDirection,
        forwardTotalMin: Int,
        reverseTotalMin: Int,
        forwardAvgWatts: Int,
        reverseAvgWatts: Int,
        minutesSaved: Int,
        wattsSaved: Int
    ) {
        self.isLoop = isLoop
        self.forwardOrientation = forwardOrientation
        self.recommendedDirection = recommendedDirection
        self.forwardTotalMin = forwardTotalMin
        self.reverseTotalMin = reverseTotalMin
        self.forwardAvgWatts = forwardAvgWatts
        self.reverseAvgWatts = reverseAvgWatts
        self.minutesSaved = minutesSaved
        self.wattsSaved = wattsSaved
    }
}

public struct RouteWeatherAnalysis: Codable, Sendable, Equatable {
    public var sectors: [RouteSectorForecast]
    public var loopComparison: LoopDirectionComparison
    public var coldestSector: RouteSectorForecast
    public var wettestSector: RouteSectorForecast
    public var worstCaseWeather: WeatherCondition
    public var coldestSectorLabel: String
    public var source: RouteWeatherSource
    public var conditionsSummary: RouteConditionsSummary?

    public init(
        sectors: [RouteSectorForecast],
        loopComparison: LoopDirectionComparison,
        coldestSector: RouteSectorForecast,
        wettestSector: RouteSectorForecast,
        worstCaseWeather: WeatherCondition,
        coldestSectorLabel: String,
        source: RouteWeatherSource,
        conditionsSummary: RouteConditionsSummary? = nil
    ) {
        self.sectors = sectors
        self.loopComparison = loopComparison
        self.coldestSector = coldestSector
        self.wettestSector = wettestSector
        self.worstCaseWeather = worstCaseWeather
        self.coldestSectorLabel = coldestSectorLabel
        self.source = source
        self.conditionsSummary = conditionsSummary
    }
}
