import Foundation
import CadenceCore

/// Axis-aligned geographic bounding box in WGS84 degrees.
public struct MapCoordinateBounds: Codable, Sendable, Equatable, Hashable {
    public var southWest: LatLon
    public var northEast: LatLon

    public init(southWest: LatLon, northEast: LatLon) {
        self.southWest = LatLon(
            lat: min(southWest.lat, northEast.lat),
            lon: min(southWest.lon, northEast.lon)
        )
        self.northEast = LatLon(
            lat: max(southWest.lat, northEast.lat),
            lon: max(southWest.lon, northEast.lon)
        )
    }

    public static func enclosing(_ coordinates: [LatLon]) -> MapCoordinateBounds? {
        guard let first = coordinates.first else { return nil }
        var minLat = first.lat
        var maxLat = first.lat
        var minLon = first.lon
        var maxLon = first.lon
        for coord in coordinates.dropFirst() {
            if coord.lat < minLat { minLat = coord.lat }
            if coord.lat > maxLat { maxLat = coord.lat }
            if coord.lon < minLon { minLon = coord.lon }
            if coord.lon > maxLon { maxLon = coord.lon }
        }
        return MapCoordinateBounds(
            southWest: LatLon(lat: minLat, lon: minLon),
            northEast: LatLon(lat: maxLat, lon: maxLon)
        )
    }

    public var center: LatLon {
        LatLon(
            lat: (southWest.lat + northEast.lat) / 2.0,
            lon: (southWest.lon + northEast.lon) / 2.0
        )
    }

    public func contains(_ coord: LatLon) -> Bool {
        coord.lat >= southWest.lat &&
        coord.lat <= northEast.lat &&
        coord.lon >= southWest.lon &&
        coord.lon <= northEast.lon
    }

    /// Expands the bounding box outward by `bufferKm` in every cardinal direction.
    public func expanded(byKm bufferKm: Double) -> MapCoordinateBounds {
        let clampedBuffer = max(0.0, bufferKm)
        let latDelta = clampedBuffer / 111.32
        let midLatRad = center.lat * .pi / 180.0
        let cosLat = max(0.1, abs(cos(midLatRad)))
        let lonDelta = clampedBuffer / (111.32 * cosLat)

        let swLat = max(-85.0, southWest.lat - latDelta)
        let neLat = min(85.0, northEast.lat + latDelta)
        let swLon = max(-180.0, southWest.lon - lonDelta)
        let neLon = min(180.0, northEast.lon + lonDelta)

        return MapCoordinateBounds(
            southWest: LatLon(lat: swLat, lon: swLon),
            northEast: LatLon(lat: neLat, lon: neLon)
        )
    }

    /// Approximate surface area in square kilometers.
    public var approximateAreaKm2: Double {
        let heightKm = max(0.0, (northEast.lat - southWest.lat) * 111.32)
        let midLatRad = center.lat * .pi / 180.0
        let widthKm = max(0.0, (northEast.lon - southWest.lon) * 111.32 * max(0.1, abs(cos(midLatRad))))
        return heightKm * widthKm
    }
}

/// Active elevation-chart scrub point and surrounding highlighted sub-segment.
public struct MapScrubHighlight: Sendable, Equatable {
    public var coordinate: LatLon
    public var distanceKm: Double
    public var elevationMeters: Double?
    public var gradePct: Double?
    public var subSegmentCoordinates: [LatLon]

    public init(
        coordinate: LatLon,
        distanceKm: Double,
        elevationMeters: Double? = nil,
        gradePct: Double? = nil,
        subSegmentCoordinates: [LatLon] = []
    ) {
        self.coordinate = coordinate
        self.distanceKm = distanceKm
        self.elevationMeters = elevationMeters
        self.gradePct = gradePct
        self.subSegmentCoordinates = subSegmentCoordinates
    }
}

/// A resupply POI pin ready for map rendering, enriched with ETA opening status.
public struct MapResupplyPin: Sendable, Equatable, Identifiable {
    public var id: String { amenity.id }
    public var amenity: StageAmenity
    public var etaHHMM: String?
    public var openStatus: ArrivalOpenStatus
    public var isPinned: Bool
    public var isSelected: Bool

    public init(
        amenity: StageAmenity,
        etaHHMM: String? = nil,
        openStatus: ArrivalOpenStatus = .unknown,
        isPinned: Bool? = nil,
        isSelected: Bool = false
    ) {
        self.amenity = amenity
        self.etaHHMM = etaHHMM
        self.openStatus = openStatus
        self.isPinned = isPinned ?? (amenity.isPinned ?? false)
        self.isSelected = isSelected
    }
}

/// Colored stage polyline for multi-day stage slicer & tour overview maps.
public struct MapColoredPolyline: Sendable, Equatable, Identifiable {
    public var id: String
    public var coordinates: [LatLon]
    public var colorHex: String
    public var lineWidth: Double
    public var opacity: Double

    public init(
        id: String,
        coordinates: [LatLon],
        colorHex: String,
        lineWidth: Double = 4.6,
        opacity: Double = 0.95
    ) {
        self.id = id
        self.coordinates = coordinates
        self.colorHex = colorHex
        self.lineWidth = lineWidth
        self.opacity = opacity
    }
}

/// Start/finish yellow-vest pennants, multi-day stage boundary badges, and numbered waypoints.
public struct MapStageMarker: Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable, Equatable {
        case start
        case finish
        case stageBoundary = "stage-boundary"
        case waypoint
        case cutMarker = "cut-marker"
        case overnightSpot = "overnight-spot"
    }

    public var id: String
    public var kind: Kind
    public var label: String
    public var dayNumber: Int?
    public var coordinate: LatLon
    public var customFillHex: String?
    public var isHighlighted: Bool

    public init(
        id: String,
        kind: Kind,
        label: String,
        dayNumber: Int? = nil,
        coordinate: LatLon,
        customFillHex: String? = nil,
        isHighlighted: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.label = label
        self.dayNumber = dayNumber
        self.coordinate = coordinate
        self.customFillHex = customFillHex
        self.isHighlighted = isHighlighted
    }
}

/// Complete immutable snapshot describing what `CadenceMapView` should render.
public struct MapRenderState: Sendable, Equatable {
    public var theme: CadenceMapTheme
    public var routeCoordinates: [LatLon]
    public var stagePolylines: [MapColoredPolyline]
    public var surfaceSegments: [SurfaceSegment]
    public var scrubHighlight: MapScrubHighlight?
    public var resupplyPins: [MapResupplyPin]
    public var stageMarkers: [MapStageMarker]
    public var cameraFitToken: Int

    public init(
        theme: CadenceMapTheme = .tarmacLight,
        routeCoordinates: [LatLon] = [],
        stagePolylines: [MapColoredPolyline] = [],
        surfaceSegments: [SurfaceSegment] = [],
        scrubHighlight: MapScrubHighlight? = nil,
        resupplyPins: [MapResupplyPin] = [],
        stageMarkers: [MapStageMarker] = [],
        cameraFitToken: Int = 0
    ) {
        self.theme = theme
        self.routeCoordinates = routeCoordinates
        self.stagePolylines = stagePolylines
        self.surfaceSegments = surfaceSegments
        self.scrubHighlight = scrubHighlight
        self.resupplyPins = resupplyPins
        self.stageMarkers = stageMarkers
        self.cameraFitToken = cameraFitToken
    }

    /// Convenience builder creating stage start/finish/boundary/waypoint markers from a `TripProfile`.
    public static func buildStageMarkers(from trip: TripProfile) -> [MapStageMarker] {
        var markers: [MapStageMarker] = []
        let activeCoords = trip.route.coordinates ?? []

        if let first = activeCoords.first {
            markers.append(MapStageMarker(
                id: "start",
                kind: .start,
                label: "START",
                dayNumber: 1,
                coordinate: first
            ))
        }

        if let waypoints = trip.route.waypoints {
            for (index, wp) in waypoints.enumerated() {
                if let coord = wp.coordinates {
                    markers.append(MapStageMarker(
                        id: "wp-\(wp.id)",
                        kind: .waypoint,
                        label: "\(index + 1)",
                        dayNumber: nil,
                        coordinate: coord
                    ))
                }
            }
        }

        if let stages = trip.stages, stages.count > 1 {
            for stage in stages {
                if let stageEnd = stage.route.coordinates?.last, stage.dayNumber < stages.count {
                    markers.append(MapStageMarker(
                        id: "stage-boundary-\(stage.id)",
                        kind: .stageBoundary,
                        label: "D\(stage.dayNumber)",
                        dayNumber: stage.dayNumber,
                        coordinate: stageEnd
                    ))
                }
            }
        }

        if let last = activeCoords.last, activeCoords.count >= 2 {
            markers.append(MapStageMarker(
                id: "finish",
                kind: .finish,
                label: "FINISH",
                dayNumber: trip.stages?.count ?? 1,
                coordinate: last
            ))
        }

        return markers
    }
}

/// Minimal set of MapLibre source/style mutations required to transition between two `MapRenderState`s.
public struct MapStateDiff: Sendable, Equatable {
    public let styleChanged: Bool
    public let routeChanged: Bool
    public let stagePolylinesChanged: Bool
    public let surfaceChanged: Bool
    public let scrubChanged: Bool
    public let poisChanged: Bool
    public let markersChanged: Bool
    public let cameraFitChanged: Bool

    public var hasAnyChange: Bool {
        styleChanged || routeChanged || stagePolylinesChanged || surfaceChanged || scrubChanged || poisChanged || markersChanged || cameraFitChanged
    }
}

/// Computes minimal diffs so `CadenceMapView`'s Coordinator never recreates unchanged polylines or layers.
public enum MapStateDiffer {
    public static func diff(from previous: MapRenderState?, to next: MapRenderState) -> MapStateDiff {
        guard let previous else {
            return MapStateDiff(
                styleChanged: true,
                routeChanged: true,
                stagePolylinesChanged: true,
                surfaceChanged: true,
                scrubChanged: true,
                poisChanged: true,
                markersChanged: true,
                cameraFitChanged: true
            )
        }

        let styleChanged = previous.theme != next.theme
        return MapStateDiff(
            styleChanged: styleChanged,
            routeChanged: styleChanged || previous.routeCoordinates != next.routeCoordinates,
            stagePolylinesChanged: styleChanged || previous.stagePolylines != next.stagePolylines,
            surfaceChanged: styleChanged || previous.surfaceSegments != next.surfaceSegments,
            scrubChanged: styleChanged || previous.scrubHighlight != next.scrubHighlight,
            poisChanged: styleChanged || previous.resupplyPins != next.resupplyPins,
            markersChanged: styleChanged || previous.stageMarkers != next.stageMarkers,
            cameraFitChanged: previous.cameraFitToken != next.cameraFitToken
        )
    }
}
