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
    public let riderSpecs: RiderBikeSpecs
    public let lang: CadenceLang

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
    public var selectedAmenityCategory: AmenityCategory?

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
        self.riderSpecs = appState.riderSpecs
        self.lang = appState.lang
        self.appState = appState
        self.offlineManager = OfflineVectorPackManager(
            tileStorage: MapLibreOfflineTileStorageClient()
        )
    }

    // MARK: - Reactive CadenceCore Computations

    public var physics: PhysicsCalculationResult {
        PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
    }

    public var timeline: ReverseTimelineCalculation {
        TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: 0,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: trip.departureDate,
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
            customDate: trip.departureDate,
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
            weather: trip.weather,
            solarPhase: visibility.rolloutPhase,
            lang: lang,
            options: KitAdvisorOptions(ridingSpeedKmH: physics.effectiveSpeedKmH)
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

    public var checklistItems: [ChecklistItem] {
        let base = RideReadinessEngine.buildEffectiveChecklist(
            trip,
            riderSpecs: riderSpecs,
            lang: lang
        )
        let checkedIds = Set(trip.checklist.filter(\.checked).map(\.id))
        return base.map { item in
            var copy = item
            if checkedIds.contains(item.id) {
                copy.checked = true
            }
            return copy
        }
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
            sectorForecast: nil,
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
        trip.departureTime = hhmm
        Task { await appState.saveTrip(trip) }
    }

    public func updateTargetSpeed(_ speedKmH: Double) {
        trip.route.targetSpeedKmH = speedKmH
        Task { await appState.saveTrip(trip) }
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
            trip.route.targetEffortWatts = max(90, (physics.baselineLegWatts).rounded())
        }
        Task { await appState.saveTrip(trip) }
    }

    public func updateTargetEffortWatts(_ watts: Double) {
        trip.route.pacingMode = "effort"
        trip.route.targetEffortWatts = max(60, watts)
        Task { await appState.saveTrip(trip) }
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
        Task { await appState.saveTrip(trip) }
    }

    public func toggleChecklistItem(_ id: String) {
        var current = checklistItems
        if let idx = current.firstIndex(where: { $0.id == id }) {
            current[idx].checked.toggle()
        }
        trip.checklist = current
        Task { await appState.saveTrip(trip) }
    }

    public func resetChecklist() {
        var current = checklistItems
        for idx in current.indices {
            current[idx].checked = false
        }
        trip.checklist = current
        Task { await appState.saveTrip(trip) }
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
        }
    }
}
