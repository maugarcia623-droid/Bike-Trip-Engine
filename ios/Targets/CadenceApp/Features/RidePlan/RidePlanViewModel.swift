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
    public var cameraFitToken: Int = 1

    public var resupplyAmenities: [StageAmenity] = []
    public var isLoadingAmenities: Bool = false
    public var selectedAmenityCategory: AmenityCategory?

    public var offlineProgress: OfflineVectorPackProgress?
    public var offlineResult: OfflineVectorPackResult?
    public var isDownloadingOffline: Bool = false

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

    public var readiness: RideReadinessResult {
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        let items = checklistItems
        let checkedCount = items.filter(\.checked).count
        let criticalTotal = items.filter(\.critical).count
        let criticalChecked = items.filter { $0.critical && $0.checked }.count

        let input = RideReadinessInput(
            lang: lang,
            weather: ReadinessWeatherInput(
                rainRiskPct: trip.weather.precipitationRiskPercent,
                baseWindKmH: trip.weather.baseWindSpeedKmH,
                gustKmH: trip.weather.estuaryGustKmH,
                headwindKmH: trip.weather.effectiveHeadwindKmH ?? 0,
                feelsLikeC: Double(kitRecommendation.feelsLikeC)
            ),
            bike: ReadinessBikeInput(
                name: activeBike.name,
                category: activeBike.bikeCategory,
                tireWidthMm: activeBike.tireWidthMm ?? 38,
                isTubeless: activeBike.isTubeless
            ),
            terrain: ReadinessTerrainInput(
                hasSurfaceData: true,
                gravelPct: surfaceBreakdown.gravelPct,
                singletrackPct: surfaceBreakdown.singletrackPct,
                suitabilityLevel: surfaceBreakdown.suitability.overallLevel
            ),
            effort: ReadinessEffortInput(
                ftpPercent: physics.ftpPercent,
                movingHours: physics.movingTimeSeconds / 3600.0,
                powerZone: physics.powerZone,
                riderLevel: riderSpecs.riderLevel
            ),
            checklist: ReadinessChecklistInput(
                total: items.count,
                checked: checkedCount,
                criticalTotal: criticalTotal,
                criticalChecked: criticalChecked
            ),
            light: ReadinessLightInput(
                nightPercent: Double(visibility.nightPercent),
                twilightPercent: Double(visibility.twilightPercent)
            ),
            route: ReadinessRouteInput(
                worstSeverity: waterGaps.criticalGaps.isEmpty ? "clear" : "critical",
                issueCount: waterGaps.criticalGaps.count
            ),
            goStatus: physics.goStatus
        )
        return RideReadinessEngine.computeRideReadiness(input)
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

        let pins: [MapResupplyPin] = combinedAmenities.map { amenity in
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

    public func toggleChecklistItem(_ id: String) {
        var current = checklistItems
        if let idx = current.firstIndex(where: { $0.id == id }) {
            current[idx].checked.toggle()
        }
        trip.checklist = current
        Task { await appState.saveTrip(trip) }
    }

    public func togglePinAmenity(_ amenity: StageAmenity) {
        var pinned = trip.pinnedAmenities ?? []
        if let idx = pinned.firstIndex(where: { $0.id == amenity.id }) {
            pinned.remove(at: idx)
        } else {
            var copy = amenity
            copy.isPinned = true
            pinned.append(copy)
        }
        trip.pinnedAmenities = pinned
        Task { await appState.saveTrip(trip) }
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
        }
    }

    public func downloadOfflinePack() async {
        guard !isDownloadingOffline else { return }
        isDownloadingOffline = true
        defer { isDownloadingOffline = false }

        do {
            let result = try await offlineManager.downloadOfflineReadyPack(
                for: trip,
                theme: .tarmacLight,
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
}
