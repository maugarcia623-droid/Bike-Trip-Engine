import Foundation
import SwiftUI
import Observation
import CadenceCore
import CadenceServices
import CadenceMap

@Observable
@MainActor
public final class ConfiguratorViewModel {
    public var draft: TripProfile
    public var riderSpecs: RiderBikeSpecs
    public let lang: CadenceLang
    private let appState: CadenceAppState

    // Collapsible Sections
    public var isRouteOpen: Bool = true
    public var isStopsRulesOpen: Bool = false
    public var isFuelOpen: Bool = false
    public var isPhysicsOpen: Bool = false
    public var showMoreArchetypeChips: Bool = false
    public var showAdvancedPhysics: Bool = false

    // Routing & Autocomplete
    public var originQuery: String
    public var destQuery: String
    public var originSuggestions: [LocationSuggestion] = []
    public var destSuggestions: [LocationSuggestion] = []
    public var isRouting: Bool = false
    public var routingError: String?
    public var importFileError: String?
    public var cameraFitToken: Int = 1

    // Slicer Sheet
    public var showStageSlicerSheet: Bool = false
    public var slicerSeedDays: Int?
    public var autofillFeedback: Bool = false

    private var originSearchTask: Task<Void, Never>?
    private var destSearchTask: Task<Void, Never>?

    public init(trip: TripProfile, appState: CadenceAppState) {
        self.draft = trip
        self.riderSpecs = appState.riderSpecs
        self.lang = appState.lang
        self.appState = appState
        self.originQuery = trip.route.origin ?? ""
        self.destQuery = trip.route.destination ?? ""
    }

    // MARK: - Computed Properties

    public var archetype: RideArchetype {
        RideArchetype.fromTag(draft.tag, name: draft.name)
    }

    public var physics: PhysicsCalculationResult {
        PhysicsEngine.calculatePhysics(
            physics: draft.physics,
            route: draft.route,
            weather: draft.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
    }

    public var timeline: ReverseTimelineCalculation {
        let extraBuf = ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: draft)
        return TimelineEngine.calculateReverseTimeline(
            route: draft.route,
            office: draft.office,
            weather: draft.weather,
            tripTag: draft.tag,
            destinationName: draft.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: Int(extraBuf.rounded()),
            customChips: draft.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: draft.arriveAtMode,
                departureTime: draft.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: draft.ruleSettings,
                pinnedAmenities: draft.pinnedAmenities,
                departureDate: draft.departureDate,
                isMultiDayTour: (draft.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
    }

    public var tourSummary: TourAggregateSummary {
        StageManagerEngine.getTourAggregateSummary(
            draft,
            lang: lang,
            ftpWatts: riderSpecs.ftpWatts
        )
    }

    public var activeChipDefs: [ArchetypeChipDef] {
        ArchetypeChipsEngine.activeChipDefs(for: draft)
    }

    public var canSliceIntoMultiDay: Bool {
        let coordCount = draft.route.coordinates?.count ?? 0
        return coordCount >= 2 && (draft.route.distanceKm >= 20 || (draft.stages?.count ?? 0) > 1)
    }

    // MARK: - Archetype & Chips

    public func selectArchetype(_ mode: RideArchetype) {
        draft.tag = mode.storageTag
        if mode == .commute && draft.arriveAtMode == nil {
            draft.arriveAtMode = true
        }
    }

    public func toggleChip(_ chipId: String) {
        draft = ArchetypeChipsEngine.applyChipToggle(trip: draft, chipId: chipId)
    }

    public func updateRuleSetting(key: String, value: RuleSettingValue) {
        draft = ArchetypeChipsEngine.applyRuleSettingChange(trip: draft, key: key, value: value)
    }

    public func updateFuelPreference(_ preference: String) {
        riderSpecs.nutritionPreference = NutritionPreference(rawValue: preference) ?? .mixed
    }

    // MARK: - Location Search & Waypoints

    public func searchOrigin(_ query: String) {
        originQuery = query
        draft.route.origin = query
        originSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            originSuggestions = []
            return
        }
        originSearchTask = Task {
            try? await Task.sleep(for: .milliseconds(280))
            if Task.isCancelled { return }
            let results = (try? await appState.locationSearchService.searchLocationSuggestions(
                trimmed,
                options: SearchLocationOptions(lang: lang, limit: 5)
            )) ?? []
            if !Task.isCancelled {
                originSuggestions = results
            }
        }
    }

    public func searchDestination(_ query: String) {
        destQuery = query
        draft.route.destination = query
        destSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            destSuggestions = []
            return
        }
        destSearchTask = Task {
            try? await Task.sleep(for: .milliseconds(280))
            if Task.isCancelled { return }
            let results = (try? await appState.locationSearchService.searchLocationSuggestions(
                trimmed,
                options: SearchLocationOptions(lang: lang, limit: 5)
            )) ?? []
            if !Task.isCancelled {
                destSuggestions = results
            }
        }
    }

    public func selectOriginSuggestion(_ suggestion: LocationSuggestion) {
        originQuery = suggestion.name
        draft.route.origin = suggestion.name
        draft.route.originCoords = suggestion.coordinates
        originSuggestions = []
    }

    public func selectDestinationSuggestion(_ suggestion: LocationSuggestion) {
        destQuery = suggestion.name
        draft.route.destination = suggestion.name
        draft.route.destCoords = suggestion.coordinates
        destSuggestions = []
    }

    public func swapOriginDestination() {
        let oldOrigin = draft.route.origin
        let oldOriginCoords = draft.route.originCoords
        draft.route.origin = draft.route.destination
        draft.route.originCoords = draft.route.destCoords
        draft.route.destination = oldOrigin
        draft.route.destCoords = oldOriginCoords
        originQuery = draft.route.origin ?? ""
        destQuery = draft.route.destination ?? ""
        if let waypoints = draft.route.waypoints {
            draft.route.waypoints = waypoints.reversed()
        }
    }

    public func addWaypoint(at coord: LatLon) {
        let nextNum = (draft.route.waypoints?.count ?? 0) + 1
        let fallbackName = lang == .fr ? "Étape \(nextNum)" : "Via \(nextNum)"
        let wpId = "wp-\(UUID().uuidString.prefix(8).lowercased())"
        var list = draft.route.waypoints ?? []
        list.append(RouteWaypoint(id: wpId, name: fallbackName, coordinates: coord))
        draft.route.waypoints = list

        Task {
            let town = await appState.overnightFinderService.resolveCutTownName(
                lat: coord.lat,
                lon: coord.lon,
                lang: lang
            )
            if !town.isEmpty, var updated = draft.route.waypoints,
               let idx = updated.firstIndex(where: { $0.id == wpId }) {
                updated[idx].name = town
                draft.route.waypoints = updated
            }
        }
    }

    public func removeWaypoint(id: String) {
        draft.route.waypoints?.removeAll { $0.id == id }
    }

    public func moveWaypoint(id: String, direction: Int) {
        guard var list = draft.route.waypoints,
              let idx = list.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + direction
        guard target >= 0, target < list.count else { return }
        list.swapAt(idx, target)
        draft.route.waypoints = list
    }

    public func recalculateBikeRoute() async {
        let start = draft.route.originCoords ?? draft.route.coordinates?.first
        let end = draft.route.destCoords ?? draft.route.coordinates?.last
        guard let start, let end else {
            routingError = lang == .fr
                ? "Sélectionnez un départ et une arrivée pour calculer l'itinéraire."
                : "Select a start and destination to calculate the bike route."
            return
        }

        isRouting = true
        routingError = nil
        defer { isRouting = false }

        let viaParams: [RouteWaypointParam] = (draft.route.waypoints ?? []).compactMap { wp in
            guard let c = wp.coordinates else { return nil }
            return RouteWaypointParam(id: wp.id, name: wp.name, coordinates: c)
        }

        do {
            let calculated = try await appState.routingService.calculateAutoBikeRoute(
                originText: originQuery,
                destText: destQuery,
                originCoordsOverride: start,
                destCoordsOverride: end,
                waypoints: viaParams,
                lang: lang
            )

            draft.route.distanceKm = calculated.distanceKm
            draft.route.coordinates = calculated.coordinates
            draft.route.originCoords = start
            draft.route.destCoords = end
            draft.route.routeMode = "corridor"
            draft.route.cueSheet = calculated.cueSheet

            if let dem = await appState.elevationService.fetchDemElevationProfile(
                coordinates: calculated.coordinates,
                totalDistanceKm: calculated.distanceKm
            ) {
                draft.route.elevationGainM = Double(dem.elevationGainM)
                draft.route.elevationLossM = Double(dem.elevationLossM)
                draft.route.elevationProfile = dem.elevationProfile
            } else {
                draft.route.elevationGainM = Double(calculated.elevationGainM ?? 0)
            }
            cameraFitToken += 1
        } catch {
            routingError = error.localizedDescription
        }
    }

    // MARK: - Multi-Stage & Slicer

    public func selectStage(_ idx: Int) {
        draft = StageManagerEngine.switchActiveStage(draft, targetIndex: idx)
        originQuery = draft.route.origin ?? ""
        destQuery = draft.route.destination ?? ""
        cameraFitToken += 1
    }

    public func addNextStage() {
        draft = StageManagerEngine.addNextStage(draft)
        originQuery = draft.route.origin ?? ""
        destQuery = draft.route.destination ?? ""
        cameraFitToken += 1
    }

    public func removeStage(at idx: Int) {
        draft = StageManagerEngine.removeStage(draft, indexToRemove: idx)
        originQuery = draft.route.origin ?? ""
        destQuery = draft.route.destination ?? ""
        cameraFitToken += 1
    }

    public func openSlicer(days: Int? = nil) {
        slicerSeedDays = days
        showStageSlicerSheet = true
    }

    public func applySlicedTrip(_ updated: TripProfile) {
        draft = updated
        originQuery = updated.route.origin ?? ""
        destQuery = updated.route.destination ?? ""
        cameraFitToken += 1
    }

    public func mergeToSingleDay() {
        draft = GpxSlicerEngine.mergeTourStagesToSingleDay(draft)
        originQuery = draft.route.origin ?? ""
        destQuery = draft.route.destination ?? ""
        cameraFitToken += 1
    }

    // MARK: - Garage Autofill & Save

    public func autofillFromGarage() {
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        draft.physics.riderWeightKg = riderSpecs.riderWeightKg
        draft.physics.bikeWeightKg = activeBike.weightKg
        draft.physics.cda = activeBike.cda
        draft.physics.crr = activeBike.crr
        autofillFeedback = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            autofillFeedback = false
        }
    }

    public func saveChanges() async {
        if riderSpecs != appState.riderSpecs {
            await appState.saveRiderSpecs(riderSpecs, profile: appState.userProfile)
        }
        await appState.saveTrip(draft)
    }

    public func importRouteFileIntoDraft(_ fileURL: URL) async {
        importFileError = nil
        let scoped = fileURL.startAccessingSecurityScopedResource()
        defer {
            if scoped { fileURL.stopAccessingSecurityScopedResource() }
        }

        do {
            let ext = fileURL.pathExtension.lowercased()
            let parsed: GpxParseResult?
            if ext == "fit" {
                let data = try Data(contentsOf: fileURL)
                parsed = RouteFileParserEngine.parseFitFileData(data, fileName: fileURL.lastPathComponent)
            } else if ext == "tcx" {
                let text = try String(contentsOf: fileURL, encoding: .utf8)
                parsed = TcxRouteParser.parseTcxContent(text, fileName: fileURL.lastPathComponent)
            } else {
                let text = try String(contentsOf: fileURL, encoding: .utf8)
                parsed = GpxParserEngine.parseGpxFileContent(text, fileNameHint: fileURL.lastPathComponent)
            }

            guard let parsed, !parsed.coordinates.isEmpty else {
                importFileError = lang == .fr
                    ? "Impossible de lire ce fichier d'itinéraire."
                    : "Could not read a valid route from that file."
                return
            }

            draft.route.distanceKm = parsed.distanceKm
            draft.route.elevationGainM = Double(parsed.elevationGainM)
            draft.route.coordinates = parsed.coordinates
            draft.route.elevationProfile = parsed.elevationProfile
            draft.route.gpxFileName = fileURL.lastPathComponent
            if let trackName = parsed.trackName, !trackName.isEmpty {
                draft.name = trackName
            }
            cameraFitToken += 1
        } catch {
            importFileError = error.localizedDescription
        }
    }
}
