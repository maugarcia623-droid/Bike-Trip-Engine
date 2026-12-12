import Foundation
import SwiftUI
import Observation
import CadenceCore
import CadenceServices
import CadenceMap

public enum ConfiguratorRouteMode: String, CaseIterable, Identifiable, Sendable {
    case corridor = "corridor"
    case startFromPointA = "loop"
    case gpxImport = "gpx"

    public var id: String { rawValue }

    public func label(isFr: Bool) -> String {
        switch self {
        case .corridor: return isFr ? "Point A → B" : "Point A → B"
        case .startFromPointA: return isFr ? "Départ A (Boucle)" : "Start from A"
        case .gpxImport: return isFr ? "Fichier GPX" : "Import GPX"
        }
    }
}

@Observable
@MainActor
public final class ConfiguratorViewModel {
    public var draft: TripProfile
    public var riderSpecs: RiderBikeSpecs
    public let lang: CadenceLang
    private let appState: CadenceAppState

    // Route Mode & Loop Builder
    public var routeMode: ConfiguratorRouteMode
    public var loopShape: LoopShape = .loop
    public var loopBearingDeg: Double = 45.0
    public var targetLoopDistanceKm: Double
    public var passThroughSpinVariant: Int = 0
    public var loopStatusNote: String?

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
    public var passThroughQuery: String = ""
    public var originSuggestions: [LocationSuggestion] = []
    public var destSuggestions: [LocationSuggestion] = []
    public var passThroughSuggestions: [LocationSuggestion] = []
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
    private var passThroughSearchTask: Task<Void, Never>?
    private var stashedCorridorDestination: String = ""
    private var stashedCorridorDestCoords: LatLon?

    public init(trip: TripProfile, appState: CadenceAppState) {
        self.draft = trip
        self.riderSpecs = appState.riderSpecs
        self.lang = appState.lang
        self.appState = appState
        self.originQuery = trip.route.origin ?? ""
        self.destQuery = trip.route.destination ?? ""
        self.targetLoopDistanceKm = max(10.0, min(300.0, trip.route.distanceKm))

        if trip.route.routeMode == "gpx" || !(trip.route.gpxFileName ?? "").isEmpty {
            self.routeMode = .gpxImport
        } else if Self.isLoopOrRadiusRoute(trip.route) {
            self.routeMode = .startFromPointA
        } else {
            self.routeMode = .corridor
            self.stashedCorridorDestination = trip.route.destination ?? ""
            self.stashedCorridorDestCoords = trip.route.destCoords
        }
    }

    private static func isLoopOrRadiusRoute(_ route: RouteParams) -> Bool {
        if route.routeMode == "manual-radius" || (route.radiusMeters ?? 0) > 0 {
            return true
        }
        let orig = (route.origin ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let dest = (route.destination ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !dest.isEmpty {
            if dest.contains("loop radius") || dest.contains("rayon boucle")
                || dest.contains("km loop") || dest.contains("boucle ") {
                return true
            }
            if !orig.isEmpty && orig == dest {
                return true
            }
        }
        if let o = route.originCoords, let d = route.destCoords {
            let dLat = abs(o.lat - d.lat)
            let dLon = abs(o.lon - d.lon)
            if dLat < 0.003 && dLon < 0.003 {
                return true
            }
        }
        return false
    }

    public var compassDirectionLabel: String {
        let normalized = ((loopBearingDeg.truncatingRemainder(dividingBy: 360.0)) + 360.0)
            .truncatingRemainder(dividingBy: 360.0)
        let sector = Int(((normalized + 22.5) / 45.0).rounded(.down)) % 8
        let en = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        let fr = ["N", "NE", "E", "SE", "S", "SO", "O", "NO"]
        return lang == .fr ? fr[sector] : en[sector]
    }

    public var estimatedMaxReachKm: Double {
        let dist = max(5.0, targetLoopDistanceKm)
        let divisor = loopShape == .outAndBack ? 2.0 : 3.1
        return max(1.0, ((dist / divisor) * 10.0).rounded() / 10.0)
    }

    public func setTargetLoopDistance(_ km: Double) {
        let clamped = max(10.0, min(300.0, km.rounded()))
        targetLoopDistanceKm = clamped
        draft.route.distanceKm = clamped
    }

    public var isFreeRideMode: Bool {
        get { (draft.customChips ?? []).contains("free-ride") }
        set {
            var chips = draft.customChips ?? []
            if newValue {
                if !chips.contains("free-ride") {
                    chips.append("free-ride")
                }
            } else {
                chips.removeAll { $0 == "free-ride" }
            }
            draft.customChips = chips
        }
    }

    public func searchPassThrough(_ query: String) {
        passThroughQuery = query
        passThroughSearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            passThroughSuggestions = []
            return
        }
        let bias = draft.route.originCoords ?? draft.route.coordinates?.first
        passThroughSearchTask = Task {
            try? await Task.sleep(for: .milliseconds(260))
            if Task.isCancelled { return }
            let results = (try? await appState.locationSearchService.searchLocationSuggestions(
                trimmed,
                options: SearchLocationOptions(lang: lang, biasCoords: bias, limit: 5)
            )) ?? []
            if !Task.isCancelled {
                passThroughSuggestions = results
            }
        }
    }

    public func selectPassThroughSuggestion(_ suggestion: LocationSuggestion) {
        let shortName = suggestion.name.split(separator: ",").first.map(String.init)?
            .trimmingCharacters(in: .whitespaces) ?? suggestion.name
        let wpId = "wp-\(UUID().uuidString.prefix(8).lowercased())"
        var list = draft.route.waypoints ?? []
        list.append(RouteWaypoint(id: wpId, name: shortName, coordinates: suggestion.coordinates))
        draft.route.waypoints = list
        passThroughQuery = ""
        passThroughSuggestions = []

        if !originQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draft.route.originCoords != nil {
            Task {
                await recalculateBikeRoute()
            }
        }
    }

    public func selectRouteMode(_ mode: ConfiguratorRouteMode) {
        guard mode != routeMode else { return }
        routeMode = mode
        routingError = nil
        loopStatusNote = nil

        switch mode {
        case .startFromPointA:
            let trimmedDest = destQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedOrig = originQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDest.isEmpty && trimmedDest.lowercased() != trimmedOrig.lowercased()
                && !trimmedDest.lowercased().contains("loop") && !trimmedDest.lowercased().contains("boucle") {
                stashedCorridorDestination = trimmedDest
                stashedCorridorDestCoords = draft.route.destCoords
            }
            draft.route.destination = trimmedOrig.isEmpty ? nil : trimmedOrig
            draft.route.destCoords = draft.route.originCoords
            if (draft.route.coordinates?.count ?? 0) < 2 {
                draft.route.routeMode = "manual-radius"
                draft.route.radiusMeters = max(1000.0, (draft.route.distanceKm / 2.0) * 1000.0)
            }
        case .corridor:
            let trimmedDest = destQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedOrig = originQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let isLoopLabel = trimmedDest.lowercased() == trimmedOrig.lowercased()
                || trimmedDest.lowercased().contains("loop")
                || trimmedDest.lowercased().contains("boucle")
            if isLoopLabel {
                destQuery = stashedCorridorDestination
                draft.route.destination = stashedCorridorDestination.isEmpty ? nil : stashedCorridorDestination
                draft.route.destCoords = stashedCorridorDestCoords
            }
            draft.route.routeMode = "corridor"
            draft.route.radiusMeters = nil
        case .gpxImport:
            break
        }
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

    public var isArriveAtMode: Bool {
        draft.arriveAtMode != false
    }

    public var activeStageDepartureDate: String? {
        guard let stages = draft.stages, !stages.isEmpty else { return draft.departureDate }
        let idx = max(0, min(draft.activeStageIndex ?? 0, stages.count - 1))
        return stages[idx].departureDate.isEmpty ? draft.departureDate : stages[idx].departureDate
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
                departureDate: activeStageDepartureDate,
                isMultiDayTour: (draft.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
    }

    public func setArriveAtMode(_ enabled: Bool) {
        let solved = timeline
        draft.arriveAtMode = enabled
        if enabled {
            draft.office.targetGateArrivalTime = solved.gateArrivalTime
            draft.office.shiftStartTime = solved.shiftStartTime
        } else {
            draft.departureTime = solved.hardDepartureTime
        }
    }

    public func setAnchorTime(_ hhmm: String) {
        if isArriveAtMode {
            draft.office.targetGateArrivalTime = hhmm
            if archetype == .commute {
                let postGateMin = max(
                    0,
                    Int((draft.office.lockerRefuelMinutes
                        + draft.office.showerChangeMinutes
                        + draft.office.breakRoomBreakfastMinutes).rounded())
                )
                draft.office.shiftStartTime = TimelineEngine.addMinutesToTime(hhmm, postGateMin)
            } else {
                draft.office.shiftStartTime = hhmm
            }
        } else {
            draft.departureTime = hhmm
        }
    }

    public func setShiftStartTime(_ hhmm: String) {
        draft.office.shiftStartTime = hhmm
        if archetype == .commute {
            let postGateMin = max(
                0,
                Int((draft.office.lockerRefuelMinutes
                    + draft.office.showerChangeMinutes
                    + draft.office.breakRoomBreakfastMinutes).rounded())
            )
            draft.office.targetGateArrivalTime = TimelineEngine.subtractMinutesFromTime(hhmm, postGateMin)
        }
    }

    public func syncCommuteGateFromShiftIfNeeded() {
        guard archetype == .commute, !draft.office.shiftStartTime.isEmpty else { return }
        let postGateMin = max(
            0,
            Int((draft.office.lockerRefuelMinutes
                + draft.office.showerChangeMinutes
                + draft.office.breakRoomBreakfastMinutes).rounded())
        )
        draft.office.targetGateArrivalTime = TimelineEngine.subtractMinutesFromTime(
            draft.office.shiftStartTime,
            postGateMin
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
        if mode == .commute {
            if draft.arriveAtMode == nil {
                draft.arriveAtMode = true
            }
            syncCommuteGateFromShiftIfNeeded()
        } else if draft.arriveAtMode == nil {
            draft.arriveAtMode = false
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
        draft.route.originCoords = nil
        if routeMode == .startFromPointA {
            draft.route.destination = query
            draft.route.destCoords = nil
        }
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
        draft.route.destCoords = nil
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
        if routeMode == .startFromPointA {
            draft.route.destination = suggestion.name
            draft.route.destCoords = suggestion.coordinates
        }
        originSuggestions = []
    }

    public func selectDestinationSuggestion(_ suggestion: LocationSuggestion) {
        destQuery = suggestion.name
        draft.route.destination = suggestion.name
        draft.route.destCoords = suggestion.coordinates
        stashedCorridorDestination = suggestion.name
        stashedCorridorDestCoords = suggestion.coordinates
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

    public func generateLoopFromPointA(rotateDirection: Bool = false) async {
        let manualVia = (draft.route.waypoints ?? []).compactMap { wp -> RouteWaypointParam? in
            guard let c = wp.coordinates else { return nil }
            return RouteWaypointParam(id: wp.id, name: wp.name, coordinates: c)
        }
        let hasViaStops = !manualVia.isEmpty

        if rotateDirection {
            if hasViaStops {
                passThroughSpinVariant += 1
            } else {
                loopBearingDeg = (loopBearingDeg + 60.0).truncatingRemainder(dividingBy: 360.0)
            }
        }

        let cleanOrigin = originQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanOrigin.isEmpty || draft.route.originCoords != nil else {
            routingError = lang == .fr
                ? "Saisissez d'abord votre adresse ou ville de départ."
                : "Enter your starting address or town first."
            return
        }

        isRouting = true
        routingError = nil
        loopStatusNote = nil
        defer { isRouting = false }

        let targetKm = max(5.0, min(300.0, targetLoopDistanceKm))

        do {
            let result: GeneratedBikeLoopResult
            if hasViaStops {
                result = try await appState.routingService.generateBikeLoopThroughWaypoints(
                    originText: cleanOrigin,
                    targetDistanceKm: targetKm,
                    passThroughWaypoints: manualVia,
                    originCoordsOverride: draft.route.originCoords,
                    shape: loopShape,
                    fallbackBearingDeg: loopBearingDeg,
                    spinVariant: passThroughSpinVariant,
                    lang: lang
                )
            } else {
                result = try await appState.routingService.generateBikeLoopRoute(
                    originText: cleanOrigin,
                    targetDistanceKm: targetKm,
                    originCoordsOverride: draft.route.originCoords,
                    shape: loopShape,
                    bearingDeg: loopBearingDeg,
                    lang: lang
                )
            }

            let resolvedOriginName = cleanOrigin.isEmpty
                ? (draft.route.origin ?? (lang == .fr ? "Départ" : "Start"))
                : cleanOrigin
            let roundedKm = (result.route.distanceKm * 10.0).rounded() / 10.0

            draft.route.origin = resolvedOriginName
            draft.route.destination = resolvedOriginName
            draft.route.originCoords = result.originCoordinates
            draft.route.destCoords = result.originCoordinates
            draft.route.coordinates = result.route.coordinates
            draft.route.distanceKm = roundedKm
            draft.route.cueSheet = result.route.cueSheet
            // Preserve the rider's Pass-through stops; clear only when building a fresh auto-loop with none.
            if !hasViaStops {
                draft.route.waypoints = []
            }
            draft.route.gpxFileName = nil
            draft.route.radiusMeters = nil
            draft.route.routeMode = "corridor"

            let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let isDefaultOrAutoLoopName = trimmedName.isEmpty
                || trimmedName.contains("· ") && (trimmedName.hasSuffix("Loop") || trimmedName.contains("Boucle"))
            if isDefaultOrAutoLoopName {
                let shortOrigin = resolvedOriginName.split(separator: ",").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? resolvedOriginName
                draft.name = lang == .fr
                    ? "\(shortOrigin) · Boucle \(Int(roundedKm.rounded())) km"
                    : "\(shortOrigin) · \(Int(roundedKm.rounded())) km Loop"
            }

            if let dem = await appState.elevationService.fetchDemElevationProfile(
                coordinates: result.route.coordinates,
                totalDistanceKm: result.route.distanceKm
            ) {
                draft.route.elevationGainM = Double(dem.elevationGainM)
                draft.route.elevationLossM = Double(dem.elevationLossM)
                draft.route.elevationProfile = dem.elevationProfile
            } else {
                draft.route.elevationGainM = Double(result.route.elevationGainM ?? (roundedKm * 6.5))
            }

            if result.usedOfflineFallback {
                loopStatusNote = lang == .fr
                    ? "Mode hors ligne : boucle estimée de \(String(format: "%.1f", roundedKm)) km (\(compassDirectionLabel))."
                    : "Offline mode: estimated \(String(format: "%.1f", roundedKm)) km loop (\(compassDirectionLabel))."
            } else if hasViaStops {
                let viaLabel = manualVia.first?.name ?? ""
                let suffix = manualVia.count > 1 ? " +\(manualVia.count - 1)" : ""
                loopStatusNote = lang == .fr
                    ? "Boucle de \(String(format: "%.1f", roundedKm)) km via \(viaLabel)\(suffix) (cible \(Int(targetKm.rounded())) km)"
                    : "\(String(format: "%.1f", roundedKm)) km loop via \(viaLabel)\(suffix) (target \(Int(targetKm.rounded())) km)"
            } else {
                let shapeText = loopShape == .outAndBack
                    ? (lang == .fr ? "Aller-retour tracé" : "Out & back routed")
                    : (lang == .fr ? "Boucle vélo tracée" : "Circular loop routed")
                loopStatusNote = "\(shapeText) · \(String(format: "%.1f", roundedKm)) km · \(compassDirectionLabel)"
            }

            cameraFitToken += 1
        } catch {
            routingError = error.localizedDescription
        }
    }

    public func recalculateBikeRoute() async {
        if routeMode == .startFromPointA {
            await generateLoopFromPointA(rotateDirection: false)
            return
        }

        let cleanOrigin = originQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDest = destQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let start = draft.route.originCoords
        let end = draft.route.destCoords
        guard (start != nil || !cleanOrigin.isEmpty) && (end != nil || !cleanDest.isEmpty) else {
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
                originText: cleanOrigin,
                destText: cleanDest,
                originCoordsOverride: start,
                destCoordsOverride: end,
                waypoints: viaParams,
                lang: lang
            )

            draft.route.distanceKm = (calculated.distanceKm * 10.0).rounded() / 10.0
            draft.route.coordinates = calculated.coordinates
            draft.route.originCoords = start ?? calculated.coordinates.first
            draft.route.destCoords = end ?? calculated.coordinates.last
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
            draft.route.routeMode = "gpx"
            routeMode = .gpxImport
            if let trackName = parsed.trackName, !trackName.isEmpty {
                draft.name = trackName
            }
            cameraFitToken += 1
        } catch {
            importFileError = error.localizedDescription
        }
    }
}
