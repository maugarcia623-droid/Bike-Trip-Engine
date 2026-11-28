import Foundation
import Testing
import CadenceCore
@testable import CadenceMap

private actor MockOfflineTileStorageClient: OfflineTileStorageClient {
    private var records: [OfflineRegionRecord] = []
    private var simulatedBytesPerRegion: Int64

    init(simulatedBytesPerRegion: Int64 = 1_500_000) {
        self.simulatedBytesPerRegion = simulatedBytesPerRegion
    }

    func downloadRegion(
        _ region: CorridorTileRegion,
        styleURL: URL,
        onProgress: @escaping @Sendable (OfflineRegionDownloadProgress) -> Void
    ) async throws -> OfflineRegionRecord {
        try Task.checkCancellation()
        let halfBytes = simulatedBytesPerRegion / 2
        let expected = UInt64(max(1, region.estimatedTileCount))
        onProgress(OfflineRegionDownloadProgress(
            regionId: region.id,
            completedResources: expected / 2,
            expectedResources: expected,
            completedBytes: halfBytes
        ))
        onProgress(OfflineRegionDownloadProgress(
            regionId: region.id,
            completedResources: expected,
            expectedResources: expected,
            completedBytes: simulatedBytesPerRegion
        ))

        let rec = OfflineRegionRecord(
            id: region.id,
            tripId: region.tripId,
            stageId: region.stageId,
            segmentIndex: region.segmentIndex,
            completedResources: expected,
            bytesOnDisk: simulatedBytesPerRegion
        )
        records.removeAll { $0.id == rec.id }
        records.append(rec)
        return rec
    }

    func listRegions(forTripId tripId: String?) async throws -> [OfflineRegionRecord] {
        guard let tripId else { return records }
        return records.filter { $0.tripId == tripId }
    }

    func deleteRegions(forTripId tripId: String) async throws {
        records.removeAll { $0.tripId == tripId }
    }

    func deleteRegions(forTripId tripId: String, stageId: String) async throws {
        records.removeAll { $0.tripId == tripId && $0.stageId == stageId }
    }
}

private final class ProgressRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [OfflineVectorPackProgress] = []

    func append(_ item: OfflineVectorPackProgress) {
        lock.lock()
        items.append(item)
        lock.unlock()
    }

    func snapshot() -> [OfflineVectorPackProgress] {
        lock.lock()
        defer { lock.unlock() }
        return items
    }
}

@Suite("Corridor Tile Bounds & Offline Vector Pack Manager")
struct OfflineVectorPackManagerTests {
    @Test("Corridor slicing saves huge area compared to a single diagonal bounding box")
    func corridorSlicingReducesArea() {
        // Diagonal 110km route across northern France
        let coords = (0...20).map { i in
            let t = Double(i) / 20.0
            return LatLon(lat: 48.5 + t * 0.7, lon: 2.0 + t * 1.0)
        }

        let fullBoxArea = MapCoordinateBounds.enclosing(coords)!.expanded(byKm: 2.5).approximateAreaKm2
        let regions = CorridorTileBoundsCalculator.buildCorridorRegions(
            tripId: "t1",
            stageId: "s1",
            coordinates: coords,
            bufferKm: 2.5,
            maxSegmentLengthKm: 20.0
        )
        let corridorTotalArea = regions.reduce(0.0) { $0 + $1.bounds.approximateAreaKm2 }

        #expect(regions.count >= 4)
        #expect(corridorTotalArea < fullBoxArea * 0.45)

        let estimate = CorridorTileBoundsCalculator.estimatePackStorage(regions: regions)
        #expect(estimate.regionCount == regions.count)
        #expect(estimate.estimatedTileCount > 0)
        #expect(estimate.estimatedBytes > 0)
    }

    @Test("OfflineVectorPackManager downloads multi-stage pack, reports per-stage storage, and deletes cleanly")
    func multiStageDownloadAndDelete() async throws {
        let storage = MockOfflineTileStorageClient(simulatedBytesPerRegion: 1_200_000)
        let manager = OfflineVectorPackManager(tileStorage: storage)

        let stage1 = TripStage(
            id: "stage-1",
            dayNumber: 1,
            departureDate: "2026-07-01",
            departureTime: "07:00",
            route: RouteParams(
                distanceKm: 40,
                coordinates: [LatLon(48.85, 2.35), LatLon(48.95, 2.45), LatLon(49.05, 2.55)]
            ),
            office: OfficeConstraints(),
            weather: WeatherCondition()
        )
        let stage2 = TripStage(
            id: "stage-2",
            dayNumber: 2,
            departureDate: "2026-07-02",
            departureTime: "07:30",
            route: RouteParams(
                distanceKm: 35,
                coordinates: [LatLon(49.05, 2.55), LatLon(49.20, 2.70)]
            ),
            office: OfficeConstraints(),
            weather: WeatherCondition()
        )
        let trip = TripProfile(
            id: "expedition-42",
            name: "Loire Gravel 2-Day",
            tag: "bikepacking",
            route: stage1.route,
            stages: [stage1, stage2]
        )

        let recorder = ProgressRecorder()
        let result = try await manager.downloadOfflineReadyPack(
            for: trip,
            theme: .oledDark,
            maxSegmentLengthKm: 25.0
        ) { progress in
            recorder.append(progress)
        }

        #expect(result.tripId == "expedition-42")
        #expect(result.regions.count >= 2)
        #expect(result.totalBytesOnDisk == Int64(result.regions.count) * 1_200_000)

        let events = recorder.snapshot()
        #expect(events.first?.phase == .preparing)
        #expect(events.last?.phase == .completed)
        #expect(events.last?.overallFraction == 1.0)

        // Check per-stage storage summaries
        let summaries = try await manager.stageStorageSummaries(forTripId: "expedition-42")
        #expect(summaries.map(\.stageId) == ["stage-1", "stage-2"])

        // Delete stage-1 only; stage-2 must remain intact
        try await manager.deleteStageOfflineTiles(tripId: "expedition-42", stageId: "stage-1")
        let afterStageDelete = try await manager.stageStorageSummaries(forTripId: "expedition-42")
        #expect(afterStageDelete.map(\.stageId) == ["stage-2"])

        // Delete full trip pack
        try await manager.deleteTripOfflinePack(tripId: "expedition-42")
        let afterTripDelete = try await manager.stageStorageSummaries(forTripId: "expedition-42")
        #expect(afterTripDelete.isEmpty)
    }

    @Test("OfflineVectorPackManager throws emptyRouteGeometry when trip has no coordinates")
    func emptyGeometryThrows() async {
        let storage = MockOfflineTileStorageClient()
        let manager = OfflineVectorPackManager(tileStorage: storage)
        let emptyTrip = TripProfile(id: "empty", name: "No GPX", tag: "road")

        await #expect(throws: OfflineVectorPackError.emptyRouteGeometry) {
            try await manager.downloadOfflineReadyPack(for: emptyTrip)
        }
    }
}
