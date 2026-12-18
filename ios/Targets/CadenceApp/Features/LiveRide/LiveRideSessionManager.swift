import Foundation
import CoreLocation
import SwiftUI
import UIKit
import Observation
import CadenceCore
import CadenceDesignSystem

public enum HydrationReminderCadence: String, Codable, CaseIterable, Sendable, Identifiable {
    case auto
    case min15
    case min20
    case min25
    case min30
    case off

    public var id: String { rawValue }

    public static func resolvedIntervalSeconds(
        cadence: HydrationReminderCadence,
        temperatureC: Double
    ) -> Int? {
        switch cadence {
        case .off: return nil
        case .min15: return 15 * 60
        case .min20: return 20 * 60
        case .min25: return 25 * 60
        case .min30: return 30 * 60
        case .auto:
            if temperatureC <= 12.0 { return 25 * 60 }
            if temperatureC <= 22.0 { return 20 * 60 }
            return 15 * 60
        }
    }
}

@Observable
@MainActor
public final class LiveRideSessionManager: NSObject {
    // MARK: - Session Configuration
    public let trip: TripProfile
    public let riderSpecs: RiderBikeSpecs
    public let amenities: [StageAmenity]
    public let climbs: [DetectedClimb]
    public let lang: CadenceLang
    public let plannedSpeedKmH: Double

    // MARK: - Live State
    public var isRunning: Bool = false
    public var isPaused: Bool = false
    public var isFinished: Bool = false
    public var isSimulating: Bool = false
    public var keepScreenAwake: Bool = true {
        didSet {
            syncIdleTimer()
        }
    }

    public var elapsedSeconds: Int = 0
    public var movingSeconds: Int = 0
    public var progressKm: Double = 0
    public var remainingKm: Double
    public var progressFraction: Double = 0
    public var distanceFromRouteM: Double = 0
    public var isOffRoute: Bool = false
    public var isFreeRideMode: Bool
    public let hasPlannedPolyline: Bool
    public var currentSpeedKmH: Double = 0
    public var liveEtaHHMM: String = "--:--"

    public var currentCoordinate: LatLon?
    public var snappedCoordinate: LatLon?
    public var hasGpsFix: Bool = false
    public var gpsAuthorizationStatus: CLAuthorizationStatus = .notDetermined

    // MARK: - Fuel & Hydration Timers
    public let eatIntervalSeconds: Int?
    public let sipIntervalSeconds: Int?
    public var isFuelReminderEnabled: Bool { eatIntervalSeconds != nil }
    public var isHydrationReminderEnabled: Bool { sipIntervalSeconds != nil }
    public var eatDueAt: Date?
    public var sipDueAt: Date?
    public var eatCountdownSeconds: Int
    public var sipCountdownSeconds: Int
    public var snacksLogged: Int = 0
    public var sipsLogged: Int = 0

    public var upcoming: LiveUpcomingSnapshot = .empty
    public var onStateDidChange: ((LiveRideSessionManager) -> Void)?
    public var onDidFinish: (() -> Void)?

    // MARK: - Internals
    private let snapper: LiveRouteSnapper
    private let pinnedAmenityIds: Set<String>
    private let locationManager: CLLocationManager
    private var backgroundActivitySession: CLBackgroundActivitySession?
    private var tickTask: Task<Void, Never>?
    private var didAlertEatDue = false
    private var didAlertSipDue = false
    private var didAlertOffRoute = false
    private var lastAcceptedLocation: CLLocation?
    public private(set) var rideStartDate: Date?
    public private(set) var pauseStartedAt: Date?
    public private(set) var accumulatedPausedSeconds: TimeInterval = 0
    private var pausedEatRemaining: TimeInterval?
    private var pausedSipRemaining: TimeInterval?

    public var isEatDue: Bool { isFuelReminderEnabled && eatCountdownSeconds <= 0 }
    public var isSipDue: Bool { isHydrationReminderEnabled && sipCountdownSeconds <= 0 }

    public var averageSpeedKmH: Double {
        guard movingSeconds >= 10, progressKm > 0.05 else {
            return currentSpeedKmH > 1 ? currentSpeedKmH : plannedSpeedKmH
        }
        return progressKm / (Double(movingSeconds) / 3600.0)
    }

    public init(
        trip: TripProfile,
        riderSpecs: RiderBikeSpecs,
        amenities: [StageAmenity],
        climbs: [DetectedClimb],
        plannedSpeedKmH: Double,
        carbsPerHr: Int,
        hydrationCadence: HydrationReminderCadence = .auto,
        lang: CadenceLang
    ) {
        self.trip = trip
        self.riderSpecs = riderSpecs
        self.amenities = amenities
        self.climbs = climbs
        self.plannedSpeedKmH = max(12.0, plannedSpeedKmH)
        self.lang = lang

        let coords = trip.route.coordinates ?? []
        self.hasPlannedPolyline = coords.count >= 2 && trip.route.routeMode != "manual-radius"
        let explicitFreeRide = (trip.customChips ?? []).contains("free-ride")
        self.isFreeRideMode = explicitFreeRide || !self.hasPlannedPolyline
        self.snapper = LiveRouteSnapper(coordinates: coords, fallbackDistanceKm: trip.route.distanceKm)
        self.remainingKm = self.snapper.totalDistanceKm
        self.pinnedAmenityIds = Set((trip.pinnedAmenities ?? []).map(\.id))

        let eatSec = LiveActivityPlanEngine.eatIntervalSeconds(
            carbsPerHr: carbsPerHr,
            requiresOnBikeFuel: carbsPerHr > 0
        )
        let sipSec = HydrationReminderCadence.resolvedIntervalSeconds(
            cadence: hydrationCadence,
            temperatureC: trip.weather.temperatureC
        )
        self.eatIntervalSeconds = eatSec
        self.sipIntervalSeconds = sipSec
        let now = Date()
        if let eatSec {
            self.eatDueAt = now.addingTimeInterval(TimeInterval(eatSec))
            self.eatCountdownSeconds = eatSec
        } else {
            self.eatDueAt = nil
            self.eatCountdownSeconds = Int.max
        }
        if let sipSec {
            // Stagger initial sip & eat deadlines by 5 min if they would otherwise collide
            let staggeredSipSec: Int
            if let eatSec, abs(sipSec - eatSec) < 240 {
                staggeredSipSec = max(600, sipSec - 300)
            } else {
                staggeredSipSec = sipSec
            }
            self.sipDueAt = now.addingTimeInterval(TimeInterval(staggeredSipSec))
            self.sipCountdownSeconds = staggeredSipSec
        } else {
            self.sipDueAt = nil
            self.sipCountdownSeconds = Int.max
        }

        self.locationManager = CLLocationManager()
        super.init()

        self.locationManager.delegate = self
        self.locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        self.locationManager.activityType = .fitness
        self.locationManager.distanceFilter = 5
        self.locationManager.pausesLocationUpdatesAutomatically = false
        if Self.supportsBackgroundLocation {
            self.locationManager.allowsBackgroundLocationUpdates = true
            self.locationManager.showsBackgroundLocationIndicator = true
        }
        self.gpsAuthorizationStatus = self.locationManager.authorizationStatus
        self.snappedCoordinate = coords.first
        self.recomputeDerivedMetrics()
    }

    private static var supportsBackgroundLocation: Bool {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
        return modes.contains("location")
    }

    // MARK: - Lifecycle

    public func applyCheckpoint(_ checkpoint: LiveRideCheckpoint) {
        self.progressKm = max(0.0, min(snapper.totalDistanceKm, checkpoint.progressKm))
        self.remainingKm = max(0.0, snapper.totalDistanceKm - self.progressKm)
        self.progressFraction = snapper.totalDistanceKm > 0 ? min(1.0, self.progressKm / snapper.totalDistanceKm) : 0
        self.elapsedSeconds = max(0, checkpoint.elapsedSeconds)
        self.movingSeconds = max(0, checkpoint.movingSeconds)
        self.snacksLogged = max(0, checkpoint.snacksLogged)
        self.sipsLogged = max(0, checkpoint.sipsLogged)
        self.isPaused = checkpoint.isPaused
        self.isFreeRideMode = checkpoint.isFreeRideMode
        self.rideStartDate = checkpoint.rideStartDate ?? Date().addingTimeInterval(-TimeInterval(self.elapsedSeconds))
        self.pauseStartedAt = checkpoint.pauseStartedAt
        self.accumulatedPausedSeconds = checkpoint.accumulatedPausedSeconds

        if let savedEatDue = checkpoint.eatDueAt, eatIntervalSeconds != nil {
            self.eatDueAt = savedEatDue
            self.eatCountdownSeconds = isPaused
                ? max(0, checkpoint.eatRemainingWhenPaused)
                : Int(ceil(savedEatDue.timeIntervalSinceNow))
            self.pausedEatRemaining = TimeInterval(max(0, checkpoint.eatRemainingWhenPaused))
        }
        if let savedSipDue = checkpoint.sipDueAt, sipIntervalSeconds != nil {
            self.sipDueAt = savedSipDue
            self.sipCountdownSeconds = isPaused
                ? max(0, checkpoint.sipRemainingWhenPaused)
                : Int(ceil(savedSipDue.timeIntervalSinceNow))
            self.pausedSipRemaining = TimeInterval(max(0, checkpoint.sipRemainingWhenPaused))
        }
        if let coord = snapper.coordinate(atDistanceKm: self.progressKm) {
            self.snappedCoordinate = coord
        }
        self.recomputeDerivedMetrics()
    }

    public func start(resumingFromCheckpoint: Bool = false) {
        guard !isRunning else { return }
        isRunning = true
        isFinished = false
        if !resumingFromCheckpoint {
            isPaused = false
            let now = Date()
            rideStartDate = now
            accumulatedPausedSeconds = 0
            pauseStartedAt = nil
            if let eatSec = eatIntervalSeconds {
                eatDueAt = now.addingTimeInterval(TimeInterval(eatSec))
                eatCountdownSeconds = eatSec
            } else {
                eatDueAt = nil
                eatCountdownSeconds = Int.max
            }
            if let sipSec = sipIntervalSeconds {
                let staggeredSipSec: Int
                if let eatSec = eatIntervalSeconds, abs(sipSec - eatSec) < 240 {
                    staggeredSipSec = max(600, sipSec - 300)
                } else {
                    staggeredSipSec = sipSec
                }
                sipDueAt = now.addingTimeInterval(TimeInterval(staggeredSipSec))
                sipCountdownSeconds = staggeredSipSec
            } else {
                sipDueAt = nil
                sipCountdownSeconds = Int.max
            }
        } else {
            refreshClocksFromWallTime(notify: false)
        }
        syncIdleTimer()

        if Self.supportsBackgroundLocation && backgroundActivitySession == nil {
            backgroundActivitySession = CLBackgroundActivitySession()
        }

        let status = locationManager.authorizationStatus
        gpsAuthorizationStatus = status
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationManager.startUpdatingLocation()
        }

        startTickLoop()
    }

    public func togglePause() {
        isPaused.toggle()
        if isPaused {
            pauseStartedAt = Date()
            pausedEatRemaining = eatDueAt.map { max(0, $0.timeIntervalSinceNow) }
            pausedSipRemaining = sipDueAt.map { max(0, $0.timeIntervalSinceNow) }
        } else {
            if let pauseStartedAt {
                accumulatedPausedSeconds += Date().timeIntervalSince(pauseStartedAt)
            }
            pauseStartedAt = nil
            if let eatIntervalSeconds {
                eatDueAt = Date().addingTimeInterval(pausedEatRemaining ?? TimeInterval(eatIntervalSeconds))
            } else {
                eatDueAt = nil
            }
            if sipIntervalSeconds != nil {
                sipDueAt = pausedSipRemaining.map { Date().addingTimeInterval($0) }
            }
            pausedEatRemaining = nil
            pausedSipRemaining = nil
            refreshClocksFromWallTime(notify: false)
        }
        CadenceHaptics.impact(.medium)
        onStateDidChange?(self)
    }

    public func toggleSimulation() {
        isSimulating.toggle()
        CadenceHaptics.selection()
        if isSimulating {
            isPaused = false
            if currentSpeedKmH < 10 {
                currentSpeedKmH = max(24.0, plannedSpeedKmH)
            }
            if snappedCoordinate == nil {
                snappedCoordinate = snapper.coordinate(atDistanceKm: progressKm)
            }
            recomputeDerivedMetrics()
        }
    }

    public func finishRide() {
        isRunning = false
        isPaused = false
        isSimulating = false
        isFinished = true
        tickTask?.cancel()
        tickTask = nil
        locationManager.stopUpdatingLocation()
        backgroundActivitySession?.invalidate()
        backgroundActivitySession = nil
        UIApplication.shared.isIdleTimerDisabled = false
        CadenceHaptics.success()
        onDidFinish?()
    }

    public func teardown() {
        tickTask?.cancel()
        tickTask = nil
        locationManager.stopUpdatingLocation()
        backgroundActivitySession?.invalidate()
        backgroundActivitySession = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    // MARK: - Rider Actions

    public func logSnack() {
        snacksLogged += 1
        if let eatIntervalSeconds {
            eatDueAt = Date().addingTimeInterval(TimeInterval(eatIntervalSeconds))
            eatCountdownSeconds = eatIntervalSeconds
            pausedEatRemaining = TimeInterval(eatIntervalSeconds)
        } else {
            eatDueAt = nil
            eatCountdownSeconds = Int.max
        }
        didAlertEatDue = false
        CadenceHaptics.success()
        onStateDidChange?(self)
    }

    public func logSip() {
        sipsLogged += 1
        if let sipIntervalSeconds {
            sipDueAt = Date().addingTimeInterval(TimeInterval(sipIntervalSeconds))
            sipCountdownSeconds = sipIntervalSeconds
            pausedSipRemaining = TimeInterval(sipIntervalSeconds)
        } else {
            sipDueAt = nil
            sipCountdownSeconds = Int.max
        }
        didAlertSipDue = false
        CadenceHaptics.impact(.light)
        onStateDidChange?(self)
    }

    public func skipSnack(nextIntervalSeconds: Int? = nil) {
        if let nextSec = nextIntervalSeconds ?? eatIntervalSeconds {
            eatDueAt = Date().addingTimeInterval(TimeInterval(nextSec))
            eatCountdownSeconds = nextSec
            pausedEatRemaining = TimeInterval(nextSec)
        } else {
            eatDueAt = nil
            eatCountdownSeconds = Int.max
        }
        didAlertEatDue = false
        CadenceHaptics.impact(.light)
        onStateDidChange?(self)
    }

    public func skipSip() {
        if let sipIntervalSeconds {
            sipDueAt = Date().addingTimeInterval(TimeInterval(sipIntervalSeconds))
            sipCountdownSeconds = sipIntervalSeconds
            pausedSipRemaining = TimeInterval(sipIntervalSeconds)
        } else {
            sipDueAt = nil
            sipCountdownSeconds = Int.max
        }
        didAlertSipDue = false
        CadenceHaptics.impact(.light)
        onStateDidChange?(self)
    }

    public func snoozeSnack(bySeconds seconds: Int = 300) {
        guard eatIntervalSeconds != nil else { return }
        eatDueAt = Date().addingTimeInterval(TimeInterval(seconds))
        eatCountdownSeconds = seconds
        pausedEatRemaining = TimeInterval(seconds)
        didAlertEatDue = false
        CadenceHaptics.impact(.light)
        onStateDidChange?(self)
    }

    public func snoozeSip(bySeconds seconds: Int = 300) {
        guard sipIntervalSeconds != nil else { return }
        sipDueAt = Date().addingTimeInterval(TimeInterval(seconds))
        sipCountdownSeconds = seconds
        pausedSipRemaining = TimeInterval(seconds)
        didAlertSipDue = false
        CadenceHaptics.impact(.light)
        onStateDidChange?(self)
    }

    public func refreshClocksFromWallTime(notify: Bool = true) {
        guard isRunning, !isPaused, !isFinished else { return }
        if !isSimulating, let rideStartDate {
            elapsedSeconds = max(0, Int(Date().timeIntervalSince(rideStartDate) - accumulatedPausedSeconds))
        }
        if let eatDueAt {
            eatCountdownSeconds = Int(ceil(eatDueAt.timeIntervalSinceNow))
        } else {
            eatCountdownSeconds = Int.max
        }
        if let sipDueAt {
            sipCountdownSeconds = Int(ceil(sipDueAt.timeIntervalSinceNow))
        } else {
            sipCountdownSeconds = Int.max
        }
        if notify {
            recomputeDerivedMetrics()
        }
    }

    public func enableFreeRideMode() {
        guard !isFreeRideMode else { return }
        isFreeRideMode = true
        isOffRoute = false
        distanceFromRouteM = 0
        didAlertOffRoute = false
        CadenceHaptics.selection()
        onStateDidChange?(self)
    }

    public func toggleFreeRideMode() {
        guard hasPlannedPolyline else { return }
        isFreeRideMode.toggle()
        if isFreeRideMode {
            isOffRoute = false
            distanceFromRouteM = 0
            didAlertOffRoute = false
        }
        CadenceHaptics.selection()
        onStateDidChange?(self)
    }

    public func requestLocationPermissionIfNeeded() {
        let status = locationManager.authorizationStatus
        gpsAuthorizationStatus = status
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationManager.startUpdatingLocation()
        }
    }

    // MARK: - 1-Second Heartbeat

    private func startTickLoop() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self?.handleTick()
                }
            }
        }
    }

    private func handleTick() {
        guard isRunning, !isPaused, !isFinished else { return }

        if isSimulating {
            elapsedSeconds += 1
            // Advance along the planned polyline at simulated riding speed (4x real-time for fast preview)
            let simSpeed = max(24.0, plannedSpeedKmH)
            currentSpeedKmH = simSpeed
            movingSeconds += 1
            let deltaKm = (simSpeed / 3600.0) * 4.0
            progressKm = min(snapper.totalDistanceKm, progressKm + deltaKm)
            remainingKm = max(0.0, snapper.totalDistanceKm - progressKm)
            progressFraction = snapper.totalDistanceKm > 0 ? min(1.0, progressKm / snapper.totalDistanceKm) : 0
            distanceFromRouteM = 0
            isOffRoute = false
            if let coord = snapper.coordinate(atDistanceKm: progressKm) {
                snappedCoordinate = coord
                currentCoordinate = coord
            }
            if progressKm >= snapper.totalDistanceKm {
                isSimulating = false
            }
        } else if currentSpeedKmH >= 3.0 {
            movingSeconds += 1
        }

        refreshClocksFromWallTime(notify: false)

        if isFuelReminderEnabled && eatCountdownSeconds <= 0 && !didAlertEatDue {
            didAlertEatDue = true
            CadenceHaptics.warning()
        }

        if isHydrationReminderEnabled && sipCountdownSeconds <= 0 && !didAlertSipDue {
            didAlertSipDue = true
            CadenceHaptics.impact(.medium)
        }

        recomputeDerivedMetrics()
    }

    private func applyLocation(_ location: CLLocation) {
        guard isRunning, !isPaused, !isFinished, !isSimulating else { return }
        guard location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= 65 else { return }

        hasGpsFix = true
        let coord = LatLon(location.coordinate.latitude, location.coordinate.longitude)
        currentCoordinate = coord

        if location.speed >= 0 {
            let speedKmH = location.speed * 3.6
            currentSpeedKmH = speedKmH < 1.5 ? 0 : speedKmH
        }

        let deltaGpsKm: Double
        if let prev = lastAcceptedLocation {
            let meters = location.distance(from: prev)
            deltaGpsKm = (meters >= 3.0 && meters <= 500.0) ? (meters / 1000.0) : 0.0
        } else {
            deltaGpsKm = 0.0
        }
        lastAcceptedLocation = location

        if isFreeRideMode {
            progressKm += deltaGpsKm
            remainingKm = max(0.0, snapper.totalDistanceKm - progressKm)
            progressFraction = snapper.totalDistanceKm > 0 ? min(1.0, progressKm / snapper.totalDistanceKm) : 0
            distanceFromRouteM = 0
            isOffRoute = false
            didAlertOffRoute = false
            snappedCoordinate = coord
        } else {
            let snap = snapper.snap(coordinate: coord)
            // Prefer forward progress on the route when close to the line; if detouring off-route,
            // keep advancing distance using real GPS travel so the rider's km counter never freezes.
            if !snap.isOffRoute && snap.progressKm + 0.08 >= progressKm {
                progressKm = max(progressKm, snap.progressKm)
            } else if snap.isOffRoute {
                progressKm += deltaGpsKm
            } else if progressKm == 0 {
                progressKm = snap.progressKm
            }
            remainingKm = max(0.0, snapper.totalDistanceKm - progressKm)
            progressFraction = snapper.totalDistanceKm > 0 ? min(1.0, progressKm / snapper.totalDistanceKm) : 0
            distanceFromRouteM = snap.distanceFromRouteM
            snappedCoordinate = snap.snappedCoordinate

            let wasOffRoute = isOffRoute
            isOffRoute = snap.isOffRoute
            if isOffRoute && !wasOffRoute && !didAlertOffRoute {
                didAlertOffRoute = true
                CadenceHaptics.warning()
            } else if !isOffRoute {
                didAlertOffRoute = false
            }
        }

        recomputeDerivedMetrics()
    }

    private func recomputeDerivedMetrics() {
        let etaSpeed = max(12.0, (currentSpeedKmH >= 8.0 ? currentSpeedKmH * 0.6 + plannedSpeedKmH * 0.4 : plannedSpeedKmH))
        let remainingSec = (remainingKm / etaSpeed) * 3600.0
        liveEtaHHMM = LiveRouteSnapper.formatHHMM(Date().addingTimeInterval(remainingSec))

        upcoming = LiveRouteSnapper.computeUpcoming(
            progressKm: progressKm,
            amenities: amenities,
            pinnedIds: pinnedAmenityIds,
            climbs: climbs,
            speedKmH: etaSpeed,
            targetDateStr: trip.departureDate,
            lang: lang
        )
        onStateDidChange?(self)
    }

    private func syncIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = isRunning && !isFinished && keepScreenAwake
    }
}

extension LiveRideSessionManager: CLLocationManagerDelegate {
    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.gpsAuthorizationStatus = status
            if self.isRunning && (status == .authorizedWhenInUse || status == .authorizedAlways) {
                self.locationManager.startUpdatingLocation()
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor [weak self] in
            self?.applyLocation(latest)
        }
    }
}
