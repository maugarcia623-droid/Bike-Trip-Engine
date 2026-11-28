import Foundation
import CadenceCore
import CadenceServices
#if os(iOS) && canImport(MapLibre)
import CoreLocation
@preconcurrency import MapLibre
#endif

/// Progress reported for a single corridor tile region download.
public struct OfflineRegionDownloadProgress: Sendable, Equatable {
    public let regionId: String
    public let completedResources: UInt64
    public let expectedResources: UInt64
    public let completedBytes: Int64

    public var fractionCompleted: Double {
        guard expectedResources > 0 else { return 0.0 }
        return min(1.0, Double(completedResources) / Double(expectedResources))
    }

    public init(
        regionId: String,
        completedResources: UInt64,
        expectedResources: UInt64,
        completedBytes: Int64
    ) {
        self.regionId = regionId
        self.completedResources = completedResources
        self.expectedResources = expectedResources
        self.completedBytes = completedBytes
    }
}

/// Persisted metadata for one downloaded corridor vector tile region on disk.
public struct OfflineRegionRecord: Codable, Sendable, Equatable, Identifiable {
    public var id: String
    public var tripId: String
    public var stageId: String
    public var segmentIndex: Int
    public var completedResources: UInt64
    public var bytesOnDisk: Int64
    public var downloadedAt: Date

    public init(
        id: String,
        tripId: String,
        stageId: String,
        segmentIndex: Int,
        completedResources: UInt64,
        bytesOnDisk: Int64,
        downloadedAt: Date = Date()
    ) {
        self.id = id
        self.tripId = tripId
        self.stageId = stageId
        self.segmentIndex = segmentIndex
        self.completedResources = completedResources
        self.bytesOnDisk = bytesOnDisk
        self.downloadedAt = downloadedAt
    }
}

/// Per-stage storage summary for the Offline Ready management sheet (size + delete controls).
public struct OfflineStageStorageSummary: Sendable, Equatable, Identifiable {
    public var id: String { stageId }
    public let tripId: String
    public let stageId: String
    public let regionCount: Int
    public let tileCount: UInt64
    public let bytesOnDisk: Int64

    public var megabytesOnDisk: Double {
        Double(bytesOnDisk) / (1024.0 * 1024.0)
    }

    public init(
        tripId: String,
        stageId: String,
        regionCount: Int,
        tileCount: UInt64,
        bytesOnDisk: Int64
    ) {
        self.tripId = tripId
        self.stageId = stageId
        self.regionCount = regionCount
        self.tileCount = tileCount
        self.bytesOnDisk = bytesOnDisk
    }
}

/// Unified atomic progress across both vector map tiles and CadenceServices offline data.
public struct OfflineVectorPackProgress: Sendable, Equatable {
    public enum Phase: String, Sendable, Equatable {
        case preparing
        case downloadingData
        case downloadingMapTiles
        case completed
    }

    public let phase: Phase
    public let overallFraction: Double
    public let completedRegions: Int
    public let totalRegions: Int
    public let bytesDownloaded: Int64
    public let activeStageId: String?

    public init(
        phase: Phase,
        overallFraction: Double,
        completedRegions: Int,
        totalRegions: Int,
        bytesDownloaded: Int64,
        activeStageId: String? = nil
    ) {
        self.phase = phase
        self.overallFraction = min(1.0, max(0.0, overallFraction))
        self.completedRegions = completedRegions
        self.totalRegions = totalRegions
        self.bytesDownloaded = bytesDownloaded
        self.activeStageId = activeStageId
    }
}

/// Result returned when an atomic "Offline Ready" pack finishes downloading.
public struct OfflineVectorPackResult: Sendable, Equatable {
    public let tripId: String
    public let regions: [OfflineRegionRecord]
    public let totalBytesOnDisk: Int64
    public let dataPackMeta: OfflinePackMeta?

    public var totalMegabytesOnDisk: Double {
        Double(totalBytesOnDisk) / (1024.0 * 1024.0)
    }

    public init(
        tripId: String,
        regions: [OfflineRegionRecord],
        totalBytesOnDisk: Int64,
        dataPackMeta: OfflinePackMeta?
    ) {
        self.tripId = tripId
        self.regions = regions
        self.totalBytesOnDisk = totalBytesOnDisk
        self.dataPackMeta = dataPackMeta
    }
}

/// Abstraction over MapLibre's `MLNOfflineStorage` so corridor tile downloads and storage
/// management are 100% unit-testable across macOS and iOS.
public protocol OfflineTileStorageClient: Sendable {
    func downloadRegion(
        _ region: CorridorTileRegion,
        styleURL: URL,
        onProgress: @escaping @Sendable (OfflineRegionDownloadProgress) -> Void
    ) async throws -> OfflineRegionRecord

    func listRegions(forTripId tripId: String?) async throws -> [OfflineRegionRecord]
    func deleteRegions(forTripId tripId: String) async throws
    func deleteRegions(forTripId tripId: String, stageId: String) async throws
}

public extension OfflineTileStorageClient {
    func totalBytesOnDisk(forTripId tripId: String) async throws -> Int64 {
        let regions = try await listRegions(forTripId: tripId)
        return regions.reduce(Int64(0)) { $0 + $1.bytesOnDisk }
    }
}

public enum OfflineVectorPackError: Error, Sendable, Equatable {
    case emptyRouteGeometry
    case storageFailure(String)
}

/// Coordinates atomic "Offline Ready" packs combining:
/// 1. MapLibre corridor vector tile packs (via `OfflineTileStorageClient` / `MLNOfflineStorage`), and
/// 2. SwiftData amenities, surface breakdown, and sector weather bundles (via `CadenceServices.OfflinePackService`).
public actor OfflineVectorPackManager {
    private let tileStorage: any OfflineTileStorageClient
    private let styleProvider: CadenceMapStyleProvider
    private let dataPackService: OfflinePackService?

    public init(
        tileStorage: any OfflineTileStorageClient,
        styleProvider: CadenceMapStyleProvider = CadenceMapStyleProvider(),
        dataPackService: OfflinePackService? = nil
    ) {
        self.tileStorage = tileStorage
        self.styleProvider = styleProvider
        self.dataPackService = dataPackService
    }

    /// Estimates the offline vector tile footprint for a trip before the user commits to downloading.
    public nonisolated func estimateStorage(
        for trip: TripProfile,
        bufferKm: Double = CorridorTileBoundsCalculator.defaultBufferKm,
        maxSegmentLengthKm: Double = CorridorTileBoundsCalculator.defaultMaxSegmentLengthKm,
        minZoom: Double = CorridorTileBoundsCalculator.defaultMinZoom,
        maxZoom: Double = CorridorTileBoundsCalculator.defaultMaxZoom
    ) -> OfflinePackStorageEstimate {
        let regions = CorridorTileBoundsCalculator.buildCorridorRegions(
            for: trip,
            bufferKm: bufferKm,
            maxSegmentLengthKm: maxSegmentLengthKm,
            minZoom: minZoom,
            maxZoom: maxZoom
        )
        return CorridorTileBoundsCalculator.estimatePackStorage(regions: regions)
    }

    /// Atomically downloads both the SwiftData offline assets (POIs, surface, weather) and the
    /// corridor vector map tile packs for every stage in `trip`.
    public func downloadOfflineReadyPack(
        for trip: TripProfile,
        theme: CadenceMapTheme = .tarmacLight,
        lang: CadenceLang = .en,
        ftpWattsOverride: Double? = nil,
        bufferKm: Double = CorridorTileBoundsCalculator.defaultBufferKm,
        maxSegmentLengthKm: Double = CorridorTileBoundsCalculator.defaultMaxSegmentLengthKm,
        minZoom: Double = CorridorTileBoundsCalculator.defaultMinZoom,
        maxZoom: Double = CorridorTileBoundsCalculator.defaultMaxZoom,
        onProgress: (@Sendable (OfflineVectorPackProgress) -> Void)? = nil
    ) async throws -> OfflineVectorPackResult {
        try Task.checkCancellation()

        let regions = CorridorTileBoundsCalculator.buildCorridorRegions(
            for: trip,
            bufferKm: bufferKm,
            maxSegmentLengthKm: maxSegmentLengthKm,
            minZoom: minZoom,
            maxZoom: maxZoom
        )
        guard !regions.isEmpty else {
            throw OfflineVectorPackError.emptyRouteGeometry
        }

        let styleURL = try styleProvider.resolvedStyleURL(for: theme)

        onProgress?(OfflineVectorPackProgress(
            phase: .preparing,
            overallFraction: 0.0,
            completedRegions: 0,
            totalRegions: regions.count,
            bytesDownloaded: 0,
            activeStageId: regions.first?.stageId
        ))

        // Weighting: 30% for SwiftData data bundle (when configured), 70% for vector map tiles
        let hasDataService = dataPackService != nil
        let dataWeight = hasDataService ? 0.30 : 0.0
        let tileWeight = 1.0 - dataWeight

        var dataPackMeta: OfflinePackMeta?
        if let dataPackService {
            onProgress?(OfflineVectorPackProgress(
                phase: .downloadingData,
                overallFraction: 0.05,
                completedRegions: 0,
                totalRegions: regions.count,
                bytesDownloaded: 0,
                activeStageId: regions.first?.stageId
            ))

            let totalRegionsCount = regions.count
            dataPackMeta = try await dataPackService.saveExpeditionPack(
                trip: trip,
                lang: lang,
                ftpWattsOverride: ftpWattsOverride
            ) { stageProgress in
                let stageFrac: Double
                if stageProgress.totalStages > 0 {
                    stageFrac = Double(stageProgress.completedStages) / Double(stageProgress.totalStages)
                } else {
                    stageFrac = stageProgress.phase == .saved ? 1.0 : 0.5
                }
                onProgress?(OfflineVectorPackProgress(
                    phase: .downloadingData,
                    overallFraction: stageFrac * dataWeight,
                    completedRegions: 0,
                    totalRegions: totalRegionsCount,
                    bytesDownloaded: 0,
                    activeStageId: stageProgress.stageId
                ))
            }
        }

        try Task.checkCancellation()

        var downloadedRecords: [OfflineRegionRecord] = []
        downloadedRecords.reserveCapacity(regions.count)
        var cumulativeBytes: Int64 = 0

        for (idx, region) in regions.enumerated() {
            try Task.checkCancellation()
            let baseBytes = cumulativeBytes
            let totalRegionsCount = regions.count
            let stageId = region.stageId

            let record = try await tileStorage.downloadRegion(region, styleURL: styleURL) { regProgress in
                let regionOverall = (Double(idx) + regProgress.fractionCompleted) / Double(totalRegionsCount)
                onProgress?(OfflineVectorPackProgress(
                    phase: .downloadingMapTiles,
                    overallFraction: dataWeight + regionOverall * tileWeight,
                    completedRegions: idx,
                    totalRegions: totalRegionsCount,
                    bytesDownloaded: baseBytes + regProgress.completedBytes,
                    activeStageId: stageId
                ))
            }

            downloadedRecords.append(record)
            cumulativeBytes += record.bytesOnDisk

            let completedCount = idx + 1
            onProgress?(OfflineVectorPackProgress(
                phase: .downloadingMapTiles,
                overallFraction: dataWeight + (Double(completedCount) / Double(totalRegionsCount)) * tileWeight,
                completedRegions: completedCount,
                totalRegions: totalRegionsCount,
                bytesDownloaded: cumulativeBytes,
                activeStageId: stageId
            ))
        }

        onProgress?(OfflineVectorPackProgress(
            phase: .completed,
            overallFraction: 1.0,
            completedRegions: regions.count,
            totalRegions: regions.count,
            bytesDownloaded: cumulativeBytes,
            activeStageId: regions.last?.stageId
        ))

        return OfflineVectorPackResult(
            tripId: trip.id,
            regions: downloadedRecords,
            totalBytesOnDisk: cumulativeBytes,
            dataPackMeta: dataPackMeta
        )
    }

    /// Returns per-stage storage summaries so the UI can display exact megabytes per day/stage.
    public func stageStorageSummaries(forTripId tripId: String) async throws -> [OfflineStageStorageSummary] {
        let records = try await tileStorage.listRegions(forTripId: tripId)
        var grouped: [String: [OfflineRegionRecord]] = [:]
        for rec in records {
            grouped[rec.stageId, default: []].append(rec)
        }

        return grouped.keys.sorted().map { stageId in
            let list = grouped[stageId] ?? []
            let totalBytes = list.reduce(Int64(0)) { $0 + $1.bytesOnDisk }
            let totalTiles = list.reduce(UInt64(0)) { $0 + $1.completedResources }
            return OfflineStageStorageSummary(
                tripId: tripId,
                stageId: stageId,
                regionCount: list.count,
                tileCount: totalTiles,
                bytesOnDisk: totalBytes
            )
        }
    }

    /// Deletes a single stage's vector tile regions from disk without touching other stages.
    public func deleteStageOfflineTiles(tripId: String, stageId: String) async throws {
        try await tileStorage.deleteRegions(forTripId: tripId, stageId: stageId)
    }

    /// Deletes all vector tile regions AND the SwiftData offline pack record for a trip.
    public func deleteTripOfflinePack(tripId: String) async throws {
        try await tileStorage.deleteRegions(forTripId: tripId)
        if let dataPackService {
            try await dataPackService.deleteExpeditionPack(tripId: tripId)
        }
    }
}

// MARK: - Live MapLibre Native iOS Storage Client

#if os(iOS) && canImport(MapLibre)

private struct MapLibrePackContext: Codable, Sendable {
    let regionId: String
    let tripId: String
    let stageId: String
    let segmentIndex: Int
    let downloadedAt: Date
}

/// Live iOS implementation backed by `MLNOfflineStorage.shared`.
public final class MapLibreOfflineTileStorageClient: OfflineTileStorageClient, @unchecked Sendable {
    public init() {}

    public func downloadRegion(
        _ region: CorridorTileRegion,
        styleURL: URL,
        onProgress: @escaping @Sendable (OfflineRegionDownloadProgress) -> Void
    ) async throws -> OfflineRegionRecord {
        let bounds = MLNCoordinateBounds(
            sw: CLLocationCoordinate2D(latitude: region.bounds.southWest.lat, longitude: region.bounds.southWest.lon),
            ne: CLLocationCoordinate2D(latitude: region.bounds.northEast.lat, longitude: region.bounds.northEast.lon)
        )
        let tileRegion = MLNTilePyramidOfflineRegion(
            styleURL: styleURL,
            bounds: bounds,
            fromZoomLevel: region.minZoom,
            toZoomLevel: region.maxZoom
        )

        let now = Date()
        let contextPayload = MapLibrePackContext(
            regionId: region.id,
            tripId: region.tripId,
            stageId: region.stageId,
            segmentIndex: region.segmentIndex,
            downloadedAt: now
        )
        let contextData = try JSONEncoder().encode(contextPayload)

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.main.async {
                let storage = MLNOfflineStorage.shared
                storage.addPack(for: tileRegion, withContext: contextData) { pack, error in
                    if let error {
                        continuation.resume(throwing: OfflineVectorPackError.storageFailure(error.localizedDescription))
                        return
                    }
                    guard let pack else {
                        continuation.resume(throwing: OfflineVectorPackError.storageFailure("MLNOfflinePack unavailable"))
                        return
                    }

                    final class ObservationBox: @unchecked Sendable {
                        var progressObserver: NSObjectProtocol?
                        var errorObserver: NSObjectProtocol?
                        var finished = false
                    }
                    let box = ObservationBox()

                    let cleanup: @Sendable () -> Void = {
                        if let obs = box.progressObserver {
                            NotificationCenter.default.removeObserver(obs)
                            box.progressObserver = nil
                        }
                        if let obs = box.errorObserver {
                            NotificationCenter.default.removeObserver(obs)
                            box.errorObserver = nil
                        }
                    }

                    box.progressObserver = NotificationCenter.default.addObserver(
                        forName: .MLNOfflinePackProgressChanged,
                        object: pack,
                        queue: .main
                    ) { _ in
                        guard !box.finished else { return }
                        let prog = pack.progress
                        onProgress(OfflineRegionDownloadProgress(
                            regionId: region.id,
                            completedResources: prog.countOfResourcesCompleted,
                            expectedResources: prog.countOfResourcesExpected,
                            completedBytes: Int64(prog.countOfBytesCompleted)
                        ))
                        if pack.state == .complete {
                            box.finished = true
                            cleanup()
                            continuation.resume(returning: OfflineRegionRecord(
                                id: region.id,
                                tripId: region.tripId,
                                stageId: region.stageId,
                                segmentIndex: region.segmentIndex,
                                completedResources: prog.countOfResourcesCompleted,
                                bytesOnDisk: Int64(prog.countOfBytesCompleted),
                                downloadedAt: now
                            ))
                        }
                    }

                    box.errorObserver = NotificationCenter.default.addObserver(
                        forName: .MLNOfflinePackError,
                        object: pack,
                        queue: .main
                    ) { note in
                        guard !box.finished else { return }
                        box.finished = true
                        cleanup()
                        let err = note.userInfo?[MLNOfflinePackUserInfoKey.error] as? Error
                        continuation.resume(
                            throwing: OfflineVectorPackError.storageFailure(
                                err?.localizedDescription ?? "Unknown MapLibre offline error"
                            )
                        )
                    }

                    pack.resume()
                }
            }
        }
    }

    public func listRegions(forTripId tripId: String?) async throws -> [OfflineRegionRecord] {
        await MainActor.run {
            let packs = MLNOfflineStorage.shared.packs ?? []
            return packs.compactMap { pack -> OfflineRegionRecord? in
                guard let ctx = try? JSONDecoder().decode(MapLibrePackContext.self, from: pack.context) else {
                    return nil
                }
                if let tripId, ctx.tripId != tripId {
                    return nil
                }
                let prog = pack.progress
                return OfflineRegionRecord(
                    id: ctx.regionId,
                    tripId: ctx.tripId,
                    stageId: ctx.stageId,
                    segmentIndex: ctx.segmentIndex,
                    completedResources: prog.countOfResourcesCompleted,
                    bytesOnDisk: Int64(prog.countOfBytesCompleted),
                    downloadedAt: ctx.downloadedAt
                )
            }
        }
    }

    public func deleteRegions(forTripId tripId: String) async throws {
        try await deleteMatchingPacks { $0.tripId == tripId }
    }

    public func deleteRegions(forTripId tripId: String, stageId: String) async throws {
        try await deleteMatchingPacks { $0.tripId == tripId && $0.stageId == stageId }
    }

    private func deleteMatchingPacks(
        _ predicate: @escaping @Sendable (MapLibrePackContext) -> Bool
    ) async throws {
        let matchingPacks: [MLNOfflinePack] = await MainActor.run {
            let packs = MLNOfflineStorage.shared.packs ?? []
            return packs.filter { pack in
                guard let ctx = try? JSONDecoder().decode(MapLibrePackContext.self, from: pack.context) else {
                    return false
                }
                return predicate(ctx)
            }
        }

        for pack in matchingPacks {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                DispatchQueue.main.async {
                    MLNOfflineStorage.shared.removePack(pack) { error in
                        if let error {
                            continuation.resume(throwing: OfflineVectorPackError.storageFailure(error.localizedDescription))
                        } else {
                            continuation.resume()
                        }
                    }
                }
            }
        }
    }
}

#endif
