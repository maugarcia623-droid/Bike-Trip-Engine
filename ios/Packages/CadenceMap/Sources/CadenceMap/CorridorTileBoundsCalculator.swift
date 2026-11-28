import Foundation
import CadenceCore

/// A single buffered corridor bounding box scheduled for offline vector tile download.
public struct CorridorTileRegion: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var tripId: String
    public var stageId: String
    public var segmentIndex: Int
    public var bounds: MapCoordinateBounds
    public var minZoom: Double
    public var maxZoom: Double
    public var estimatedTileCount: Int
    public var estimatedBytes: Int64

    public init(
        id: String,
        tripId: String,
        stageId: String,
        segmentIndex: Int,
        bounds: MapCoordinateBounds,
        minZoom: Double,
        maxZoom: Double,
        estimatedTileCount: Int,
        estimatedBytes: Int64
    ) {
        self.id = id
        self.tripId = tripId
        self.stageId = stageId
        self.segmentIndex = segmentIndex
        self.bounds = bounds
        self.minZoom = minZoom
        self.maxZoom = maxZoom
        self.estimatedTileCount = estimatedTileCount
        self.estimatedBytes = estimatedBytes
    }
}

/// Summary of estimated storage requirements before starting an offline vector pack download.
public struct OfflinePackStorageEstimate: Sendable, Equatable {
    public let regionCount: Int
    public let estimatedTileCount: Int
    public let estimatedBytes: Int64

    public var estimatedMegabytes: Double {
        Double(estimatedBytes) / (1024.0 * 1024.0)
    }

    public init(regionCount: Int, estimatedTileCount: Int, estimatedBytes: Int64) {
        self.regionCount = regionCount
        self.estimatedTileCount = estimatedTileCount
        self.estimatedBytes = estimatedBytes
    }
}

/// Slices a route polyline into narrow buffered corridor rectangles so offline vector map packs
/// cover the ride corridor (~5–15 MB for a 400 km tour) instead of a huge empty bounding box.
public enum CorridorTileBoundsCalculator {
    public static let defaultBufferKm: Double = 2.5
    public static let defaultMaxSegmentLengthKm: Double = 25.0
    public static let defaultMinZoom: Double = 10.0
    public static let defaultMaxZoom: Double = 14.0
    /// Average compressed OpenMapTiles PBF vector tile size (~18 KB).
    public static let averageVectorTileBytes: Int64 = 18_432

    public static func buildCorridorRegions(
        tripId: String,
        stageId: String,
        coordinates: [LatLon],
        bufferKm: Double = defaultBufferKm,
        maxSegmentLengthKm: Double = defaultMaxSegmentLengthKm,
        minZoom: Double = defaultMinZoom,
        maxZoom: Double = defaultMaxZoom
    ) -> [CorridorTileRegion] {
        guard coordinates.count >= 2 else { return [] }

        let safeSegmentLen = max(2.0, maxSegmentLengthKm)
        let safeMinZoom = max(0.0, min(20.0, minZoom))
        let safeMaxZoom = max(safeMinZoom, min(20.0, maxZoom))

        var segments: [[LatLon]] = []
        var current: [LatLon] = [coordinates[0]]
        var currentLengthKm = 0.0

        for idx in 1..<coordinates.count {
            let prev = coordinates[idx - 1]
            let next = coordinates[idx]
            let stepKm = MapGeoJSONBuilder.haversineKm(prev, next)
            current.append(next)
            currentLengthKm += stepKm

            if currentLengthKm >= safeSegmentLen && idx < coordinates.count - 1 {
                segments.append(current)
                current = [next]
                currentLengthKm = 0.0
            }
        }
        if current.count >= 2 || segments.isEmpty {
            segments.append(current)
        }

        return segments.enumerated().compactMap { index, points in
            guard let rawBounds = MapCoordinateBounds.enclosing(points) else { return nil }
            let buffered = rawBounds.expanded(byKm: bufferKm)
            let tiles = estimateTileCount(bounds: buffered, minZoom: safeMinZoom, maxZoom: safeMaxZoom)
            let bytes = Int64(tiles) * averageVectorTileBytes
            return CorridorTileRegion(
                id: "\(tripId)::\(stageId)::seg-\(index)",
                tripId: tripId,
                stageId: stageId,
                segmentIndex: index,
                bounds: buffered,
                minZoom: safeMinZoom,
                maxZoom: safeMaxZoom,
                estimatedTileCount: tiles,
                estimatedBytes: bytes
            )
        }
    }

    /// Builds corridor tile regions for all stages of a trip (or the single active route).
    public static func buildCorridorRegions(
        for trip: TripProfile,
        bufferKm: Double = defaultBufferKm,
        maxSegmentLengthKm: Double = defaultMaxSegmentLengthKm,
        minZoom: Double = defaultMinZoom,
        maxZoom: Double = defaultMaxZoom
    ) -> [CorridorTileRegion] {
        if let stages = trip.stages, !stages.isEmpty {
            return stages.flatMap { stage in
                buildCorridorRegions(
                    tripId: trip.id,
                    stageId: stage.id,
                    coordinates: stage.route.coordinates ?? [],
                    bufferKm: bufferKm,
                    maxSegmentLengthKm: maxSegmentLengthKm,
                    minZoom: minZoom,
                    maxZoom: maxZoom
                )
            }
        }

        return buildCorridorRegions(
            tripId: trip.id,
            stageId: trip.id,
            coordinates: trip.route.coordinates ?? [],
            bufferKm: bufferKm,
            maxSegmentLengthKm: maxSegmentLengthKm,
            minZoom: minZoom,
            maxZoom: maxZoom
        )
    }

    public static func estimatePackStorage(regions: [CorridorTileRegion]) -> OfflinePackStorageEstimate {
        let totalTiles = regions.reduce(0) { $0 + $1.estimatedTileCount }
        let totalBytes = regions.reduce(Int64(0)) { $0 + $1.estimatedBytes }
        return OfflinePackStorageEstimate(
            regionCount: regions.count,
            estimatedTileCount: totalTiles,
            estimatedBytes: totalBytes
        )
    }

    /// Estimates the exact Slippy-map XYZ tile count covered by `bounds` across `[minZoom...maxZoom]`.
    public static func estimateTileCount(
        bounds: MapCoordinateBounds,
        minZoom: Double,
        maxZoom: Double
    ) -> Int {
        let zMin = max(0, Int(floor(minZoom)))
        let zMax = max(zMin, Int(ceil(maxZoom)))
        var total = 0
        for z in zMin...zMax {
            let sw = tileXY(lat: bounds.southWest.lat, lon: bounds.southWest.lon, zoom: z)
            let ne = tileXY(lat: bounds.northEast.lat, lon: bounds.northEast.lon, zoom: z)
            let xSpan = abs(ne.x - sw.x) + 1
            let ySpan = abs(sw.y - ne.y) + 1
            total += xSpan * ySpan
        }
        return total
    }

    private static func tileXY(lat: Double, lon: Double, zoom: Int) -> (x: Int, y: Int) {
        let n = pow(2.0, Double(zoom))
        let maxTile = max(0, Int(n) - 1)
        let clampedLat = max(-85.05112878, min(85.05112878, lat))
        let x = Int(floor(((lon + 180.0) / 360.0) * n))
        let latRad = (clampedLat * .pi) / 180.0
        let y = Int(floor(((1.0 - log(tan(latRad) + 1.0 / cos(latRad)) / .pi) / 2.0) * n))
        return (
            x: max(0, min(maxTile, x)),
            y: max(0, min(maxTile, y))
        )
    }
}
