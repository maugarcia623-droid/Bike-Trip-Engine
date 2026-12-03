import Foundation

public enum TourFatigueLevel: String, Codable, Sendable, Equatable {
    case fresh
    case moderate
    case high
}

public struct TourStageSummary: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var dayNumber: Int
    public var departureDate: String
    public var origin: String
    public var destination: String
    public var waypointCount: Int
    public var distanceKm: Double
    public var elevationGainM: Int
    public var startTime: String
    public var estimatedArrivalTime: String
    public var movingTimeMinutes: Int
    public var movingTimeFormatted: String
    public var bufferMinutes: Int
    public var totalKcal: Int
    public var totalCarbsGrams: Int
    public var legWatts: Int
    public var effectiveSpeedKmH: Double
    public var cumulativeDistanceKm: Double
    public var cumulativeElevationM: Int
    public var fatigueLevel: TourFatigueLevel
    public var overnightRecoveryMinutes: Int?
    public var overnightRecoveryFormatted: String?
}

public struct TourAggregateSummary: Codable, Sendable, Equatable {
    public var totalDays: Int
    public var totalDistanceKm: Double
    public var totalElevationM: Int
    public var totalMovingTimeMinutes: Int
    public var totalMovingTimeFormatted: String
    public var totalKcalBurn: Int
    public var totalCarbsGrams: Int
    public var batteryBudgetHours: Double
    public var originCity: String
    public var finalDestinationCity: String
    public var stages: [TourStageSummary]
}

public struct ExpeditionTotals: Codable, Sendable, Equatable {
    public var totalDays: Int
    public var totalDistanceKm: Double
    public var totalElevationM: Int
    public var originCity: String
    public var finalDestinationCity: String

    public init(
        totalDays: Int,
        totalDistanceKm: Double,
        totalElevationM: Int,
        originCity: String,
        finalDestinationCity: String
    ) {
        self.totalDays = totalDays
        self.totalDistanceKm = totalDistanceKm
        self.totalElevationM = totalElevationM
        self.originCity = originCity
        self.finalDestinationCity = finalDestinationCity
    }
}

public enum StageManagerEngine {
    public static func downsampleCoordinates(_ coords: [LatLon]?, maxPoints: Int = 450) -> [LatLon]? {
        guard let coords = coords else { return nil }
        if coords.count <= maxPoints { return coords }
        if maxPoints <= 0 { return [] }
        if maxPoints == 1 { return [coords[0]] }

        var sampled: [LatLon] = []
        sampled.reserveCapacity(maxPoints)
        let total = coords.count
        for i in 0..<maxPoints {
            let idx = min(total - 1, JSCompat.jsRoundInt(Double(i * (total - 1)) / Double(maxPoints - 1)))
            sampled.append(coords[idx])
        }
        return sampled
    }

    public static func addDaysToIso(_ dateStr: String?, days: Int = 1, now: Date = Date()) -> String {
        if let dateStr = dateStr, dateStr.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil {
            let parts = dateStr.split(separator: "-").compactMap { Int($0) }
            if parts.count == 3 {
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = TimeZone(secondsFromGMT: 0)!
                var comps = DateComponents()
                comps.year = parts[0]
                comps.month = parts[1]
                comps.day = parts[2] + days
                if let d = cal.date(from: comps) {
                    let c = cal.dateComponents([.year, .month, .day], from: d)
                    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
                }
            }
        }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let shifted = cal.date(byAdding: .day, value: days, to: now) ?? now
        let c = cal.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    public static func formatDurationHoursMins(_ totalMinutes: Double) -> String {
        let mins = max(0, JSCompat.jsRoundInt(totalMinutes))
        let h = mins / 60
        let m = mins % 60
        if h == 0 { return "\(m) min" }
        return "\(h) h \(String(format: "%02d", m)) min"
    }

    public static func extractCurrentStage(_ trip: TripProfile, dayNumber: Int, now: Date = Date()) -> TripStage {
        let existingStage = trip.stages?.first(where: { $0.dayNumber == dayNumber }) ?? {
            if let idx = trip.activeStageIndex, let stages = trip.stages, idx >= 0, idx < stages.count {
                return stages[idx]
            }
            return nil
        }()

        let cal = Calendar(identifier: .gregorian)
        let c = cal.dateComponents([.year, .month, .day], from: now)
        let fallbackDate = String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
        let departureDate = (trip.departureDate?.isEmpty == false) ? trip.departureDate! : (existingStage?.departureDate ?? fallbackDate)
        let departureTime = (trip.departureTime?.isEmpty == false) ? trip.departureTime! : (existingStage?.departureTime ?? "08:00")

        var targetMode = existingStage?.targetMode
        if let arrive = trip.arriveAtMode {
            targetMode = arrive ? "arrive" : "depart"
        }

        let stageId: String
        if let ex = existingStage, ex.dayNumber == dayNumber, !ex.id.isEmpty {
            stageId = ex.id
        } else if let ex = existingStage, !ex.id.isEmpty {
            stageId = ex.id
        } else {
            stageId = "stage-\(dayNumber)-\(Int(now.timeIntervalSince1970 * 1000))"
        }

        var routeCopy = trip.route
        routeCopy.coordinates = downsampleCoordinates(trip.route.coordinates)

        return TripStage(
            id: stageId,
            dayNumber: dayNumber,
            departureDate: departureDate,
            departureTime: departureTime,
            targetMode: targetMode,
            route: routeCopy,
            office: trip.office,
            weather: trip.weather,
            customChips: trip.customChips ?? [],
            accommodationNote: existingStage?.accommodationNote,
            pinnedAmenities: trip.pinnedAmenities ?? existingStage?.pinnedAmenities
        )
    }

    public static func resolveLiveStages(_ trip: TripProfile, now: Date = Date()) -> [TripStage] {
        guard let stages = trip.stages, !stages.isEmpty else {
            return [extractCurrentStage(trip, dayNumber: 1, now: now)]
        }

        let activeIdx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
        return stages.enumerated().map { idx, stage in
            if idx != activeIdx { return stage }
            let live = extractCurrentStage(trip, dayNumber: stage.dayNumber > 0 ? stage.dayNumber : (idx + 1), now: now)
            var updated = live
            if !stage.id.isEmpty { updated.id = stage.id }
            if let coords = trip.route.coordinates {
                updated.route.coordinates = coords
            }
            updated.accommodationNote = stage.accommodationNote ?? live.accommodationNote
            return updated
        }
    }

    public static func isWithinForecastHorizon(_ dateStr: String, now: Date = Date(), timeZone: TimeZone = TimeZone(identifier: "Europe/Paris") ?? .current) -> Bool {
        guard let target = JSCompat.parseYMDNoon(dateStr, timeZone: timeZone) else { return false }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let nowStart = cal.startOfDay(for: now)
        let targetStart = cal.startOfDay(for: target)
        let days = cal.dateComponents([.day], from: nowStart, to: targetStart).day ?? 999
        return days >= -2 && days <= 14
    }

    public static func getExpeditionTotals(_ trip: TripProfile, now: Date = Date()) -> ExpeditionTotals {
        let stages = resolveLiveStages(trip, now: now)
        var totalDistanceKm = 0.0
        var totalElevationM = 0.0

        for stage in stages {
            totalDistanceKm += stage.route.distanceKm
            totalElevationM += stage.route.elevationGainM ?? 0.0
        }

        let firstStage = stages.first
        let lastStage = stages.last

        return ExpeditionTotals(
            totalDays: stages.count,
            totalDistanceKm: JSCompat.roundTo(totalDistanceKm, decimals: 1),
            totalElevationM: JSCompat.jsRoundInt(totalElevationM),
            originCity: firstStage?.route.origin ?? "",
            finalDestinationCity: lastStage?.route.destination ?? ""
        )
    }

    // MARK: - Multi-Stage Switching, Adding, Removing & Aggregate Summary

    public static func switchActiveStage(_ trip: TripProfile, targetIndex: Int, now: Date = Date()) -> TripProfile {
        var stages: [TripStage] = (trip.stages?.isEmpty == false)
            ? trip.stages!
            : [extractCurrentStage(trip, dayNumber: 1, now: now)]

        let currentIdx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
        let currentDayNumber = stages[currentIdx].dayNumber > 0 ? stages[currentIdx].dayNumber : (currentIdx + 1)

        var currentSnapshot = extractCurrentStage(trip, dayNumber: currentDayNumber, now: now)
        if !stages[currentIdx].id.isEmpty {
            currentSnapshot.id = stages[currentIdx].id
        }
        currentSnapshot.accommodationNote = stages[currentIdx].accommodationNote ?? currentSnapshot.accommodationNote
        stages[currentIdx] = currentSnapshot

        let validTargetIndex = max(0, min(targetIndex, stages.count - 1))
        let targetStage = stages[validTargetIndex]

        var updated = trip
        updated.departureDate = targetStage.departureDate
        updated.departureTime = targetStage.departureTime
        updated.route = targetStage.route
        updated.office = targetStage.office
        updated.weather = targetStage.weather
        updated.customChips = targetStage.customChips
        if let mode = targetStage.targetMode {
            updated.arriveAtMode = (mode == "arrive")
        }
        updated.stages = stages
        updated.activeStageIndex = validTargetIndex
        updated.pinnedAmenities = targetStage.pinnedAmenities
        updated.updatedAt = ISO8601DateFormatter().string(from: now)
        return updated
    }

    public static func addNextStage(_ trip: TripProfile, now: Date = Date()) -> TripProfile {
        var stages: [TripStage]
        if let existing = trip.stages, !existing.isEmpty {
            stages = existing
            let currentIdx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
            let currentDayNumber = stages[currentIdx].dayNumber > 0 ? stages[currentIdx].dayNumber : (currentIdx + 1)
            var activeSnapshot = extractCurrentStage(trip, dayNumber: currentDayNumber, now: now)
            if !stages[currentIdx].id.isEmpty {
                activeSnapshot.id = stages[currentIdx].id
            }
            activeSnapshot.accommodationNote = stages[currentIdx].accommodationNote ?? activeSnapshot.accommodationNote
            stages[currentIdx] = activeSnapshot
        } else {
            stages = [extractCurrentStage(trip, dayNumber: 1, now: now)]
        }

        let previousStage = stages[stages.count - 1]
        let prevDestCoords = previousStage.route.destCoords ?? previousStage.route.coordinates?.last
        let nextDayNumber = stages.count + 1
        let previousDate = previousStage.departureDate.isEmpty ? (trip.departureDate ?? addDaysToIso(nil, days: 0, now: now)) : previousStage.departureDate
        let nextDepartureDate = addDaysToIso(previousDate, days: 1, now: now)
        let isAvailable = isWithinForecastHorizon(nextDepartureDate, now: now)

        let nextWeather: WeatherCondition = (nextDepartureDate != previousDate)
            ? WeatherCondition(
                source: "simulated",
                airDensityRho: 1.225,
                effectiveHeadwindKmH: 0,
                isBeyondForecastWindow: !isAvailable,
                isHeadwindActive: false,
                baseWindSpeedKmH: 10,
                windDirection: "calm",
                windDirectionDegrees: 240,
                temperatureC: previousStage.weather.temperatureC,
                precipitationRiskPercent: 10,
                estuaryGustKmH: 14,
                visibilityKm: 20
            )
            : previousStage.weather

        var newRoute = previousStage.route
        newRoute.origin = previousStage.route.destination ?? ""
        newRoute.destination = ""
        newRoute.originCoords = prevDestCoords
        newRoute.destCoords = nil
        newRoute.distanceKm = 45
        newRoute.elevationGainM = 200
        newRoute.elevationLossM = nil
        newRoute.elevationProfile = nil
        newRoute.terrainSummary = nil
        newRoute.surfaceBreakdown = nil
        newRoute.cueSheet = nil
        newRoute.coordinates = nil
        newRoute.waypoints = nil

        var newOffice = previousStage.office
        if newOffice.targetGateArrivalTime.isEmpty {
            newOffice.targetGateArrivalTime = "17:30"
        }

        let newStage = TripStage(
            id: "stage-\(nextDayNumber)-\(Int(now.timeIntervalSince1970 * 1000))",
            dayNumber: nextDayNumber,
            departureDate: nextDepartureDate,
            departureTime: previousStage.departureTime.isEmpty ? (trip.departureTime ?? "08:00") : previousStage.departureTime,
            targetMode: previousStage.targetMode ?? (trip.arriveAtMode == true ? "arrive" : "depart"),
            route: newRoute,
            office: newOffice,
            weather: nextWeather,
            customChips: previousStage.customChips,
            accommodationNote: nil
        )

        stages.append(newStage)
        let targetIndex = stages.count - 1

        var updated = trip
        updated.departureDate = newStage.departureDate
        updated.departureTime = newStage.departureTime
        updated.route = newStage.route
        updated.office = newStage.office
        updated.weather = newStage.weather
        updated.customChips = newStage.customChips
        if let mode = newStage.targetMode {
            updated.arriveAtMode = (mode == "arrive")
        }
        updated.stages = stages
        updated.activeStageIndex = targetIndex
        updated.pinnedAmenities = nil
        updated.updatedAt = ISO8601DateFormatter().string(from: now)
        return updated
    }

    public static func removeStage(_ trip: TripProfile, indexToRemove: Int, now: Date = Date()) -> TripProfile {
        guard var stages = trip.stages, stages.count > 1,
              indexToRemove >= 0, indexToRemove < stages.count else {
            return trip
        }

        let currentIdx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
        if currentIdx != indexToRemove {
            let currentDayNumber = stages[currentIdx].dayNumber > 0 ? stages[currentIdx].dayNumber : (currentIdx + 1)
            var activeSnapshot = extractCurrentStage(trip, dayNumber: currentDayNumber, now: now)
            if !stages[currentIdx].id.isEmpty {
                activeSnapshot.id = stages[currentIdx].id
            }
            activeSnapshot.accommodationNote = stages[currentIdx].accommodationNote ?? activeSnapshot.accommodationNote
            stages[currentIdx] = activeSnapshot
        }

        stages.remove(at: indexToRemove)
        let renumbered: [TripStage] = stages.enumerated().map { idx, st in
            var copy = st
            copy.dayNumber = idx + 1
            return copy
        }

        let nextIdx = max(0, min(indexToRemove < currentIdx ? currentIdx - 1 : currentIdx, renumbered.count - 1))
        let nextStage = renumbered[nextIdx]

        var updated = trip
        updated.departureDate = nextStage.departureDate
        updated.departureTime = nextStage.departureTime
        updated.route = nextStage.route
        updated.office = nextStage.office
        updated.weather = nextStage.weather
        updated.customChips = nextStage.customChips
        if let mode = nextStage.targetMode {
            updated.arriveAtMode = (mode == "arrive")
        }
        updated.stages = renumbered
        updated.activeStageIndex = nextIdx
        updated.pinnedAmenities = nextStage.pinnedAmenities
        updated.updatedAt = ISO8601DateFormatter().string(from: now)
        return updated
    }

    private static func calendarDaysBetween(_ isoA: String, _ isoB: String) -> Int {
        guard let a = JSCompat.parseYMDNoon(isoA, timeZone: TimeZone(secondsFromGMT: 0)!),
              let b = JSCompat.parseYMDNoon(isoB, timeZone: TimeZone(secondsFromGMT: 0)!) else {
            return 1
        }
        let days = Int(((b.timeIntervalSince1970 - a.timeIntervalSince1970) / 86400.0).rounded())
        return max(1, days)
    }

    public static func getTourAggregateSummary(
        _ trip: TripProfile,
        lang: CadenceLang = .en,
        ftpWatts: Double? = nil,
        now: Date = Date()
    ) -> TourAggregateSummary {
        let stages = resolveLiveStages(trip, now: now)
        var totalDistanceKm = 0.0
        var totalElevationM = 0.0
        var totalMovingTimeMinutes = 0
        var totalKcalBurn = 0
        var totalCarbsGrams = 0
        var cumulativeWorkKj = 0.0
        var totalElapsedMinutesWithBuffers = 0

        var stageSummaries: [TourStageSummary] = []

        for (i, stage) in stages.enumerated() {
            let physics = PhysicsEngine.calculatePhysics(
                physics: trip.physics,
                route: stage.route,
                weather: stage.weather,
                lang: lang,
                ftpOverride: ftpWatts
            )

            var stageTripProxy = trip
            stageTripProxy.customChips = stage.customChips
            stageTripProxy.office = stage.office
            let extraBufferMinutes = ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: stageTripProxy)

            let timeline = TimelineEngine.calculateReverseTimeline(
                route: stage.route,
                office: stage.office,
                weather: stage.weather,
                tripTag: trip.tag,
                destinationName: stage.route.destination ?? "",
                lang: lang,
                extraBufferMinutes: Int(extraBufferMinutes.rounded()),
                customChips: stage.customChips,
                physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                    effectiveSpeedKmH: physics.effectiveSpeedKmH,
                    calmSpeedKmH: physics.calmSpeedKmH,
                    arriveAtMode: stage.targetMode != nil ? (stage.targetMode == "arrive") : trip.arriveAtMode,
                    departureTime: stage.departureTime,
                    movingTimeSeconds: physics.movingTimeSeconds,
                    pinnedAmenities: stage.pinnedAmenities,
                    isMultiDayTour: stages.count > 1
                )
            )

            let distKm = JSCompat.roundTo(stage.route.distanceKm, decimals: 1)
            let elevM = JSCompat.jsRoundInt(stage.route.elevationGainM ?? 0)
            let movingMins = max(1, JSCompat.jsRoundInt(physics.movingTimeSeconds / 60.0))

            totalDistanceKm += distKm
            totalElevationM += Double(elevM)
            totalMovingTimeMinutes += movingMins
            totalKcalBurn += JSCompat.jsRoundInt(physics.totalKcalBurn)
            totalCarbsGrams += JSCompat.jsRoundInt(physics.totalCarbsBurnedGrams)
            cumulativeWorkKj += physics.totalWorkKj
            totalElapsedMinutesWithBuffers += movingMins + timeline.bufferMinutes

            let startTime = timeline.hardDepartureTime.isEmpty ? (stage.departureTime.isEmpty ? "08:00" : stage.departureTime) : timeline.hardDepartureTime
            let estimatedArrivalTime = timeline.gateArrivalTime.isEmpty ? "17:00" : timeline.gateArrivalTime

            var overnightRecoveryMinutes: Int? = nil
            var overnightRecoveryFormatted: String? = nil
            if i > 0 {
                let prevSummary = stageSummaries[i - 1]
                let daySpan = calendarDaysBetween(prevSummary.departureDate, stage.departureDate)
                let prevArrMins = TimelineEngine.parseHHMM(prevSummary.estimatedArrivalTime)
                let currStartMins = TimelineEngine.parseHHMM(startTime)
                let rawRecovery = daySpan * 1440 + currStartMins - prevArrMins
                let validRecovery = rawRecovery > 0 ? rawRecovery : (1440 + currStartMins - prevArrMins)
                let clamped = max(60, validRecovery)
                overnightRecoveryMinutes = clamped
                overnightRecoveryFormatted = formatDurationHoursMins(Double(clamped))
            }

            let cumHours = Double(totalMovingTimeMinutes) / 60.0
            let fatigueLevel: TourFatigueLevel
            if cumHours > 7.5 || cumulativeWorkKj > 4200 || (i >= 2 && cumHours > 5.5) {
                fatigueLevel = .high
            } else if cumHours >= 3.2 || i >= 1 {
                fatigueLevel = .moderate
            } else {
                fatigueLevel = .fresh
            }

            stageSummaries.append(TourStageSummary(
                id: stage.id,
                dayNumber: stage.dayNumber > 0 ? stage.dayNumber : (i + 1),
                departureDate: stage.departureDate,
                origin: stage.route.origin ?? "",
                destination: stage.route.destination ?? "",
                waypointCount: stage.route.waypoints?.count ?? 0,
                distanceKm: distKm,
                elevationGainM: elevM,
                startTime: startTime,
                estimatedArrivalTime: estimatedArrivalTime,
                movingTimeMinutes: movingMins,
                movingTimeFormatted: formatDurationHoursMins(Double(movingMins)),
                bufferMinutes: timeline.bufferMinutes,
                totalKcal: JSCompat.jsRoundInt(physics.totalKcalBurn),
                totalCarbsGrams: JSCompat.jsRoundInt(physics.totalCarbsBurnedGrams),
                legWatts: JSCompat.jsRoundInt(physics.legWatts),
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                cumulativeDistanceKm: JSCompat.roundTo(totalDistanceKm, decimals: 1),
                cumulativeElevationM: JSCompat.jsRoundInt(totalElevationM),
                fatigueLevel: fatigueLevel,
                overnightRecoveryMinutes: overnightRecoveryMinutes,
                overnightRecoveryFormatted: overnightRecoveryFormatted
            ))
        }

        return TourAggregateSummary(
            totalDays: stages.count,
            totalDistanceKm: JSCompat.roundTo(totalDistanceKm, decimals: 1),
            totalElevationM: JSCompat.jsRoundInt(totalElevationM),
            totalMovingTimeMinutes: totalMovingTimeMinutes,
            totalMovingTimeFormatted: formatDurationHoursMins(Double(totalMovingTimeMinutes)),
            totalKcalBurn: totalKcalBurn,
            totalCarbsGrams: totalCarbsGrams,
            batteryBudgetHours: max(1.0, JSCompat.roundTo(Double(totalElapsedMinutesWithBuffers) / 60.0, decimals: 1)),
            originCity: stageSummaries.first?.origin ?? "",
            finalDestinationCity: stageSummaries.last?.destination ?? "",
            stages: stageSummaries
        )
    }
}
