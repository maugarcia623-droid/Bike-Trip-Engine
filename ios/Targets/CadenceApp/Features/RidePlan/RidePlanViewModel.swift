import Foundation
import SwiftUI
import Observation
import CadenceCore
import CadenceServices
import CadenceMap
import CadenceDesignSystem

public enum RidePlanTab: String, Identifiable, CaseIterable, Sendable {
    case schedule
    case fuel
    case weather

    public var id: String { rawValue }
}

@Observable
@MainActor
public final class RidePlanViewModel {
    public var trip: TripProfile
    public var riderSpecs: RiderBikeSpecs { appState.riderSpecs }
    public var lang: CadenceLang { appState.lang }

    private let appState: CadenceAppState
    private let offlineManager: OfflineVectorPackManager

    // MARK: - UI State
    public var selectedTab: RidePlanTab = .schedule
    public var scrubDistanceKm: Double?
    public var selectedAmenityId: String?
    public var selectedSurfaceSegmentId: String?
    public var effortGuidedMode: Bool = true
    public var showPartnerSync: Bool = false
    public var showAllMapPOIs: Bool = false
    public var showElevationStrip: Bool = false
    public var cameraFitToken: Int = 1

    public var resupplyAmenities: [StageAmenity] = []
    public var isLoadingAmenities: Bool = false
    public var isSyncingWeather: Bool = false
    public var sectorForecast: RouteWeatherAnalysis?
    public var isLoadingSectorForecast: Bool = false
    public var selectedAmenityCategory: AmenityCategory?

    private var sectorForecastPacingSignature: String?
    private var debouncedPaceRefreshTask: Task<Void, Never>?

    public var offlineProgress: OfflineVectorPackProgress?
    public var offlineResult: OfflineVectorPackResult?
    public var isDownloadingOffline: Bool = false

    public var pendingRerouteAmenity: StageAmenity?
    public var splicedAmenityIds: Set<String> = []
    public var isReroutingAmenity: Bool = false
    public var rerouteStatusMessage: String?

    public var shareCodeURL: String?

    public init(trip: TripProfile, appState: CadenceAppState) {
        self.trip = trip
        self.appState = appState
        self.offlineManager = OfflineVectorPackManager(
            tileStorage: MapLibreOfflineTileStorageClient()
        )
    }

    // MARK: - Reactive CadenceCore Computations

    public var basePhysics: PhysicsCalculationResult {
        PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
    }

    private var currentPacingSignature: String {
        let mode = trip.route.pacingMode ?? "speed"
        let spd = Int((trip.route.targetSpeedKmH * 10.0).rounded())
        let watts = Int((trip.route.targetEffortWatts ?? 0).rounded())
        let dist = Int((trip.route.distanceKm * 10.0).rounded())
        let arrive = trip.arriveAtMode == false ? "dep" : "arr"
        let timeKey = trip.arriveAtMode == false
            ? (trip.departureTime ?? "")
            : trip.office.targetGateArrivalTime
        return "\(trip.id):\(mode):\(spd):\(watts):\(dist):\(arrive):\(timeKey):\(riderSpecs.activeBikeId)"
    }

    public var hasFreshSectorConditions: Bool {
        sectorForecast?.conditionsSummary != nil && sectorForecastPacingSignature == currentPacingSignature
    }

    public var physics: PhysicsCalculationResult {
        guard hasFreshSectorConditions else {
            return basePhysics
        }
        return RouteConditionsEngine.applySectorConditionsEstimate(
            base: basePhysics,
            summary: sectorForecast?.conditionsSummary
        )
    }

    public var isArriveAtMode: Bool {
        trip.arriveAtMode != false
    }

    public var extraBufferMinutes: Int {
        Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
    }

    public var activeStageDepartureDate: String? {
        guard let stages = trip.stages, !stages.isEmpty else { return trip.departureDate }
        let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
        return stages[idx].departureDate.isEmpty ? trip.departureDate : stages[idx].departureDate
    }

    public var timeline: ReverseTimelineCalculation {
        TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: extraBufferMinutes,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDepartureDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
    }

    public var nutritionPhases: [NutritionPhase] {
        let movingHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let options = RealFoodNutritionPlanOptions(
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
        )
        return NutritionEngine.getRealFoodNutritionPlan(
            departureTime: timeline.hardDepartureTime,
            lang: lang,
            options: options,
            riderSpecs: riderSpecs
        )
    }

    public var surfaceBreakdown: SurfaceBreakdown {
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        return SurfaceProfileEngine.computeSurfaceBreakdown(
            origin: trip.route.origin,
            destination: trip.route.destination,
            gpxFileName: trip.route.gpxFileName,
            distanceKm: trip.route.distanceKm,
            elevationGainM: trip.route.elevationGainM,
            elevationProfile: trip.route.elevationProfile,
            coordinates: trip.route.coordinates,
            waypoints: trip.route.waypoints,
            crr: activeBike.crr,
            tireWidthMm: activeBike.tireWidthMm,
            isTubeless: activeBike.isTubeless,
            riderWeightKg: riderSpecs.riderWeightKg,
            bikeWeightKg: activeBike.weightKg,
            luggageWeightKg: trip.physics.luggageWeightKg ?? trip.physics.gearWeightKg,
            customChips: trip.customChips ?? [],
            riderSpecs: riderSpecs
        )
    }

    public var visibility: RideVisibilityAnalysis {
        SolarVisibilityEngine.calculateRideVisibility(
            trip: trip,
            customDate: activeStageDepartureDate,
            customRolloutTime: timeline.hardDepartureTime,
            effectiveSpeedOverrideKmH: physics.effectiveSpeedKmH
        )
    }

    public var windInsight: HumanWindImpactResult {
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        return WindInsightsEngine.calculateTripWindInsight(
            distanceKm: trip.route.distanceKm,
            targetSpeedKmH: trip.route.targetSpeedKmH,
            riderWeightKg: riderSpecs.riderWeightKg,
            bikeWeightKg: activeBike.weightKg,
            cda: activeBike.cda,
            crr: activeBike.crr,
            windSpeedKmH: trip.weather.baseWindSpeedKmH,
            effectiveHeadwindKmH: trip.weather.effectiveHeadwindKmH,
            isHeadwindActive: trip.weather.isHeadwindActive,
            windDirection: trip.weather.windDirection,
            windFromDegrees: trip.weather.windDirectionDegrees,
            temperatureC: trip.weather.temperatureC,
            ftpWatts: riderSpecs.ftpWatts,
            lang: lang
        )
    }

    public var detectedClimbs: [DetectedClimb] {
        guard let profile = trip.route.elevationProfile, profile.count >= 3 else { return [] }
        return ClimbSplitsEngine.detectClimbs(
            profile,
            options: DetectClimbsOptions(lang: lang)
        )
    }

    public var kitRecommendation: KitRecommendation {
        KitAdvisor.getKitRecommendation(
            weather: sectorForecast?.worstCaseWeather ?? trip.weather,
            solarPhase: visibility.rolloutPhase,
            lang: lang,
            options: KitAdvisorOptions(
                ridingSpeedKmH: physics.effectiveSpeedKmH,
                coldestSectorLabel: sectorForecast?.coldestSectorLabel
            )
        )
    }

    public var waterGaps: WaterGapsSummary {
        OverpassWaterGapEngine.calculateWaterGaps(
            amenities: combinedAmenities,
            totalDistanceKm: trip.route.distanceKm,
            options: OverpassWaterGapEngine.WaterGapsOptions(
                sectorSpeedKmH: physics.effectiveSpeedKmH
            )
        )
    }

    public var combinedAmenities: [StageAmenity] {
        var map: [String: StageAmenity] = [:]
        for item in resupplyAmenities {
            map[item.id] = item
        }
        for pinned in trip.pinnedAmenities ?? [] {
            var copy = pinned
            copy.isPinned = true
            map[copy.id] = copy
        }
        return map.values.sorted { $0.routeKm < $1.routeKm }
    }

    public var checklistState: EffectiveChecklistState {
        RideReadinessEngine.buildEffectiveChecklistState(
            trip,
            riderSpecs: riderSpecs,
            lang: lang
        )
    }

    public var checklistItems: [ChecklistItem] {
        checklistState.items
    }

    public var rideBrief: RideBriefData {
        var enrichedTrip = trip
        enrichedTrip.route.surfaceBreakdown = surfaceBreakdown
        enrichedTrip.checklist = checklistItems
        return RideBriefEngine.buildRideBrief(
            trip: enrichedTrip,
            physics: physics,
            timeline: timeline,
            riderSpecs: riderSpecs,
            sectorForecast: sectorForecast,
            amenities: combinedAmenities,
            hasWaterScan: !resupplyAmenities.isEmpty,
            lang: lang
        )
    }

    public var readiness: RideReadinessResult {
        rideBrief.readiness
    }

    // MARK: - MapLibre State Bridge

    public func mapRenderState(for theme: CadenceMapTheme) -> MapRenderState {
        let coords = trip.route.coordinates ?? []
        let scrubHighlight: MapScrubHighlight? = scrubDistanceKm.flatMap { km in
            MapGeoJSONBuilder.interpolateScrubHighlight(
                routeCoordinates: coords,
                elevationProfile: trip.route.elevationProfile,
                atDistanceKm: km
            )
        }

        let visibleAmenities: [StageAmenity] = showAllMapPOIs
            ? combinedAmenities
            : combinedAmenities.filter { ($0.isPinned ?? false) || $0.id == selectedAmenityId }

        let pins: [MapResupplyPin] = visibleAmenities.map { amenity in
            let etaDetails = OverpassWaterGapEngine.calculateAmenityEtaDetails(
                departureTime: timeline.hardDepartureTime,
                routeKm: amenity.routeKm,
                effectiveSpeedKmH: physics.effectiveSpeedKmH
            )
            let verdict = OpeningHoursParser.evaluateOpeningHoursAtArrival(
                openingHours: amenity.openingHours,
                targetDateStr: trip.departureDate,
                arrivalTimeHHMM: etaDetails.etaHHMM,
                lang: lang
            )
            return MapResupplyPin(
                amenity: amenity,
                etaHHMM: etaDetails.etaHHMM,
                openStatus: verdict?.status ?? .unknown,
                isPinned: amenity.isPinned ?? false,
                isSelected: amenity.id == selectedAmenityId
            )
        }

        return MapRenderState(
            theme: theme,
            routeCoordinates: coords,
            surfaceSegments: surfaceBreakdown.segments,
            scrubHighlight: scrubHighlight,
            resupplyPins: pins,
            stageMarkers: MapRenderState.buildStageMarkers(from: trip),
            cameraFitToken: cameraFitToken
        )
    }

    // MARK: - Live Mutations & Async Actions

    public func updateDepartureTime(_ hhmm: String) {
        updateAnchorTime(hhmm)
    }

    public func setChronometryMode(arriveAt: Bool) {
        guard isArriveAtMode != arriveAt || trip.arriveAtMode == nil else { return }
        let solved = timeline
        trip.arriveAtMode = arriveAt
        if arriveAt {
            trip.office.targetGateArrivalTime = solved.gateArrivalTime
            trip.office.shiftStartTime = solved.shiftStartTime
        } else {
            trip.departureTime = solved.hardDepartureTime
        }
        Task {
            await appState.saveTrip(trip)
            await refreshRouteSectorForecast()
        }
    }

    public func updateAnchorTime(_ hhmm: String) {
        guard hhmm.contains(":") else { return }
        if isArriveAtMode {
            let baseGate = !trip.office.targetGateArrivalTime.isEmpty
                ? trip.office.targetGateArrivalTime
                : (!trip.office.shiftStartTime.isEmpty ? trip.office.shiftStartTime : "08:30")
            let baseShift = !trip.office.shiftStartTime.isEmpty ? trip.office.shiftStartTime : baseGate
            let delta = TimelineEngine.parseHHMM(hhmm) - TimelineEngine.parseHHMM(baseGate)
            trip.office.targetGateArrivalTime = hhmm
            trip.office.shiftStartTime = TimelineEngine.addMinutesToTime(baseShift, delta)
        } else {
            trip.departureTime = hhmm
        }
        Task {
            await appState.saveTrip(trip)
            await refreshRouteSectorForecast()
        }
    }

    public func nudgeAnchorTime(byMinutes delta: Int) {
        if isArriveAtMode {
            let baseGate = !trip.office.targetGateArrivalTime.isEmpty
                ? trip.office.targetGateArrivalTime
                : (!trip.office.shiftStartTime.isEmpty ? trip.office.shiftStartTime : "08:30")
            let baseShift = !trip.office.shiftStartTime.isEmpty ? trip.office.shiftStartTime : baseGate
            trip.office.targetGateArrivalTime = TimelineEngine.addMinutesToTime(baseGate, delta)
            trip.office.shiftStartTime = TimelineEngine.addMinutesToTime(baseShift, delta)
        } else {
            let baseDep = (trip.departureTime?.isEmpty == false)
                ? trip.departureTime!
                : timeline.hardDepartureTime
            trip.departureTime = TimelineEngine.addMinutesToTime(baseDep, delta)
        }
        Task {
            await appState.saveTrip(trip)
            await refreshRouteSectorForecast()
        }
    }

    public func updateTargetSpeed(_ speedKmH: Double) {
        trip.route.pacingMode = "speed"
        trip.route.targetSpeedKmH = max(10, min(45, speedKmH))
        scheduleDebouncedPaceRefresh(delayMs: 260)
    }

    public func updateGearWeightKg(_ kg: Double) {
        trip.physics.gearWeightKg = max(0, kg)
        trip.physics.luggageWeightKg = max(0, kg)
        Task { await appState.saveTrip(trip) }
    }

    public func updateTripArchetype(_ tag: String) {
        trip.tag = tag
        Task { await appState.saveTrip(trip) }
    }

    public func setPacingMode(_ mode: String) {
        trip.route.pacingMode = mode
        if mode == "effort" && (trip.route.targetEffortWatts ?? 0) <= 0 {
            trip.route.targetEffortWatts = max(90, basePhysics.baselineLegWatts.rounded())
        }
        scheduleDebouncedPaceRefresh(delayMs: 0)
    }

    public func updateTargetEffortWatts(_ watts: Double) {
        trip.route.pacingMode = "effort"
        trip.route.targetEffortWatts = max(60, min(450, watts))
        scheduleDebouncedPaceRefresh(delayMs: 260)
    }

    private func scheduleDebouncedPaceRefresh(delayMs: Int) {
        debouncedPaceRefreshTask?.cancel()
        debouncedPaceRefreshTask = Task { [weak self] in
            if delayMs > 0 {
                try? await Task.sleep(for: .milliseconds(delayMs))
            }
            guard !Task.isCancelled, let self else { return }
            await self.appState.saveTrip(self.trip)
            await self.refreshRouteSectorForecast()
        }
    }

    public func updateWeatherSimulation(
        tempC: Double? = nil,
        windSpeedKmH: Double? = nil,
        windDirection: String? = nil,
        rainRiskPct: Double? = nil
    ) {
        if let tempC { trip.weather.temperatureC = tempC }
        if let windSpeedKmH {
            trip.weather.baseWindSpeedKmH = windSpeedKmH
            trip.weather.estuaryGustKmH = (windSpeedKmH * 1.45).rounded()
        }
        if let windDirection {
            trip.weather.windDirection = windDirection
            trip.weather.isHeadwindActive = (windDirection == "headwind" || windDirection == "cross-headwind")
            let base = trip.weather.baseWindSpeedKmH
            switch windDirection {
            case "headwind": trip.weather.effectiveHeadwindKmH = base
            case "cross-headwind": trip.weather.effectiveHeadwindKmH = base * 0.65
            case "tailwind": trip.weather.effectiveHeadwindKmH = -base * 0.8
            default: trip.weather.effectiveHeadwindKmH = 0
            }
        }
        if let rainRiskPct { trip.weather.precipitationRiskPercent = rainRiskPct }
        trip.weather.source = "simulated"
        Task { await appState.saveTrip(trip) }
    }

    public func applyUpdatedTrip(_ updated: TripProfile, refreshSectorForecast: Bool = true) {
        self.trip = updated
        Task {
            await appState.saveTrip(updated)
            if refreshSectorForecast {
                await self.refreshRouteSectorForecast()
            }
        }
    }

    public func selectActiveBike(_ bikeId: String) {
        guard let bike = riderSpecs.bikes.first(where: { $0.id == bikeId }) else { return }
        var updatedSpecs = riderSpecs
        updatedSpecs.activeBikeId = bikeId
        appState.riderSpecs = updatedSpecs
        trip.physics.bikeWeightKg = bike.weightKg
        trip.physics.crr = bike.crr
        trip.physics.cda = bike.cda
        let tripSnapshot = trip
        let profileSnapshot = appState.userProfile
        Task {
            await appState.saveRiderSpecs(updatedSpecs, profile: profileSnapshot)
            await appState.saveTrip(tripSnapshot)
            await self.refreshRouteSectorForecast()
        }
    }

    public func fetchHourlyWeatherForShift(
        targetDate: String,
        targetTimeHHMM: String
    ) async -> TelemetryWeather? {
        let anchor = trip.route.originCoords
            ?? trip.route.coordinates?.first
            ?? LatLon(47.2184, -1.5536)
        let bearing = WeatherService.computeRouteBearing(coordinates: trip.route.coordinates)
        return try? await appState.weatherService.fetchHourlyWeather(
            lat: anchor.lat,
            lon: anchor.lon,
            targetDate: targetDate,
            targetTime: targetTimeHHMM,
            routeBearing: bearing
        )
    }

    public func syncLiveWeather() async {
        guard !isSyncingWeather else { return }
        isSyncingWeather = true
        defer { isSyncingWeather = false }

        let anchor = trip.route.coordinates?.first ?? LatLon(48.8566, 2.3522)
        let dateStr = trip.departureDate ?? ISO8601DateFormatter.string(
            from: Date(),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )
        let timeStr = timeline.hardDepartureTime

        if let telemetry = try? await appState.weatherService.fetchHourlyWeather(
            lat: anchor.lat,
            lon: anchor.lon,
            targetDate: dateStr,
            targetTime: timeStr
        ) {
            trip.weather = telemetry.toWeatherCondition(
                precipitationRiskPercent: trip.weather.precipitationRiskPercent
            )
            trip.weather.source = telemetry.source == .live ? "live" : "planned"
            await appState.saveTrip(trip)
            await refreshRouteSectorForecast()
        }
    }

    public func flipLoopDirection() {
        if let coords = trip.route.coordinates, coords.count >= 2 {
            trip.route.coordinates = coords.reversed()
        }
        if let profile = trip.route.elevationProfile, profile.count >= 2 {
            let total = trip.route.distanceKm
            trip.route.elevationProfile = profile.reversed().map { pt in
                ElevationProfilePoint(
                    distKm: max(0, total - pt.distKm),
                    eleM: pt.eleM,
                    gradePct: -pt.gradePct,
                    surfaceType: pt.surfaceType
                )
            }
        }
        cameraFitToken += 1
        Task {
            await appState.saveTrip(trip)
            await refreshRouteSectorForecast()
        }
    }

    public func toggleChecklistItem(_ id: String) {
        let state = checklistState
        var merged = state.items + state.hiddenSkipped
        if let idx = merged.firstIndex(where: { $0.id == id }) {
            merged[idx].checked.toggle()
        }
        trip.checklist = merged
        Task { await appState.saveTrip(trip) }
    }

    public func resetChecklist() {
        let state = checklistState
        var merged = state.items + state.hiddenSkipped
        for idx in merged.indices {
            merged[idx].checked = false
        }
        trip.checklist = merged
        Task { await appState.saveTrip(trip) }
    }

    public func skipChecklistItemForTrip(_ id: String) {
        var skipped = trip.skippedChecklistIds ?? []
        guard !skipped.contains(id) else { return }
        skipped.append(id)
        trip.skippedChecklistIds = skipped
        let snapshot = trip
        Task { await appState.saveTrip(snapshot) }
    }

    public func restoreSkippedChecklistItem(_ id: String) {
        var skipped = trip.skippedChecklistIds ?? []
        skipped.removeAll { $0 == id }
        trip.skippedChecklistIds = skipped
        let snapshot = trip
        Task { await appState.saveTrip(snapshot) }
    }

    public func markChecklistItemUnowned(_ id: String) {
        var updatedSpecs = riderSpecs
        var unowned = updatedSpecs.unownedChecklistIds ?? []
        guard !unowned.contains(id) else { return }
        unowned.append(id)
        updatedSpecs.unownedChecklistIds = unowned
        appState.riderSpecs = updatedSpecs
        let profileSnapshot = appState.userProfile
        Task { await appState.saveRiderSpecs(updatedSpecs, profile: profileSnapshot) }
    }

    public func restoreUnownedChecklistItem(_ id: String) {
        var updatedSpecs = riderSpecs
        var unowned = updatedSpecs.unownedChecklistIds ?? []
        unowned.removeAll { $0 == id }
        updatedSpecs.unownedChecklistIds = unowned
        appState.riderSpecs = updatedSpecs
        let profileSnapshot = appState.userProfile
        Task { await appState.saveRiderSpecs(updatedSpecs, profile: profileSnapshot) }
    }

    public func addCustomChecklistItem(label: String, critical: Bool, allRides: Bool) {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newItem = ChecklistItem(
            id: "custom-\(Int(Date().timeIntervalSince1970 * 1000))",
            label: trimmed,
            category: "gear",
            checked: false,
            critical: critical,
            isCustom: true,
            isGlobalCustom: allRides
        )
        if allRides {
            var updatedSpecs = riderSpecs
            var custom = updatedSpecs.customChecklistItems ?? []
            custom.append(newItem)
            updatedSpecs.customChecklistItems = custom
            appState.riderSpecs = updatedSpecs
            let profileSnapshot = appState.userProfile
            Task { await appState.saveRiderSpecs(updatedSpecs, profile: profileSnapshot) }
        } else {
            trip.checklist.append(newItem)
            let snapshot = trip
            Task { await appState.saveTrip(snapshot) }
        }
    }

    public func removeCustomChecklistItem(_ item: ChecklistItem) {
        if item.isGlobalCustom == true {
            var updatedSpecs = riderSpecs
            var custom = updatedSpecs.customChecklistItems ?? []
            custom.removeAll { $0.id == item.id }
            updatedSpecs.customChecklistItems = custom
            appState.riderSpecs = updatedSpecs
            let profileSnapshot = appState.userProfile
            Task { await appState.saveRiderSpecs(updatedSpecs, profile: profileSnapshot) }
        }
        trip.checklist.removeAll { $0.id == item.id }
        let snapshot = trip
        Task { await appState.saveTrip(snapshot) }
    }

    public func togglePinAmenity(_ amenity: StageAmenity) {
        var pinned = trip.pinnedAmenities ?? []
        if let idx = pinned.firstIndex(where: { $0.id == amenity.id }) {
            pinned.remove(at: idx)
            if pendingRerouteAmenity?.id == amenity.id {
                pendingRerouteAmenity = nil
            }
        } else {
            var copy = amenity
            copy.isPinned = true
            pinned.append(copy)
            if !splicedAmenityIds.contains(amenity.id) {
                pendingRerouteAmenity = copy
            }
        }
        trip.pinnedAmenities = pinned
        Task { await appState.saveTrip(trip) }
    }

    public func isAmenitySpliced(_ amenity: StageAmenity) -> Bool {
        splicedAmenityIds.contains(amenity.id)
    }

    public func spliceAmenityIntoRoute(_ amenity: StageAmenity) async {
        guard !isReroutingAmenity else { return }
        isReroutingAmenity = true
        rerouteStatusMessage = nil
        defer { isReroutingAmenity = false }

        let result = await appState.routingService.rerouteTripThroughAmenity(
            trip: trip,
            amenity: amenity,
            currentAmenities: combinedAmenities,
            lang: lang
        )
        trip = result.updatedTrip
        resupplyAmenities = result.updatedAmenities
        splicedAmenityIds.insert(amenity.id)
        if pendingRerouteAmenity?.id == amenity.id {
            pendingRerouteAmenity = nil
        }
        appState.activeTripAmenities = combinedAmenities
        cameraFitToken += 1
        let delta = String(format: "+%.1f km", max(0, result.actualDetourKm))
        rerouteStatusMessage = lang == .fr
            ? "\(amenity.name) ajouté au tracé (\(delta))"
            : "Spliced \(amenity.name) into route (\(delta))"
        await appState.saveTrip(trip)
    }

    public func removeAmenityDetour(_ amenity: StageAmenity) async {
        guard !isReroutingAmenity else { return }
        isReroutingAmenity = true
        rerouteStatusMessage = nil
        defer { isReroutingAmenity = false }

        let result = await appState.routingService.removeAmenityFromRoute(
            trip: trip,
            amenity: amenity,
            currentAmenities: combinedAmenities,
            unpin: false,
            lang: lang
        )
        trip = result.updatedTrip
        resupplyAmenities = result.updatedAmenities
        splicedAmenityIds.remove(amenity.id)
        appState.activeTripAmenities = combinedAmenities
        cameraFitToken += 1
        rerouteStatusMessage = lang == .fr
            ? "Détour vers \(amenity.name) retiré"
            : "Removed detour to \(amenity.name)"
        await appState.saveTrip(trip)
    }

    public func refreshRouteSectorForecast() async {
        guard let coords = trip.route.coordinates, coords.count >= 2 else {
            self.sectorForecast = nil
            return
        }
        isLoadingSectorForecast = true
        defer { isLoadingSectorForecast = false }

        let activeStage: TripStage? = {
            guard let stages = trip.stages, !stages.isEmpty else { return nil }
            let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
            return stages[idx]
        }()
        let targetDate = activeStage?.departureDate ?? trip.departureDate ?? ISO8601DateFormatter.string(
            from: Date(),
            timeZone: .current,
            formatOptions: [.withFullDate]
        )

        // Stable rollout seed based on basePhysics so updating sectorForecast never causes loops
        let seedRollout: String
        if trip.arriveAtMode == false, let dep = trip.departureTime, !dep.isEmpty {
            seedRollout = dep
        } else {
            let anchorStr = trip.ruleSettings?.anchorTimeHHMM ?? trip.office.targetGateArrivalTime
            let parts = anchorStr.split(separator: ":").compactMap { Int($0) }
            let h = parts.count > 0 ? parts[0] : 8
            let m = parts.count > 1 ? parts[1] : 30
            let anchorMin = h * 60 + m
            let baseMovingMin = Int((basePhysics.movingTimeSeconds / 60.0).rounded())
            let rolloutMin = JSCompat.posMod(anchorMin - baseMovingMin - extraBufferMinutes, 1440)
            seedRollout = String(format: "%02d:%02d", rolloutMin / 60, rolloutMin % 60)
        }

        let requestSignature = currentPacingSignature
        if let analysis = await appState.routeWeatherService.fetchRouteSectorForecast(
            trip: trip,
            targetDate: targetDate,
            departureTime: seedRollout,
            lang: lang,
            ftpWatts: riderSpecs.ftpWatts
        ) {
            if requestSignature == currentPacingSignature {
                self.sectorForecast = analysis
                self.sectorForecastPacingSignature = requestSignature
            }
        }
    }

    public func refreshCorridorAmenities() async {
        guard let coords = trip.route.coordinates, coords.count >= 2 else { return }
        isLoadingAmenities = true
        defer { isLoadingAmenities = false }
        if let found = try? await appState.overpassService.scanCorridorAmenities(
            coordinates: coords,
            totalDistanceKm: trip.route.distanceKm,
            stageId: trip.id,
            elevationProfile: trip.route.elevationProfile,
            lang: lang
        ) {
            self.resupplyAmenities = found
            appState.activeTripAmenities = combinedAmenities
        }
    }

    public func downloadOfflinePack(theme: CadenceMapTheme = .oledDark) async {
        guard !isDownloadingOffline else { return }
        isDownloadingOffline = true
        defer { isDownloadingOffline = false }

        do {
            let result = try await offlineManager.downloadOfflineReadyPack(
                for: trip,
                theme: theme,
                lang: lang,
                ftpWattsOverride: riderSpecs.ftpWatts
            ) { progress in
                Task { @MainActor in
                    self.offlineProgress = progress
                }
            }
            self.offlineResult = result
        } catch {
            // Keep UI calm; user can retry when back online
        }
    }

    public func createPartnerShareLink() async -> String? {
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        let sender = SenderBaseline(
            name: appState.userProfile.name ?? "Rider",
            riderWeightKg: riderSpecs.riderWeightKg,
            bikeWeightKg: activeBike.weightKg,
            luggageWeightKg: trip.physics.luggageWeightKg ?? trip.physics.gearWeightKg,
            cda: activeBike.cda,
            crr: activeBike.crr,
            ftpWatts: riderSpecs.ftpWatts,
            bikeName: activeBike.name,
            bikeCategory: activeBike.bikeCategory
        )
        let extras = PlanShareExtras(senderBaseline: sender)
        let result = await appState.planShareService.createShortShareURL(trip: trip, extras: extras)
        self.shareCodeURL = result.url.absoluteString
        return result.url.absoluteString
    }

    public func switchToStage(_ index: Int) {
        let updated = StageManagerEngine.switchActiveStage(trip, targetIndex: index)
        self.trip = updated
        self.scrubDistanceKm = nil
        self.selectedAmenityId = nil
        self.cameraFitToken += 1
        Task {
            await appState.saveTrip(updated)
            await refreshCorridorAmenities()
            await refreshRouteSectorForecast()
        }
    }
}
