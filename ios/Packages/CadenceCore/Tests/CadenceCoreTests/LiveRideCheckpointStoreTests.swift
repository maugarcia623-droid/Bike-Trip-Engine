import Foundation
import Testing
@testable import CadenceCore

@Suite("LiveRideCheckpointStore Persistence & Recovery")
struct LiveRideCheckpointStoreTests {
    private func makeTempCheckpointURL(_ suffix: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("cadence-checkpoint-tests-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("checkpoint-\(suffix).json", isDirectory: false)
    }

    private func makeSampleCheckpoint(savedAt: Date) -> LiveRideCheckpoint {
        let trip = TripProfile(
            departureDate: "2026-07-10",
            departureTime: "08:00",
            id: "ride-midway-test",
            name: "Vallée de Chevreuse 85k",
            tag: "SPORT",
            route: RouteParams(
                elevationGainM: 840,
                origin: "Paris",
                destination: "Rambouillet",
                distanceKm: 85.0,
                targetSpeedKmH: 28.0
            ),
            arriveAtMode: false
        )

        let rideStart = savedAt.addingTimeInterval(-5420)
        let eatDue = savedAt.addingTimeInterval(480)
        let sipDue = savedAt.addingTimeInterval(180)

        return LiveRideCheckpoint(
            savedAt: savedAt,
            trip: trip,
            riderSpecs: .defaultSpecs,
            amenities: [],
            climbs: [],
            langRaw: "en",
            plannedSpeedKmH: 28.0,
            carbsPerHr: 60,
            activePhaseRaw: "during",
            beforeSteps: [
                LiveRideCheckpointStep(
                    id: "sport-rollout",
                    kind: .readyToRide,
                    badgeTitle: "Rollout",
                    compactLabel: "Rollout",
                    headline: "Roll out at 08:00",
                    targetDate: rideStart,
                    timeHHMM: "08:00",
                    stateRaw: "done"
                )
            ],
            currentBeforeIndex: 0,
            duringDots: [
                LiveRideCheckpointDot(id: "d-1", kind: .hydration, stateRaw: "done"),
                LiveRideCheckpointDot(id: "d-2", kind: .fuel, stateRaw: "done"),
                LiveRideCheckpointDot(id: "d-3", kind: .hydration, stateRaw: "active"),
                LiveRideCheckpointDot(id: "d-4", kind: .fuel, stateRaw: "upcoming")
            ],
            afterSteps: [
                LiveRideCheckpointStep(
                    id: "after-recovery",
                    kind: .recovery,
                    badgeTitle: "Recovery",
                    compactLabel: "Recovery",
                    headline: "Recovery shake within 30 min",
                    targetDate: nil,
                    timeHHMM: "11:30",
                    offsetFromArrivalMinutes: 30,
                    stateRaw: "upcoming"
                )
            ],
            currentAfterIndex: 0,
            fuelLabels: ["Medjool Dates", "Banana", "Rice Cake"],
            fuelLabelIndex: 2,
            hydrationCueHeadline: "Sip 200 ml · 18°C",
            requiresOnBikeFuel: true,
            plannedMidRideStops: [],
            hardDepartureHHMM: "08:00",
            consecutiveSkippedFuelCount: 1,
            lastAlertedStopId: "stop-water-1",
            currentActivityId: "activity-abc-123",
            isSessionRunning: true,
            isPaused: false,
            rideStartDate: rideStart,
            pauseStartedAt: nil,
            accumulatedPausedSeconds: 120,
            elapsedSeconds: 5300,
            movingSeconds: 5180,
            progressKm: 42.6,
            snacksLogged: 3,
            sipsLogged: 7,
            eatIntervalSec: 1800,
            sipIntervalSec: 1200,
            eatDueAt: eatDue,
            sipDueAt: sipDue,
            eatRemainingWhenPaused: 480,
            sipRemainingWhenPaused: 180,
            isFreeRideMode: false
        )
    }

    @Test("Round-trip save and load preserves mid-ride progress without resetting to zero")
    func roundTripPreservesMidRideProgress() {
        let url = makeTempCheckpointURL("roundtrip")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        // ISO8601 Date encoding drops fractional seconds, so anchor on whole seconds
        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        let original = makeSampleCheckpoint(savedAt: now)

        LiveRideCheckpointStore.save(original, to: url)
        let loaded = LiveRideCheckpointStore.load(from: url, now: now.addingTimeInterval(60))

        #expect(loaded != nil)
        #expect(loaded?.trip.id == "ride-midway-test")
        #expect(loaded?.activePhaseRaw == "during")
        #expect(loaded?.progressKm == 42.6)
        #expect(loaded?.elapsedSeconds == 5300)
        #expect(loaded?.movingSeconds == 5180)
        #expect(loaded?.snacksLogged == 3)
        #expect(loaded?.sipsLogged == 7)
        #expect(loaded?.fuelLabelIndex == 2)
        #expect(loaded?.consecutiveSkippedFuelCount == 1)
        #expect(loaded?.duringDots.count == 4)
        #expect(loaded?.duringDots[2].stateRaw == "active")
        #expect(loaded?.eatDueAt == original.eatDueAt)
        #expect(loaded?.sipDueAt == original.sipDueAt)
        #expect(loaded?.isSessionRunning == true)
    }

    @Test("Checkpoints older than 14 hours expire and auto-clean")
    func staleCheckpointExpires() {
        let url = makeTempCheckpointURL("stale")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let savedAt = Date(timeIntervalSince1970: 1_780_000_000)
        let checkpoint = makeSampleCheckpoint(savedAt: savedAt)
        LiveRideCheckpointStore.save(checkpoint, to: url)

        // 13h 59m later -> still fresh
        let almostExpired = savedAt.addingTimeInterval(LiveRideCheckpoint.maxAgeSeconds - 60)
        #expect(LiveRideCheckpointStore.load(from: url, now: almostExpired) != nil)

        // 14h 01m later -> expired and removed
        let expired = savedAt.addingTimeInterval(LiveRideCheckpoint.maxAgeSeconds + 60)
        #expect(LiveRideCheckpointStore.load(from: url, now: expired) == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test("Corrupt checkpoint file returns nil safely")
    func corruptCheckpointReturnsNil() throws {
        let url = makeTempCheckpointURL("corrupt")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{not valid json".utf8).write(to: url)

        #expect(LiveRideCheckpointStore.load(from: url) == nil)
    }

    @Test("Clear removes persisted checkpoint cleanly")
    func clearRemovesCheckpoint() {
        let url = makeTempCheckpointURL("clear")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let now = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970))
        LiveRideCheckpointStore.save(makeSampleCheckpoint(savedAt: now), to: url)
        #expect(LiveRideCheckpointStore.load(from: url, now: now) != nil)

        LiveRideCheckpointStore.clear(at: url)
        #expect(LiveRideCheckpointStore.load(from: url, now: now) == nil)
    }
}
