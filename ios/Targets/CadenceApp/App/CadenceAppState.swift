import Foundation
import SwiftUI
import Observation
import CadenceCore
import CadenceServices
import CadenceDesignSystem

public struct IncomingImportToast: Equatable, Sendable {
    public let id: UUID
    public let tripId: String
    public let tripName: String
    public let distanceKm: Double

    public init(id: UUID = UUID(), tripId: String, tripName: String, distanceKm: Double) {
        self.id = id
        self.tripId = tripId
        self.tripName = tripName
        self.distanceKm = distanceKm
    }
}

@Observable
@MainActor
public final class CadenceAppState {
    // MARK: - Services
    public let store: CadenceStore?
    public let authService: AuthService
    public let weatherService: WeatherService
    public let routeWeatherService: RouteWeatherService
    public let overpassService: OverpassCorridorService
    public let osmSurfaceService: OsmSurfaceService
    public let routeImportService: RouteImportService
    public let planShareService: PlanShareService
    public let locationSearchService: LocationSearchService
    public let routingService: RoutingService
    public let elevationService: ElevationService
    public let overnightFinderService: OvernightFinderService
    public let syncCoordinator: CloudSyncCoordinator?
    public let stravaAuthService: StravaAuthService
    public let headUnitSyncService: HeadUnitSyncService
    public let analyticsService: AnalyticsService

    public static let longRoutePromptThresholdKm: Double = 180.0

    // MARK: - Observable App State
    public var trips: [TripProfile] = []
    public var activeTripId: String?
    public var riderSpecs: RiderBikeSpecs = .defaultSpecs
    public var userProfile: UserProfileDTO = UserProfileDTO()
    public var pendingLongRouteTrip: TripProfile?
    public var slicerInitialDays: Int?

    public var lang: CadenceLang {
        didSet {
            UserDefaults.standard.set(lang.rawValue, forKey: "cadence.lang")
            if didBootstrap && oldValue != lang {
                refreshActiveLiveTimelineIfNeeded()
            }
        }
    }

    public var appearanceMode: CadenceAppearanceMode {
        didSet {
            UserDefaults.standard.set(appearanceMode.rawValue, forKey: "cadence.appearanceMode")
        }
    }

    public var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: "cadence.onboardingCompleted")
        }
    }

    public var weeklyForecast: WeeklyForecast?
    public var syncStatus: SyncBadgeState = .local
    public var authState: AuthState = .signedOut
    public var stravaStatus: StravaConnectionStatus = StravaConnectionStatus(connected: false)
    public var headUnitStatuses: HeadUnitStatuses = HeadUnitStatuses()
    public var lastSyncSummary: String?
    public var lastSyncError: String?
    public var isImporting: Bool = false
    public var importError: String?
    public var incomingImportErrorAlert: String?
    public var incomingImportToast: IncomingImportToast?
    public static let shared = CadenceAppState()

    public var activeLiveRide: LiveRideSessionManager?
    public var isLiveRidePresented: Bool = false
    public let liveTimeline = LiveTimelineCoordinator.shared

    public var navigationPath: [AppDestination] = []
    public var activeSheet: ActiveSheet?
    public var initialRidePlanTabRaw: String?
    public var activeTripAmenities: [StageAmenity] = []

    private var didBootstrap = false
    private var isBootstrapComplete = false
    private var pendingIncomingFileURL: URL?
    private var toastDismissTask: Task<Void, Never>?
    private var authObserverTask: Task<Void, Never>?
    private var debouncedSyncTask: Task<Void, Never>?
    private var lastCloudSyncCompletedAt: Date?

    public init() {
        let resolvedStore = try? CadenceModelContainer.makeStore(allowUnentitledFallback: true)
        self.store = resolvedStore

        let config = SupabaseConfiguration()
        let sharedSupabase = SharedSupabaseClient(configuration: config)
        self.authService = AuthService(sharedClient: sharedSupabase)
        self.weatherService = WeatherService(store: resolvedStore)
        self.routeWeatherService = RouteWeatherService(store: resolvedStore)
        self.overpassService = OverpassCorridorService(store: resolvedStore)
        self.osmSurfaceService = OsmSurfaceService(store: resolvedStore)
        self.routeImportService = RouteImportService(configuration: config)
        self.planShareService = PlanShareService(configuration: config)
        let locService = LocationSearchService()
        self.locationSearchService = locService
        self.routingService = RoutingService()
        self.elevationService = ElevationService()
        self.overnightFinderService = OvernightFinderService(
            locationService: locService,
            overpassService: self.overpassService
        )
        self.syncCoordinator = resolvedStore.map { CloudSyncCoordinator(localStore: $0, sharedClient: sharedSupabase) }
        self.stravaAuthService = StravaAuthService(configuration: config, authService: self.authService)
        self.headUnitSyncService = HeadUnitSyncService(configuration: config, authService: self.authService)
        self.analyticsService = AnalyticsService(configuration: config, authService: self.authService)

        let savedLangRaw = UserDefaults.standard.string(forKey: "cadence.lang")
        self.lang = CadenceLang(rawValue: savedLangRaw ?? "en") ?? .en

        let savedAppearance = UserDefaults.standard.string(forKey: "cadence.appearanceMode")
        self.appearanceMode = CadenceAppearanceMode(rawValue: savedAppearance ?? "system") ?? .system

        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "cadence.onboardingCompleted")

        wireLiveTimelineCallbacks()
    }

    private func wireLiveTimelineCallbacks() {
        CadenceLiveActivityIntentRouter.shared.onAction = { [weak self] action in
            await self?.liveTimeline.handleIntentAction(action)
        }

        liveTimeline.onRequestStartBackgroundRide = { [weak self] trip, amenities, climbs, speed, carbs in
            guard let self else { return }
            self.startLiveRide(
                trip: trip,
                amenities: amenities,
                climbs: climbs,
                plannedSpeedKmH: speed,
                carbsPerHr: carbs,
                presentHUD: false
            )
        }
        liveTimeline.onRequestTogglePause = { [weak self] in
            self?.activeLiveRide?.togglePause()
        }
        liveTimeline.onRequestLogSnack = { [weak self] in
            self?.activeLiveRide?.logSnack()
        }
        liveTimeline.onRequestLogSip = { [weak self] in
            self?.activeLiveRide?.logSip()
        }
        liveTimeline.onRequestSkipSnack = { [weak self] nextSec in
            self?.activeLiveRide?.skipSnack(nextIntervalSeconds: nextSec)
        }
        liveTimeline.onRequestSkipSip = { [weak self] in
            self?.activeLiveRide?.skipSip()
        }
        liveTimeline.onRequestSnoozeSnack = { [weak self] seconds in
            self?.activeLiveRide?.snoozeSnack(bySeconds: seconds)
        }
        liveTimeline.onRequestSnoozeSip = { [weak self] seconds in
            self?.activeLiveRide?.snoozeSip(bySeconds: seconds)
        }
        liveTimeline.onRequestResumeBackgroundRideFromCheckpoint = { [weak self] checkpoint in
            self?.resumeLiveRideFromCheckpoint(checkpoint, presentHUD: false)
        }
        liveTimeline.onRequestIgnoreOffRoute = { [weak self] in
            self?.activeLiveRide?.enableFreeRideMode()
        }
        liveTimeline.onRequestStartFromNotification = { [weak self] tripId in
            guard let self, let trip = self.trips.first(where: { $0.id == tripId }) else { return }
            self.startLiveTimeline(trip: trip, amenities: self.activeTripAmenities)
        }
    }

    public var preferredColorScheme: ColorScheme? {
        switch appearanceMode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    public var activeTrip: TripProfile? {
        if let activeTripId, let found = trips.first(where: { $0.id == activeTripId }) {
            return found
        }
        return trips.first
    }

    // MARK: - Bootstrap & Persistence

    public func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        if let store {
            do {
                let allRecords = try await store.fetchAllTripRecordsIncludingDeleted()
                var loadedTrips = try await store.fetchActiveTrips()
                if allRecords.isEmpty {
                    for sample in SampleTrips.defaultTrips {
                        try await store.upsertTrip(
                            sample,
                            clientUpdatedAt: .distantPast,
                            markNeedsSync: false
                        )
                    }
                    loadedTrips = try await store.fetchActiveTrips()
                } else {
                    let recordById = Dictionary(uniqueKeysWithValues: allRecords.map { ($0.clientId, $0) })
                    // Upgrade untouched initial sample seeds so existing installs get the proper archetype, surface colors, and fresh dates
                    if let legacyIdx = loadedTrips.firstIndex(where: {
                        $0.id == SampleTrips.gravelLoop.id
                            && (($0.route.coordinates?.count ?? 0) == 20 || $0.tag == "gravel")
                    }), let existingRec = recordById[SampleTrips.gravelLoop.id],
                       !existingRec.needsSync, existingRec.serverUpdatedAt == nil {
                        try await store.upsertTrip(
                            SampleTrips.gravelLoop,
                            clientUpdatedAt: .distantPast,
                            markNeedsSync: false
                        )
                        loadedTrips[legacyIdx] = SampleTrips.gravelLoop
                    }
                    if let commuteIdx = loadedTrips.firstIndex(where: {
                        $0.id == SampleTrips.morningCommute.id
                            && (($0.route.coordinates?.count ?? 0) == 5 || $0.tag == "commute")
                    }), let existingRec = recordById[SampleTrips.morningCommute.id],
                       !existingRec.needsSync, existingRec.serverUpdatedAt == nil {
                        try await store.upsertTrip(
                            SampleTrips.morningCommute,
                            clientUpdatedAt: .distantPast,
                            markNeedsSync: false
                        )
                        loadedTrips[commuteIdx] = SampleTrips.morningCommute
                    }
                    // Repair legacy iOS-only tags ("road" / "gravel") that TimelineEngine does not recognize
                    // and previously fell back to Commute + Arrive-by 08:30 when arriveAtMode was nil.
                    for idx in loadedTrips.indices {
                        let lowerTag = loadedTrips[idx].tag.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        if lowerTag == "road" || lowerTag == "gravel" {
                            var repaired = loadedTrips[idx]
                            if lowerTag == "road" {
                                repaired.tag = "SPORT"
                            } else {
                                repaired.tag = repaired.route.distanceKm >= 160 ? "BIKEPACKING" : "ESCAPADE"
                            }
                            if repaired.arriveAtMode == nil {
                                repaired.arriveAtMode = false
                            }
                            try? await store.upsertTrip(
                                repaired,
                                clientUpdatedAt: Date(),
                                markNeedsSync: true
                            )
                            loadedTrips[idx] = repaired
                        }
                    }
                }
                self.trips = loadedTrips
                self.activeTripId = loadedTrips.first?.id

                let profileRecord = try await store.fetchRiderProfile()
                self.riderSpecs = try await store.fetchEffectiveRiderSpecs()
                self.userProfile = profileRecord.profile
                if profileRecord.profile.completedAt != nil {
                    self.hasCompletedOnboarding = true
                }
            } catch {
                self.trips = SampleTrips.defaultTrips
                self.activeTripId = self.trips.first?.id
            }
        } else {
            self.trips = SampleTrips.defaultTrips
            self.activeTripId = self.trips.first?.id
        }

        await refreshHomeForecast()
        await authService.start()
        self.stravaStatus = await stravaAuthService.cachedStatus()
        self.headUnitStatuses = await headUnitSyncService.cachedStatuses()
        if let session = await authService.currentSession() {
            self.authState = .signedIn(session)
            await syncWithCloud(fullSync: false)
        } else {
            self.authState = .signedOut
        }
        await refreshHeadUnitStatuses()
        startAuthStateObserver()

        // Optional launch arguments for automated UI preview & deep-link testing
        let args = ProcessInfo.processInfo.arguments
        if let tabArg = args.first(where: { $0.hasPrefix("--tab=") }) {
            initialRidePlanTabRaw = String(tabArg.dropFirst("--tab=".count))
        }
        if args.contains("--open-ride"), let firstId = activeTripId ?? trips.first?.id {
            navigationPath = [.ridePlan(tripId: firstId)]
        } else if args.contains("--open-tools") {
            navigationPath = [.multiTool(initialTab: nil)]
        } else if args.contains("--open-passport-stamp"), let firstId = activeTripId ?? trips.first?.id {
            navigationPath = [.ridePassport(initialTripId: firstId)]
        } else if args.contains("--open-passport") {
            navigationPath = [.ridePassport(initialTripId: nil)]
        }

        isBootstrapComplete = true
        Task { await analyticsService.track("app_opened", locale: lang.rawValue) }
        if let restored = liveTimeline.restoreFromCheckpointIfNeeded(requireRunningActivity: false) {
            if restored.activePhaseRaw == RideActivityPhase.during.rawValue && restored.isSessionRunning {
                resumeLiveRideFromCheckpoint(restored, presentHUD: false)
            }
        }
        await liveTimeline.scheduleMorningNudgeIfNeeded(trips: trips, riderSpecs: riderSpecs, lang: lang)
        liveTimeline.autoArmForRideDayIfNeeded(
            trips: trips,
            riderSpecs: riderSpecs,
            amenities: activeTripAmenities,
            lang: lang
        )
        if let pendingFile = pendingIncomingFileURL {
            pendingIncomingFileURL = nil
            await processIncomingRouteFileURL(pendingFile)
        }
    }

    public func refreshHomeForecast() async {
        let anchor = activeTrip?.route.coordinates?.first ?? LatLon(48.8566, 2.3522)
        if let forecast = try? await weatherService.fetchWeeklyWeather(lat: anchor.lat, lon: anchor.lon) {
            self.weeklyForecast = forecast
        }
    }

    public func saveTrip(_ trip: TripProfile) async {
        let now = Date()
        let isNewTrip = !trips.contains(where: { $0.id == trip.id })
        var updated = trip
        updated.updatedAt = SyncTimestamp.format(now)
        if let idx = trips.firstIndex(where: { $0.id == updated.id }) {
            trips[idx] = updated
        } else {
            trips.insert(updated, at: 0)
        }
        if isNewTrip {
            let trackLang = lang.rawValue
            let tripTag = updated.tag
            Task { await analyticsService.track("trip_saved", locale: trackLang, props: ["tag": tripTag]) }
        }
        activeTripId = updated.id
        if let store {
            try? await store.upsertTrip(updated, clientUpdatedAt: now)
        }
        await scheduleDebouncedCloudSync()
        await liveTimeline.scheduleMorningNudgeIfNeeded(trips: trips, riderSpecs: riderSpecs, lang: lang)
        refreshActiveLiveTimelineIfNeeded(for: updated)
    }

    public func deleteTrip(_ tripId: String) async {
        if liveTimeline.activeTripId == tripId {
            liveTimeline.endActivity(immediately: true)
        }
        trips.removeAll { $0.id == tripId }
        navigationPath.removeAll { destination in
            if case .ridePlan(let id) = destination { return id == tripId }
            return false
        }
        if pendingLongRouteTrip?.id == tripId {
            pendingLongRouteTrip = nil
        }
        if activeTripId == tripId {
            activeTripId = trips.first?.id
        }
        if let store {
            try? await store.softDeleteTrip(clientId: tripId, deletedAt: Date())
        }
        await scheduleDebouncedCloudSync()
        await liveTimeline.scheduleMorningNudgeIfNeeded(trips: trips, riderSpecs: riderSpecs, lang: lang)
    }

    @discardableResult
    public func duplicateTrip(_ trip: TripProfile) async -> TripProfile {
        let now = Date()
        var copy = trip
        copy.id = UUID().uuidString
        let suffix = lang == .fr ? " (Copie)" : " (Copy)"
        if !copy.name.hasSuffix(suffix) {
            copy.name = "\(copy.name)\(suffix)"
        }
        copy.updatedAt = SyncTimestamp.format(now)
        if let idx = trips.firstIndex(where: { $0.id == trip.id }) {
            trips.insert(copy, at: idx + 1)
        } else {
            trips.insert(copy, at: 0)
        }
        activeTripId = copy.id
        if let store {
            try? await store.upsertTrip(copy, clientUpdatedAt: now)
        }
        await scheduleDebouncedCloudSync()
        return copy
    }

    public func saveRiderSpecs(_ specs: RiderBikeSpecs, profile: UserProfileDTO) async {
        let now = Date()
        self.riderSpecs = specs
        self.userProfile = profile
        if let store {
            let previousActiveBikes = (try? await store.fetchActiveBikes()) ?? []
            let nextBikeIds = Set(specs.bikes.map(\.id))
            for removed in previousActiveBikes where !nextBikeIds.contains(removed.id) {
                try? await store.softDeleteBike(clientId: removed.id, deletedAt: now)
            }
            for (idx, bike) in specs.bikes.enumerated() {
                try? await store.upsertBike(bike, sortOrder: idx, clientUpdatedAt: now)
            }
            try? await store.saveRiderProfile(
                specs: specs,
                userProfile: profile,
                activeTripClientId: activeTripId,
                activeBikeClientId: specs.activeBikeId,
                hasCompletedOnboarding: hasCompletedOnboarding,
                clientUpdatedAt: now
            )
        }
        await scheduleDebouncedCloudSync()
        await liveTimeline.scheduleMorningNudgeIfNeeded(trips: trips, riderSpecs: riderSpecs, lang: lang)
        refreshActiveLiveTimelineIfNeeded()
    }

    public func handleSceneBecameActive() async {
        guard didBootstrap else { return }
        if activeLiveRide == nil,
           let restored = liveTimeline.restoreFromCheckpointIfNeeded(requireRunningActivity: true),
           restored.activePhaseRaw == RideActivityPhase.during.rawValue,
           restored.isSessionRunning {
            resumeLiveRideFromCheckpoint(restored, presentHUD: false)
        }
        activeLiveRide?.refreshClocksFromWallTime()
        liveTimeline.autoArmForRideDayIfNeeded(
            trips: trips,
            riderSpecs: riderSpecs,
            amenities: activeTripAmenities,
            lang: lang
        )
        guard case .signedIn = authState else {
            await refreshHeadUnitStatuses()
            return
        }
        if let last = lastCloudSyncCompletedAt, Date().timeIntervalSince(last) < 5 {
            await refreshHeadUnitStatuses()
            return
        }
        await syncWithCloud(fullSync: false)
        await refreshHeadUnitStatuses()
    }

    public func handleSceneDidEnterBackground() {
        liveTimeline.persistCheckpoint(force: true)
    }

    // MARK: - Head-Unit (Garmin / Wahoo) Sync

    public func refreshHeadUnitStatuses() async {
        guard HeadUnitSyncService.headUnitPushEnabled else { return }
        let next = await headUnitSyncService.fetchStatuses()
        self.headUnitStatuses = next
    }

    public func requestHeadUnitAuthorizeURL(for provider: HeadUnitProvider) async throws -> URL {
        let url = try await headUnitSyncService.requestAuthorizeURL(provider: provider)
        self.headUnitStatuses = await headUnitSyncService.cachedStatuses()
        return url
    }

    public func disconnectHeadUnit(_ provider: HeadUnitProvider) async {
        _ = await headUnitSyncService.disconnect(provider: provider)
        self.headUnitStatuses = await headUnitSyncService.cachedStatuses()
    }

    public func pushCourseToHeadUnit(
        trip: TripProfile,
        provider: HeadUnitProvider,
        options: FitExportOptions
    ) async -> HeadUnitPushResult {
        let result = await headUnitSyncService.pushCourse(
            trip: trip,
            to: provider,
            options: options,
            riderSpecs: riderSpecs
        )
        let trackLang = lang.rawValue
        Task {
            await analyticsService.track(
                "headunit_course_pushed",
                locale: trackLang,
                props: ["provider": provider.rawValue, "success": result.ok ? "true" : "false"]
            )
        }
        return result
    }

    public func syncWithCloud(fullSync: Bool = false) async {
        guard case .signedIn(let session) = authState,
              let syncCoordinator else {
            return
        }
        debouncedSyncTask?.cancel()
        debouncedSyncTask = nil
        syncStatus = .syncing
        lastSyncError = nil
        do {
            _ = try await syncCoordinator.sync(userId: session.user.id, fullSync: fullSync)
            if let store {
                let loadedTrips = try await store.fetchActiveTrips()
                self.trips = loadedTrips
                let profileRecord = try await store.fetchRiderProfile()
                if let activeTripId, loadedTrips.contains(where: { $0.id == activeTripId }) {
                    self.activeTripId = activeTripId
                } else if let profileActive = profileRecord.activeTripClientId,
                          loadedTrips.contains(where: { $0.id == profileActive }) {
                    self.activeTripId = profileActive
                } else {
                    self.activeTripId = loadedTrips.first?.id
                }
                self.riderSpecs = try await store.fetchEffectiveRiderSpecs()
                self.userProfile = profileRecord.profile
                if profileRecord.profile.completedAt != nil || !loadedTrips.isEmpty {
                    self.hasCompletedOnboarding = true
                }
            }
            let completedAt = Date()
            lastCloudSyncCompletedAt = completedAt
            syncStatus = .synced
            let fmt = DateFormatter()
            fmt.timeStyle = .short
            lastSyncSummary = lang == .fr
                ? "Synchronisé à \(fmt.string(from: completedAt))"
                : "Synced at \(fmt.string(from: completedAt))"
        } catch {
            if error is CancellationError {
                return
            }
            syncStatus = .local
            lastSyncError = error.localizedDescription
        }
    }

    public func signOutFromCloud() async {
        debouncedSyncTask?.cancel()
        debouncedSyncTask = nil
        await authService.signOut()
        await syncCoordinator?.onSignOut()
        authState = .signedOut
        syncStatus = .local
        lastCloudSyncCompletedAt = nil
        lastSyncSummary = nil
        lastSyncError = nil
    }

    private func startAuthStateObserver() {
        authObserverTask?.cancel()
        authObserverTask = Task { [weak self] in
            guard let self else { return }
            let stream = await self.authService.stateStream()
            for await newState in stream {
                guard !Task.isCancelled else { return }
                let previousUserId = self.authState.session?.user.id
                self.authState = newState
                switch newState {
                case .signedIn(let session):
                    if previousUserId != session.user.id {
                        await self.syncWithCloud(fullSync: false)
                    }
                case .signedOut:
                    if previousUserId != nil {
                        self.debouncedSyncTask?.cancel()
                        self.debouncedSyncTask = nil
                        await self.syncCoordinator?.onSignOut()
                        self.syncStatus = .local
                        self.lastCloudSyncCompletedAt = nil
                        self.lastSyncSummary = nil
                        self.lastSyncError = nil
                    }
                case .loading:
                    break
                }
            }
        }
    }

    private func scheduleDebouncedCloudSync() async {
        guard case .signedIn = authState,
              syncCoordinator != nil else {
            return
        }
        debouncedSyncTask?.cancel()
        debouncedSyncTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(1000))
            } catch {
                return
            }
            guard !Task.isCancelled, let self else { return }
            await self.syncWithCloud(fullSync: false)
        }
    }

    // MARK: - Route Imports & Natural Language Creation

    public func importRouteFromURL(_ rawURL: String) async -> TripProfile? {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        isImporting = true
        importError = nil
        defer { isImporting = false }

        let outcome = await routeImportService.importRoute(from: trimmed)
        guard outcome.ok, let parsed = outcome.parsed, !parsed.coordinates.isEmpty else {
            importError = (lang == .fr ? outcome.guidanceFr : outcome.guidanceEn)
                ?? (lang == .fr ? "Impossible d'importer ce lien." : "Could not import this route link.")
            return nil
        }
        let trip = buildTrip(
            name: parsed.trackName ?? "Imported Route",
            tag: parsed.distanceKm >= 160 ? "BIKEPACKING" : "ESCAPADE",
            distanceKm: parsed.distanceKm,
            elevationGainM: Double(parsed.elevationGainM),
            coordinates: parsed.coordinates,
            elevationProfile: parsed.elevationProfile,
            gpxFileName: outcome.fileName
        )
        await saveTrip(trip)
        return trip
    }

    public func importRouteFromFileURL(_ fileURL: URL) async -> TripProfile? {
        isImporting = true
        importError = nil
        defer { isImporting = false }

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
                importError = lang == .fr
                    ? "Impossible de lire ce fichier d'itinéraire."
                    : "Could not read a valid route from that file."
                return nil
            }

            let title = parsed.trackName?.isEmpty == false
                ? parsed.trackName!
                : fileURL.deletingPathExtension().lastPathComponent
            let trip = buildTrip(
                name: title,
                tag: parsed.distanceKm >= 160 ? "BIKEPACKING" : "ESCAPADE",
                distanceKm: parsed.distanceKm,
                elevationGainM: Double(parsed.elevationGainM),
                coordinates: parsed.coordinates,
                elevationProfile: parsed.elevationProfile,
                gpxFileName: fileURL.lastPathComponent
            )
            await saveTrip(trip)
            return trip
        } catch {
            importError = error.localizedDescription
            return nil
        }
    }

    public func createTripFromNaturalLanguage(_ prompt: String) async -> TripProfile? {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let parsed = NlpRideParser.parseTripDescription(trimmed, lang: lang)
        let patch = parsed.parsedValues

        let coords = patch.route.coordinates ?? SampleTrips.gravelLoop.route.coordinates ?? []
        let dist = max(5.0, patch.route.distanceKm)
        let resolvedTag = patch.tag ?? (dist >= 160 ? "BIKEPACKING" : "ESCAPADE")
        let resolvedArchetype = RideArchetype.fromTag(resolvedTag, name: patch.name ?? trimmed)
        let resolvedArriveAtMode: Bool = {
            if parsed.detected.arrivalTarget != nil { return true }
            if parsed.detected.rolloutTime != nil { return false }
            return resolvedArchetype == .commute
        }()
        let trip = TripProfile(
            departureDate: patch.departureDate ?? ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withFullDate]),
            departureTime: patch.departureTime ?? "08:00",
            id: "trip-\(UUID().uuidString.prefix(8).lowercased())",
            name: patch.name ?? trimmed.prefix(40).description,
            tag: resolvedTag,
            physics: patch.physics,
            route: RouteParams(
                elevationGainM: patch.route.elevationGainM ?? (dist * 8.0),
                origin: patch.route.origin,
                destination: patch.route.destination,
                distanceKm: dist,
                targetSpeedKmH: patch.route.targetSpeedKmH,
                coordinates: coords,
                routeMode: "corridor",
                elevationProfile: patch.route.elevationProfile
            ),
            office: patch.office,
            weather: patch.weather,
            arriveAtMode: resolvedArriveAtMode
        )
        await saveTrip(trip)
        return trip
    }

    public func handleIncomingURL(_ url: URL) {
        if !url.isFileURL {
            Task { await analyticsService.captureAttribution(from: url) }
        }
        if url.scheme == "cadence" && url.host == "live-ride" {
            let tripId = url.pathComponents.dropFirst().first
            if activeLiveRide != nil {
                isLiveRidePresented = true
                return
            }
            if let tripId, let trip = trips.first(where: { $0.id == tripId }) {
                activeTripId = trip.id
                navigationPath = [.ridePlan(tripId: trip.id)]
            }
            return
        }

        if url.isFileURL {
            guard let stagedURL = stageIncomingRouteFileToTemp(url) else {
                incomingImportErrorAlert = lang == .fr
                    ? "Impossible de lire ce fichier d'itinéraire."
                    : "Could not read that route file."
                return
            }
            if isBootstrapComplete {
                Task { await processIncomingRouteFileURL(stagedURL) }
            } else {
                pendingIncomingFileURL = stagedURL
            }
            return
        }

        if url.pathComponents.contains("p") {
            Task {
                if let decoded = await planShareService.resolveAndDecodeSharedPlan(
                    from: url,
                    lang: lang,
                    receiverSpecs: riderSpecs
                ) {
                    var imported = decoded.trip
                    imported.id = "shared-\(UUID().uuidString.prefix(6).lowercased())"
                    await saveTrip(imported)
                    navigationPath.append(.ridePlan(tripId: imported.id))
                }
            }
            return
        }

        Task {
            if let strava = await stravaAuthService.handleOAuthCallback(url) {
                self.stravaStatus = strava
                return
            }
            if let headUnits = await headUnitSyncService.handleOAuthCallback(url) {
                self.headUnitStatuses = headUnits
                if headUnits.lastError == nil {
                    CadenceHaptics.success()
                }
                return
            }
            if let session = try? await authService.handleOpenURL(url) {
                self.authState = .signedIn(session)
                await syncWithCloud(fullSync: false)
                await refreshHeadUnitStatuses()
            }
        }
    }

    private func stageIncomingRouteFileToTemp(_ url: URL) -> URL? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }

        let stagingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cadence-incoming-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: stagingDir, withIntermediateDirectories: true)
            let destURL = stagingDir.appendingPathComponent(url.lastPathComponent)
            try FileManager.default.copyItem(at: url, to: destURL)
            return destURL
        } catch {
            return nil
        }
    }

    private func processIncomingRouteFileURL(_ stagedURL: URL) async {
        defer {
            let parentDir = stagedURL.deletingLastPathComponent()
            if parentDir.lastPathComponent.hasPrefix("cadence-incoming-") {
                try? FileManager.default.removeItem(at: parentDir)
            }
        }

        if let trip = await importRouteFromFileURL(stagedURL) {
            activeSheet = nil
            if trip.route.distanceKm >= Self.longRoutePromptThresholdKm {
                pendingLongRouteTrip = trip
                activeSheet = .longRouteChoice
            } else {
                navigationPath = [.ridePlan(tripId: trip.id)]
                showIncomingImportToast(for: trip)
            }
        } else {
            incomingImportErrorAlert = importError ?? (
                lang == .fr
                    ? "Impossible de lire un itinéraire valide dans ce fichier."
                    : "Could not read a valid route from that file."
            )
        }
    }

    public func showIncomingImportToast(for trip: TripProfile) {
        toastDismissTask?.cancel()
        let toast = IncomingImportToast(
            tripId: trip.id,
            tripName: trip.name,
            distanceKm: trip.route.distanceKm
        )
        withAnimation(CadenceMotion.standardSpring) {
            incomingImportToast = toast
        }
        CadenceHaptics.success()

        toastDismissTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(7))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.incomingImportToast?.id == toast.id else { return }
                withAnimation(CadenceMotion.standardSpring) {
                    self.incomingImportToast = nil
                }
            }
        }
    }

    public func dismissIncomingImportToast() {
        toastDismissTask?.cancel()
        toastDismissTask = nil
        withAnimation(CadenceMotion.standardSpring) {
            incomingImportToast = nil
        }
    }

    public func openConfiguratorFromImportToast() {
        guard let toast = incomingImportToast else { return }
        dismissIncomingImportToast()
        activeTripId = toast.tripId
        activeSheet = .tripSetup
    }

    public func startLiveRide(
        trip: TripProfile,
        amenities: [StageAmenity],
        climbs: [DetectedClimb],
        timeline: ReverseTimelineCalculation? = nil,
        nutritionPhases: [NutritionPhase]? = nil,
        plannedSpeedKmH: Double,
        carbsPerHr: Int,
        presentHUD: Bool = true
    ) {
        if let existing = activeLiveRide, existing.trip.id == trip.id, !existing.isFinished {
            if presentHUD {
                isLiveRidePresented = true
            }
            if liveTimeline.activeTripId == trip.id && liveTimeline.activePhase == .before {
                liveTimeline.transitionToDuringRideFromAppSession()
            }
            return
        }
        if activeLiveRide == nil,
           let saved = LiveRideCheckpointStore.load(),
           saved.trip.id == trip.id,
           saved.activePhaseRaw == RideActivityPhase.during.rawValue,
           saved.isSessionRunning {
            _ = liveTimeline.restoreFromCheckpointIfNeeded(requireRunningActivity: false)
            resumeLiveRideFromCheckpoint(saved, presentHUD: presentHUD)
            return
        }
        activeLiveRide?.teardown()
        let trackLang = lang.rawValue
        let tripTag = trip.tag
        Task { await analyticsService.track("live_ride_started", locale: trackLang, props: ["tag": tripTag]) }
        let session = LiveRideSessionManager(
            trip: trip,
            riderSpecs: riderSpecs,
            amenities: amenities,
            climbs: climbs,
            plannedSpeedKmH: plannedSpeedKmH,
            carbsPerHr: carbsPerHr,
            hydrationCadence: liveTimeline.hydrationCadence,
            lang: lang
        )
        session.onStateDidChange = { [weak self] updated in
            self?.liveTimeline.syncFromLiveSession(updated)
        }
        session.onDidFinish = { [weak self] in
            self?.liveTimeline.transitionToAfterRide()
        }
        activeLiveRide = session
        if presentHUD {
            isLiveRidePresented = true
        }
        session.start()

        if !liveTimeline.isActivityActive || liveTimeline.activeTripId != trip.id {
            startLiveTimeline(
                trip: trip,
                amenities: amenities,
                climbs: climbs,
                timeline: timeline,
                nutritionPhases: nutritionPhases,
                plannedSpeedKmH: plannedSpeedKmH,
                carbsPerHr: carbsPerHr,
                startAtPhase: .during
            )
        } else if liveTimeline.activePhase == .before {
            liveTimeline.transitionToDuringRideFromAppSession()
        }
    }

    public func refreshActiveLiveTimelineIfNeeded(for editedTrip: TripProfile? = nil) {
        guard liveTimeline.isActivityActive, let activeId = liveTimeline.activeTripId else { return }
        if let editedTrip, editedTrip.id != activeId { return }
        guard let trip = editedTrip ?? trips.first(where: { $0.id == activeId }) else { return }

        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let activeStageDate = LiveActivityPlanEngine.activeStageDepartureDate(for: trip)
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let resolvedTimeline = TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: extraBuffer,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
        let movingHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let resolvedNutrition = NutritionEngine.getRealFoodNutritionPlan(
            departureTime: resolvedTimeline.hardDepartureTime,
            lang: lang,
            options: RealFoodNutritionPlanOptions(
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
            ),
            riderSpecs: riderSpecs
        )
        let resolvedClimbs: [DetectedClimb] = {
            guard let profile = trip.route.elevationProfile, profile.count >= 3 else { return [] }
            return ClimbSplitsEngine.detectClimbs(
                profile,
                options: DetectClimbsOptions(lang: lang)
            )
        }()
        let amenities = trip.pinnedAmenities ?? activeTripAmenities
        let brief = RideBriefEngine.buildRideBrief(
            trip: trip,
            physics: physics,
            timeline: resolvedTimeline,
            riderSpecs: riderSpecs,
            sectorForecast: nil,
            amenities: amenities,
            hasWaterScan: !amenities.isEmpty,
            lang: lang
        )

        liveTimeline.refreshActivePlan(
            trip: trip,
            riderSpecs: riderSpecs,
            amenities: amenities,
            climbs: resolvedClimbs,
            timeline: resolvedTimeline,
            nutritionPhases: resolvedNutrition,
            plannedSpeedKmH: physics.effectiveSpeedKmH,
            carbsPerHr: brief.carbsPerHr,
            lang: lang
        )
    }

    public func startLiveTimeline(
        trip: TripProfile,
        amenities: [StageAmenity],
        climbs: [DetectedClimb]? = nil,
        timeline: ReverseTimelineCalculation? = nil,
        nutritionPhases: [NutritionPhase]? = nil,
        plannedSpeedKmH: Double? = nil,
        carbsPerHr: Int? = nil,
        startAtPhase: RideActivityPhase = .before
    ) {
        let physics = PhysicsEngine.calculatePhysics(
            physics: trip.physics,
            route: trip.route,
            weather: trip.weather,
            lang: lang,
            ftpOverride: riderSpecs.ftpWatts,
            riderSpecs: riderSpecs
        )
        let activeStageDate: String? = {
            guard let stages = trip.stages, !stages.isEmpty else { return trip.departureDate }
            let idx = max(0, min(trip.activeStageIndex ?? 0, stages.count - 1))
            return stages[idx].departureDate.isEmpty ? trip.departureDate : stages[idx].departureDate
        }()
        let extraBuffer = Int(ArchetypeChipsEngine.getChipsExtraBufferMinutes(for: trip).rounded())
        let resolvedTimeline = timeline ?? TimelineEngine.calculateReverseTimeline(
            route: trip.route,
            office: trip.office,
            weather: trip.weather,
            tripTag: trip.tag,
            destinationName: trip.route.destination ?? "",
            lang: lang,
            extraBufferMinutes: extraBuffer,
            customChips: trip.customChips ?? [],
            physicsSpeedOverride: ReverseTimelinePhysicsOverride(
                effectiveSpeedKmH: physics.effectiveSpeedKmH,
                calmSpeedKmH: physics.calmSpeedKmH,
                arriveAtMode: trip.arriveAtMode,
                departureTime: trip.departureTime,
                movingTimeSeconds: physics.movingTimeSeconds,
                logistics: trip.ruleSettings,
                pinnedAmenities: trip.pinnedAmenities,
                departureDate: activeStageDate,
                isMultiDayTour: (trip.stages?.count ?? 0) > 1
            ),
            riderSpecs: riderSpecs
        )
        let movingHours = max(0.25, physics.movingTimeSeconds / 3600.0)
        let resolvedNutrition = nutritionPhases ?? NutritionEngine.getRealFoodNutritionPlan(
            departureTime: resolvedTimeline.hardDepartureTime,
            lang: lang,
            options: RealFoodNutritionPlanOptions(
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
            ),
            riderSpecs: riderSpecs
        )
        let resolvedClimbs: [DetectedClimb] = climbs ?? {
            guard let profile = trip.route.elevationProfile, profile.count >= 3 else { return [] }
            return ClimbSplitsEngine.detectClimbs(
                profile,
                options: DetectClimbsOptions(lang: lang)
            )
        }()
        let brief = RideBriefEngine.buildRideBrief(
            trip: trip,
            physics: physics,
            timeline: resolvedTimeline,
            riderSpecs: riderSpecs,
            sectorForecast: nil,
            amenities: amenities,
            hasWaterScan: !amenities.isEmpty,
            lang: lang
        )

        let effectiveStartPhase: RideActivityPhase = {
            if let running = activeLiveRide, running.trip.id == trip.id, !running.isFinished {
                return .during
            }
            return startAtPhase
        }()

        liveTimeline.startFullTimeline(
            trip: trip,
            riderSpecs: riderSpecs,
            amenities: amenities,
            climbs: resolvedClimbs,
            timeline: resolvedTimeline,
            nutritionPhases: resolvedNutrition,
            plannedSpeedKmH: plannedSpeedKmH ?? physics.effectiveSpeedKmH,
            carbsPerHr: carbsPerHr ?? brief.carbsPerHr,
            lang: lang,
            startAtPhase: effectiveStartPhase
        )
        if let running = activeLiveRide, running.trip.id == trip.id, !running.isFinished {
            liveTimeline.syncFromLiveSession(running)
        }
    }

    public func resumeLiveRideFromCheckpoint(_ checkpoint: LiveRideCheckpoint, presentHUD: Bool = false) {
        if let existing = activeLiveRide, existing.trip.id == checkpoint.trip.id, !existing.isFinished {
            if presentHUD {
                isLiveRidePresented = true
            }
            return
        }
        activeLiveRide?.teardown()
        let restoredLang = CadenceLang(rawValue: checkpoint.langRaw) ?? lang
        let session = LiveRideSessionManager(
            trip: checkpoint.trip,
            riderSpecs: checkpoint.riderSpecs,
            amenities: checkpoint.amenities,
            climbs: checkpoint.climbs,
            plannedSpeedKmH: checkpoint.plannedSpeedKmH,
            carbsPerHr: checkpoint.carbsPerHr,
            hydrationCadence: liveTimeline.hydrationCadence,
            lang: restoredLang
        )
        session.onStateDidChange = { [weak self] updated in
            self?.liveTimeline.syncFromLiveSession(updated)
        }
        session.onDidFinish = { [weak self] in
            self?.liveTimeline.transitionToAfterRide()
        }
        session.applyCheckpoint(checkpoint)
        activeLiveRide = session
        if presentHUD {
            isLiveRidePresented = true
        }
        session.start(resumingFromCheckpoint: true)
    }

    public func endLiveRide() {
        let wasFinished = activeLiveRide?.isFinished ?? false
        activeLiveRide?.teardown()
        activeLiveRide = nil
        isLiveRidePresented = false
        if !wasFinished && liveTimeline.activePhase == .during {
            liveTimeline.endActivity(immediately: true)
        }
    }

    private func buildTrip(
        name: String,
        tag: String,
        distanceKm: Double,
        elevationGainM: Double,
        coordinates: [LatLon],
        elevationProfile: [ElevationProfilePoint],
        origin: String? = nil,
        destination: String? = nil,
        gpxFileName: String? = nil
    ) -> TripProfile {
        let activeBike = BikeSpecsCatalog.getActiveBike(riderSpecs)
        return TripProfile(
            departureDate: ISO8601DateFormatter.string(from: Date().addingTimeInterval(86400), timeZone: .current, formatOptions: [.withFullDate]),
            departureTime: "08:00",
            id: "trip-\(UUID().uuidString.prefix(8).lowercased())",
            name: name,
            tag: tag,
            physics: PhysicsParams(
                riderWeightKg: riderSpecs.riderWeightKg,
                bikeWeightKg: activeBike.weightKg,
                cda: activeBike.cda,
                crr: activeBike.crr
            ),
            route: RouteParams(
                elevationGainM: elevationGainM,
                origin: origin,
                destination: destination,
                distanceKm: max(1.0, distanceKm),
                targetSpeedKmH: 25.0,
                coordinates: coordinates,
                routeMode: gpxFileName != nil ? "gpx" : "corridor",
                originCoords: coordinates.first,
                destCoords: coordinates.last,
                gpxFileName: gpxFileName,
                elevationProfile: elevationProfile
            ),
            arriveAtMode: RideArchetype.fromTag(tag, name: name) == .commute
        )
    }
}
