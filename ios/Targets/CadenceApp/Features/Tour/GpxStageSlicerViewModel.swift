import Foundation
import SwiftUI
import Observation
import CadenceCore
import CadenceServices
import CadenceMap

@Observable
@MainActor
public final class GpxStageSlicerViewModel {
    public let originalTrip: TripProfile
    public let riderSpecs: RiderBikeSpecs
    public let lang: CadenceLang
    public let spine: FullTourSpine?
    private let overnightFinder: OvernightFinderService

    public var dayCount: Int
    public var balanceMode: StageSliceBalanceMode = .effort
    public var cutDistancesKm: [Double] = []
    public var cutLabels: [Int: String] = [:]
    public var startLabel: String = ""
    public var endLabel: String = ""
    public var cutAccommodationNotes: [Int: String] = [:]

    public var startDateIso: String
    public var dailyStartTime: String
    public var targetSpeedKmH: Double
    public var luggageWeightKg: Double

    public var focusedStageIdx: Int?
    public var activeCutIdx: Int?
    public var scrubDistKm: Double?
    public var showRideSettingsPopover: Bool = false

    public var overnightSpotsByCut: [Int: [OvernightSpot]] = [:]
    public var loadingSpotsCutIdx: Int?
    public var cameraFitToken: Int = 1

    private var reverseGeocodeTask: Task<Void, Never>?

    public init(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        lang: CadenceLang,
        initialDays: Int? = nil,
        overnightFinder: OvernightFinderService
    ) {
        self.originalTrip = trip
        self.riderSpecs = riderSpecs
        self.lang = lang
        self.overnightFinder = overnightFinder
        self.spine = GpxSlicerEngine.extractFullTourSpine(trip)

        let todayIso = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withFullDate])
        self.startDateIso = (trip.departureDate?.isEmpty == false) ? trip.departureDate! : todayIso
        self.dailyStartTime = (trip.departureTime?.isEmpty == false) ? trip.departureTime! : "08:30"
        self.targetSpeedKmH = min(28, max(15, (trip.route.targetSpeedKmH > 0 ? trip.route.targetSpeedKmH : 20).rounded()))
        self.luggageWeightKg = Self.closestLoadPresetKg(trip.physics.luggageWeightKg ?? trip.physics.gearWeightKg)

        if let spine {
            let existingCuts = spine.initialCutDistancesKm
            if initialDays == nil, let existingCuts, !existingCuts.isEmpty {
                self.dayCount = existingCuts.count + 1
                self.cutDistancesKm = existingCuts
                for (i, lbl) in (spine.initialCutLabels ?? []).enumerated() where !lbl.isEmpty {
                    self.cutLabels[i] = lbl
                }
                for (i, note) in (spine.initialAccommodationNotes ?? []).enumerated() {
                    if let note, !note.isEmpty {
                        self.cutAccommodationNotes[i] = note
                    }
                }
            } else {
                let suggested = initialDays.map { max(2, min(10, $0)) }
                    ?? GpxSlicerEngine.suggestDayCount(
                        totalDistanceKm: spine.totalDistanceKm,
                        totalElevationGainM: Double(spine.totalElevationGainM)
                    )
                self.dayCount = suggested
                self.cutDistancesKm = GpxSlicerEngine.computeDefaultCutDistances(
                    spine,
                    dayCount: suggested,
                    mode: .effort
                )
            }

            if !Self.looksLikeGenericTrackLabel(spine.originLabel, tripName: trip.name, gpxFileName: spine.gpxFileName) {
                self.startLabel = spine.originLabel
            }
            if !Self.looksLikeGenericTrackLabel(spine.destLabel, tripName: trip.name, gpxFileName: spine.gpxFileName) {
                self.endLabel = spine.destLabel
            }
        } else {
            self.dayCount = 2
        }
    }

    public var isAlreadyMultiDay: Bool {
        (originalTrip.stages?.count ?? 0) > 1
    }

    public var previews: [SlicedStagePreview] {
        guard let spine else { return [] }
        var physics = originalTrip.physics
        physics.gearWeightKg = luggageWeightKg
        physics.luggageWeightKg = luggageWeightKg

        let options = SlicePreviewOptions(
            startDateIso: startDateIso,
            dailyStartTime: dailyStartTime,
            physics: physics,
            targetSpeedKmH: targetSpeedKmH,
            weather: originalTrip.weather,
            lang: lang,
            ftpWatts: riderSpecs.ftpWatts,
            cutLabels: cutLabels.isEmpty ? nil : cutLabels,
            originLabelOverride: startLabel.isEmpty ? nil : startLabel,
            destLabelOverride: endLabel.isEmpty ? nil : endLabel,
            cutAccommodationNotes: cutAccommodationNotes.isEmpty ? nil : cutAccommodationNotes
        )
        return GpxSlicerEngine.sliceRouteIntoStagePreviews(
            spine,
            rawCutDistancesKm: cutDistancesKm,
            options: options
        )
    }

    // MARK: - Actions

    public func setDayCount(_ next: Int) {
        guard let spine else { return }
        let clamped = max(2, min(10, next))
        guard clamped != dayCount else { return }
        dayCount = clamped
        cutDistancesKm = GpxSlicerEngine.computeDefaultCutDistances(spine, dayCount: clamped, mode: balanceMode)
        cutLabels = [:]
        overnightSpotsByCut = [:]
        activeCutIdx = nil
        focusedStageIdx = nil
        resolveAllCutTownNames()
    }

    public func setBalanceMode(_ mode: StageSliceBalanceMode) {
        guard let spine, mode != balanceMode else { return }
        balanceMode = mode
        cutDistancesKm = GpxSlicerEngine.computeDefaultCutDistances(spine, dayCount: dayCount, mode: mode)
        cutLabels = [:]
        overnightSpotsByCut = [:]
        resolveAllCutTownNames()
    }

    public func moveCut(index: Int, toKm targetKm: Double) {
        guard let spine, index >= 0, index < cutDistancesKm.count else { return }
        cutDistancesKm = GpxSlicerEngine.moveSingleCut(
            cutDistancesKm,
            cutIndex: index,
            targetKm: targetKm,
            totalDistanceKm: spine.totalDistanceKm
        )
        activeCutIdx = index
        scheduleResolveCutTownName(cutIndex: index)
    }

    public func snapActiveCutToCoordinate(_ coord: LatLon) {
        guard let spine, let cutIdx = activeCutIdx, cutIdx >= 0, cutIdx < cutDistancesKm.count else { return }
        let nearest = GpxSlicerEngine.findNearestDistanceOnSpine(spine, lat: coord.lat, lng: coord.lon)
        moveCut(index: cutIdx, toKm: nearest.distKm)
    }

    public func handleMarkerSelection(_ markerId: String) {
        if markerId.hasPrefix("cut-"), let idx = Int(markerId.dropFirst("cut-".count)) {
            activeCutIdx = (activeCutIdx == idx) ? nil : idx
            return
        }
        if markerId.hasPrefix("spot-"), let cutIdx = activeCutIdx {
            let spotId = String(markerId.dropFirst("spot-".count))
            if let spot = overnightSpotsByCut[cutIdx]?.first(where: { $0.id == spotId }) {
                snapCut(index: cutIdx, toSpot: spot)
            }
        }
    }

    public func findSleepStops(forCutIndex cutIdx: Int) async {
        guard let spine, cutIdx >= 0, cutIdx < cutDistancesKm.count else { return }
        activeCutIdx = cutIdx
        loadingSpotsCutIdx = cutIdx
        defer { loadingSpotsCutIdx = nil }

        let coord = GpxSlicerEngine.interpolateCoordAtDistance(spine, targetKm: cutDistancesKm[cutIdx])
        let spots = await overnightFinder.findOvernightSpotsNearCut(lat: coord.lat, lon: coord.lon, radiusMeters: 9000)
        overnightSpotsByCut[cutIdx] = spots
    }

    public func snapCut(index cutIdx: Int, toSpot spot: OvernightSpot) {
        guard let spine, cutIdx >= 0, cutIdx < cutDistancesKm.count else { return }
        let nearest = GpxSlicerEngine.findNearestDistanceOnSpine(spine, lat: spot.lat, lng: spot.lon)
        cutDistancesKm = GpxSlicerEngine.moveSingleCut(
            cutDistancesKm,
            cutIndex: cutIdx,
            targetKm: nearest.distKm,
            totalDistanceKm: spine.totalDistanceKm
        )
        cutLabels[cutIdx] = spot.name
        cutAccommodationNotes[cutIdx] = spot.name
        activeCutIdx = cutIdx
    }

    public func resolveAllCutTownNames() {
        guard let spine else { return }
        let cuts = cutDistancesKm
        reverseGeocodeTask?.cancel()
        reverseGeocodeTask = Task {
            for (idx, km) in cuts.enumerated() {
                if Task.isCancelled { return }
                let coord = GpxSlicerEngine.interpolateCoordAtDistance(spine, targetKm: km)
                let town = await overnightFinder.resolveCutTownName(lat: coord.lat, lon: coord.lon, lang: lang)
                if !Task.isCancelled && !town.isEmpty && (cutLabels[idx] ?? "").isEmpty {
                    cutLabels[idx] = town
                }
            }
        }
    }

    private func scheduleResolveCutTownName(cutIndex: Int) {
        guard let spine, cutIndex >= 0, cutIndex < cutDistancesKm.count else { return }
        let km = cutDistancesKm[cutIndex]
        reverseGeocodeTask?.cancel()
        reverseGeocodeTask = Task {
            try? await Task.sleep(for: .milliseconds(250))
            if Task.isCancelled { return }
            let coord = GpxSlicerEngine.interpolateCoordAtDistance(spine, targetKm: km)
            let town = await overnightFinder.resolveCutTownName(lat: coord.lat, lon: coord.lon, lang: lang)
            if !Task.isCancelled && !town.isEmpty {
                cutLabels[cutIndex] = town
            }
        }
    }

    // MARK: - Map Render State

    public func mapRenderState(for theme: CadenceMapTheme) -> MapRenderState {
        let stageList = previews
        var polylines: [MapColoredPolyline] = []
        for (idx, stage) in stageList.enumerated() where stage.coordinates.count >= 2 {
            let isDimmed = focusedStageIdx != nil && focusedStageIdx != idx
            polylines.append(MapColoredPolyline(
                id: "slicer-stage-\(stage.dayNumber)",
                coordinates: stage.coordinates,
                colorHex: stage.color,
                lineWidth: focusedStageIdx == idx ? 6.0 : 4.6,
                opacity: isDimmed ? 0.30 : 0.95
            ))
        }

        var markers: [MapStageMarker] = []
        if let first = spine?.coordinates.first {
            markers.append(MapStageMarker(id: "start", kind: .start, label: "S", dayNumber: 1, coordinate: first))
        }
        if let last = spine?.coordinates.last {
            markers.append(MapStageMarker(id: "finish", kind: .finish, label: "F", dayNumber: stageList.count, coordinate: last))
        }

        if let spine {
            for (idx, cutKm) in cutDistancesKm.enumerated() {
                let coord = GpxSlicerEngine.interpolateCoordAtDistance(spine, targetKm: cutKm)
                markers.append(MapStageMarker(
                    id: "cut-\(idx)",
                    kind: .cutMarker,
                    label: "N\(idx + 1)",
                    dayNumber: idx + 1,
                    coordinate: coord,
                    customFillHex: GpxSlicerEngine.getStageColor(idx),
                    isHighlighted: activeCutIdx == idx
                ))
            }

            if let cutIdx = activeCutIdx, let spots = overnightSpotsByCut[cutIdx] {
                for spot in spots {
                    let fillHex: String = switch spot.kind {
                    case .campsite: "#059669"
                    case .lodging: "#6366F1"
                    case .station: "#0284C7"
                    case .town: "#64748B"
                    }
                    markers.append(MapStageMarker(
                        id: "spot-\(spot.id)",
                        kind: .overnightSpot,
                        label: spot.name,
                        coordinate: LatLon(lat: spot.lat, lon: spot.lon),
                        customFillHex: fillHex
                    ))
                }
            }
        }

        let scrubHighlight: MapScrubHighlight? = {
            guard let scrubDistKm, let spine else { return nil }
            let coord = GpxSlicerEngine.interpolateCoordAtDistance(spine, targetKm: scrubDistKm)
            let ele = GpxSlicerEngine.interpolateElevationAtDistance(spine.elevationProfile, targetKm: scrubDistKm)
            return MapScrubHighlight(
                coordinate: coord,
                distanceKm: scrubDistKm,
                elevationMeters: ele.eleM,
                gradePct: ele.gradePct
            )
        }()

        return MapRenderState(
            theme: theme,
            routeCoordinates: [],
            stagePolylines: polylines,
            scrubHighlight: scrubHighlight,
            stageMarkers: markers,
            cameraFitToken: cameraFitToken
        )
    }

    // MARK: - Build Resulting Trip

    public func buildAppliedTrip() -> TripProfile? {
        guard let spine else { return nil }
        var base = originalTrip
        base.departureDate = startDateIso
        base.departureTime = dailyStartTime
        base.route.targetSpeedKmH = targetSpeedKmH
        base.physics.gearWeightKg = luggageWeightKg
        base.physics.luggageWeightKg = luggageWeightKg
        return GpxSlicerEngine.applyStageSlicesToTrip(base, spine: spine, previews: previews)
    }

    public func buildMergedSingleDayTrip() -> TripProfile {
        GpxSlicerEngine.mergeTourStagesToSingleDay(originalTrip)
    }

    // MARK: - Helpers

    private static func closestLoadPresetKg(_ currentKg: Double) -> Double {
        if !currentKg.isFinite || currentKg <= 2.5 { return 8 }
        let presets: [Double] = [1.5, 4, 8, 14]
        return presets.min(by: { abs($0 - currentKg) < abs($1 - currentKg) }) ?? 8
    }

    private static func looksLikeGenericTrackLabel(_ label: String, tripName: String, gpxFileName: String?) -> Bool {
        let clean = label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if clean.isEmpty { return true }
        if clean.range(of: #"\((loop|start|finish|départ|arrivée|boucle)\)$"#, options: .regularExpression) != nil {
            return true
        }
        if clean.range(of: #"^(route start|route finish|départ trace|arrivée trace|start|finish)$"#, options: .regularExpression) != nil {
            return true
        }
        let cleanTrip = tripName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !cleanTrip.isEmpty && clean == cleanTrip { return true }
        if let gpxFileName {
            let stem = gpxFileName
                .replacingOccurrences(of: #"\.(gpx|tcx|fit)$"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            if !stem.isEmpty && (clean == stem || clean.contains(stem)) { return true }
        }
        return false
    }
}
