import Foundation
import SwiftUI
import Observation
import CadenceCore
import CadenceServices
import CadenceDesignSystem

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
    public var lastSyncSummary: String?
    public var lastSyncError: String?
    public var isImporting: Bool = false
    public var importError: String?

    public var navigationPath: [AppDestination] = []
    public var activeSheet: ActiveSheet?
    public var initialRidePlanTabRaw: String?
    public var activeTripAmenities: [StageAmenity] = []

    private var didBootstrap = false

    public init() {
        let resolvedStore = try? CadenceModelContainer.makeStore(allowUnentitledFallback: true)
        self.store = resolvedStore

        let config = SupabaseConfiguration()
        self.authService = AuthService(configuration: config)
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
        self.syncCoordinator = resolvedStore.map { CloudSyncCoordinator(localStore: $0, configuration: config) }
        self.stravaAuthService = StravaAuthService(configuration: config, authService: self.authService)

        let savedLangRaw = UserDefaults.standard.string(forKey: "cadence.lang")
        self.lang = CadenceLang(rawValue: savedLangRaw ?? "en") ?? .en

        let savedAppearance = UserDefaults.standard.string(forKey: "cadence.appearanceMode")
        self.appearanceMode = CadenceAppearanceMode(rawValue: savedAppearance ?? "system") ?? .system

        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "cadence.onboardingCompleted")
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
                var loadedTrips = try await store.fetchActiveTrips()
                if loadedTrips.isEmpty {
                    for sample in SampleTrips.defaultTrips {
                        try await store.upsertTrip(sample, markNeedsSync: false)
                    }
                    loadedTrips = try await store.fetchActiveTrips()
                } else {
                    // Upgrade untouched initial sample seeds so existing installs get the proper archetype, surface colors, and fresh dates
                    if let legacyIdx = loadedTrips.firstIndex(where: {
                        $0.id == SampleTrips.gravelLoop.id
                            && (($0.route.coordinates?.count ?? 0) == 20 || $0.tag == "gravel")
                    }) {
                        try await store.upsertTrip(SampleTrips.gravelLoop, markNeedsSync: false)
                        loadedTrips[legacyIdx] = SampleTrips.gravelLoop
                    }
                    if let commuteIdx = loadedTrips.firstIndex(where: {
                        $0.id == SampleTrips.morningCommute.id
                            && (($0.route.coordinates?.count ?? 0) == 5 || $0.tag == "commute")
                    }) {
                        try await store.upsertTrip(SampleTrips.morningCommute, markNeedsSync: false)
                        loadedTrips[commuteIdx] = SampleTrips.morningCommute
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
        self.authState = await authService.currentSession() != nil ? .signedIn(await authService.currentSession()!) : .signedOut
        if case .signedIn = authState {
            await syncWithCloud(fullSync: false)
        }

        // Optional launch arguments for automated UI preview & deep-link testing
        let args = ProcessInfo.processInfo.arguments
        if let tabArg = args.first(where: { $0.hasPrefix("--tab=") }) {
            initialRidePlanTabRaw = String(tabArg.dropFirst("--tab=".count))
        }
        if args.contains("--open-ride"), let firstId = activeTripId ?? trips.first?.id {
            navigationPath = [.ridePlan(tripId: firstId)]
        } else if args.contains("--open-tools") {
            navigationPath = [.multiTool(initialTab: nil)]
        }
    }

    public func refreshHomeForecast() async {
        let anchor = activeTrip?.route.coordinates?.first ?? LatLon(48.8566, 2.3522)
        if let forecast = try? await weatherService.fetchWeeklyWeather(lat: anchor.lat, lon: anchor.lon) {
            self.weeklyForecast = forecast
        }
    }

    public func saveTrip(_ trip: TripProfile) async {
        var updated = trip
        updated.updatedAt = ISO8601DateFormatter().string(from: Date())
        if let idx = trips.firstIndex(where: { $0.id == updated.id }) {
            trips[idx] = updated
        } else {
            trips.insert(updated, at: 0)
        }
        activeTripId = updated.id
        if let store {
            try? await store.upsertTrip(updated)
        }
        await scheduleDebouncedCloudSync()
    }

    public func deleteTrip(_ tripId: String) async {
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
            try? await store.softDeleteTrip(clientId: tripId)
        }
        await scheduleDebouncedCloudSync()
    }

    @discardableResult
    public func duplicateTrip(_ trip: TripProfile) async -> TripProfile {
        var copy = trip
        copy.id = UUID().uuidString
        let suffix = lang == .fr ? " (Copie)" : " (Copy)"
        if !copy.name.hasSuffix(suffix) {
            copy.name = "\(copy.name)\(suffix)"
        }
        copy.updatedAt = ISO8601DateFormatter().string(from: Date())
        if let idx = trips.firstIndex(where: { $0.id == trip.id }) {
            trips.insert(copy, at: idx + 1)
        } else {
            trips.insert(copy, at: 0)
        }
        activeTripId = copy.id
        if let store {
            try? await store.upsertTrip(copy)
        }
        await scheduleDebouncedCloudSync()
        return copy
    }

    public func saveRiderSpecs(_ specs: RiderBikeSpecs, profile: UserProfileDTO) async {
        self.riderSpecs = specs
        self.userProfile = profile
        if let store {
            for (idx, bike) in specs.bikes.enumerated() {
                try? await store.upsertBike(bike, sortOrder: idx)
            }
            try? await store.saveRiderProfile(
                specs: specs,
                userProfile: profile,
                activeTripClientId: activeTripId,
                activeBikeClientId: specs.activeBikeId,
                hasCompletedOnboarding: hasCompletedOnboarding
            )
        }
        await scheduleDebouncedCloudSync()
    }

    public func syncWithCloud(fullSync: Bool = false) async {
        guard case .signedIn(let session) = authState,
              let syncCoordinator else {
            return
        }
        syncStatus = .syncing
        lastSyncError = nil
        do {
            _ = try await syncCoordinator.sync(userId: session.user.id, fullSync: fullSync)
            if let store {
                let loadedTrips = try await store.fetchActiveTrips()
                self.trips = loadedTrips
                if let activeTripId, !loadedTrips.contains(where: { $0.id == activeTripId }) {
                    self.activeTripId = loadedTrips.first?.id
                }
                let profileRecord = try await store.fetchRiderProfile()
                self.riderSpecs = try await store.fetchEffectiveRiderSpecs()
                self.userProfile = profileRecord.profile
                if profileRecord.profile.completedAt != nil || !loadedTrips.isEmpty {
                    self.hasCompletedOnboarding = true
                }
            }
            syncStatus = .synced
            let fmt = DateFormatter()
            fmt.timeStyle = .short
            lastSyncSummary = lang == .fr
                ? "Synchronisé à \(fmt.string(from: Date()))"
                : "Synced at \(fmt.string(from: Date()))"
        } catch {
            syncStatus = .local
            lastSyncError = error.localizedDescription
        }
    }

    public func signOutFromCloud() async {
        await authService.signOut()
        await syncCoordinator?.onSignOut()
        authState = .signedOut
        syncStatus = .local
        lastSyncSummary = nil
        lastSyncError = nil
    }

    private func scheduleDebouncedCloudSync() async {
        guard case .signedIn(let session) = authState,
              let syncCoordinator else {
            return
        }
        await syncCoordinator.scheduleSync(userId: session.user.id)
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
            tag: parsed.distanceKm >= 80 ? "gravel" : "road",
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
                tag: parsed.distanceKm >= 80 ? "gravel" : "road",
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
        let trip = TripProfile(
            departureDate: patch.departureDate ?? ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withFullDate]),
            departureTime: patch.departureTime ?? "08:00",
            id: "trip-\(UUID().uuidString.prefix(8).lowercased())",
            name: patch.name ?? trimmed.prefix(40).description,
            tag: patch.tag ?? "road",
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
            weather: patch.weather
        )
        await saveTrip(trip)
        return trip
    }

    public func handleIncomingURL(_ url: URL) {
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
            if let session = try? await authService.handleOpenURL(url) {
                self.authState = .signedIn(session)
                await syncWithCloud(fullSync: false)
            }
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
            )
        )
    }
}
