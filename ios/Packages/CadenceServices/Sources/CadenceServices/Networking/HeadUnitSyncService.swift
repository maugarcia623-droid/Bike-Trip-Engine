import Foundation
import CadenceCore

public enum HeadUnitProvider: String, Codable, Sendable, CaseIterable, Equatable, Identifiable {
    case wahoo
    case hammerhead
    case garmin

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .wahoo: return "Wahoo"
        case .hammerhead: return "Hammerhead"
        case .garmin: return "Garmin"
        }
    }
}

public struct HeadUnitStatuses: Codable, Sendable, Equatable {
    public var wahoo: Bool
    public var hammerhead: Bool
    public var garmin: Bool
    public var lastError: String?
    public var lastErrorProvider: HeadUnitProvider?

    public init(
        wahoo: Bool = false,
        hammerhead: Bool = false,
        garmin: Bool = false,
        lastError: String? = nil,
        lastErrorProvider: HeadUnitProvider? = nil
    ) {
        self.wahoo = wahoo
        self.hammerhead = hammerhead
        self.garmin = garmin
        self.lastError = lastError
        self.lastErrorProvider = lastErrorProvider
    }

    public subscript(provider: HeadUnitProvider) -> Bool {
        get {
            switch provider {
            case .wahoo: return wahoo
            case .hammerhead: return hammerhead
            case .garmin: return garmin
            }
        }
        set {
            switch provider {
            case .wahoo: wahoo = newValue
            case .hammerhead: hammerhead = newValue
            case .garmin: garmin = newValue
            }
        }
    }
}

public struct HeadUnitPushResult: Codable, Sendable, Equatable {
    public var ok: Bool
    public var reason: String?
    public var externalId: String?

    public init(ok: Bool, reason: String? = nil, externalId: String? = nil) {
        self.ok = ok
        self.reason = reason
        self.externalId = externalId
    }
}

public enum HeadUnitSyncError: Error, Sendable, Equatable {
    case pushDisabled
    case missingAuthorizeURL(reason: String)
    case networkError(String)
}

private struct HeadUnitAuthRequestBody: Encodable, Sendable {
    let action: String
    let connectionKey: String
    let provider: String?
    let redirectOrigin: String?
}

private struct HeadUnitAuthorizeResponse: Decodable, Sendable {
    let ok: Bool?
    let authorizeUrl: String?
    let reason: String?
}

private struct HeadUnitStatusMapResponse: Decodable, Sendable {
    let wahoo: Bool?
    let hammerhead: Bool?
    let garmin: Bool?
}

private struct HeadUnitStatusResponse: Decodable, Sendable {
    let ok: Bool?
    let statuses: HeadUnitStatusMapResponse?
}

private struct HeadUnitDisconnectResponse: Decodable, Sendable {
    let ok: Bool?
    let disconnected: String?
}

private struct PushCourseRouteMeta: Encodable, Sendable {
    let externalId: String
    let description: String
    let startLat: Double?
    let startLng: Double?
    let distanceMeters: Double?
    let ascentMeters: Double?
    let descentMeters: Double?
    let speedMetersPerSecond: Double?
    let activityType: String
}

private struct PushCourseRequestBody: Encodable, Sendable {
    let provider: String
    let connectionKey: String
    let fileName: String
    let courseName: String
    let contentBase64: String
    let routeMeta: PushCourseRouteMeta
}

private struct PushCourseResponse: Decodable, Sendable {
    let ok: Bool?
    let reason: String?
    let externalId: String?
}

/// Manages Garmin / Wahoo / Hammerhead OAuth connections and wireless course pushes
/// via the `headunit-auth` and `push-course` Supabase Edge Functions.
/// Mirrors `src/services/headUnitIntegration.ts` (`ENABLED_HEADUNIT_PROVIDERS = ['garmin', 'wahoo']`).
public actor HeadUnitSyncService {
    /// Enabled head-unit providers backed by configured Supabase OAuth secrets.
    /// Add `.hammerhead` here once Hammerhead developer keys are approved and saved.
    public static let enabledProviders: [HeadUnitProvider] = [.garmin, .wahoo]
    public static let headUnitPushEnabled: Bool = !enabledProviders.isEmpty
    public static let defaultRedirectOrigin = "cadence://oauth-callback"
    public static let statusStorageKey = "cadence_headunit_status_v1"

    public let isPushEnabled: Bool
    public let enabledProviders: [HeadUnitProvider]

    private let edgeFunctionClient: any EdgeFunctionInvoking
    private let connectionKeyStore: any IntegrationConnectionKeyStore
    private let statusStore: any IntegrationDataStore

    private var currentStatuses = HeadUnitStatuses()
    private var didLoadPersistedStatuses = false
    private var continuations: [UUID: AsyncStream<HeadUnitStatuses>.Continuation] = [:]

    public init(
        configuration: SupabaseConfiguration = SupabaseConfiguration(),
        isPushEnabled: Bool = HeadUnitSyncService.headUnitPushEnabled,
        enabledProviders: [HeadUnitProvider] = HeadUnitSyncService.enabledProviders,
        authService: AuthService? = nil,
        authTokenProvider: (@Sendable () async -> String?)? = nil,
        connectionKeyStore: (any IntegrationConnectionKeyStore)? = nil,
        statusStore: (any IntegrationDataStore)? = nil,
        edgeFunctionClient: (any EdgeFunctionInvoking)? = nil
    ) {
        self.isPushEnabled = isPushEnabled
        self.enabledProviders = enabledProviders
        self.connectionKeyStore = connectionKeyStore ?? UserDefaultsIntegrationKeyStore()
        self.statusStore = statusStore ?? UserDefaultsIntegrationDataStore()
        self.edgeFunctionClient = edgeFunctionClient ?? SupabaseEdgeFunctionClient(
            configuration: configuration,
            authService: authService,
            authTokenProvider: authTokenProvider
        )
    }

    deinit {
        for continuation in continuations.values {
            continuation.finish()
        }
    }

    public func isProviderEnabled(_ provider: HeadUnitProvider) -> Bool {
        isPushEnabled && enabledProviders.contains(provider)
    }

    private func hydrateStatusesIfNeeded() async {
        guard !didLoadPersistedStatuses else { return }
        didLoadPersistedStatuses = true
        if let data = await statusStore.loadData(forKey: Self.statusStorageKey),
           let decoded = try? JSONDecoder().decode(HeadUnitStatuses.self, from: data) {
            currentStatuses = decoded
        }
    }

    private func updateAndPersistStatuses(_ statuses: HeadUnitStatuses) async {
        didLoadPersistedStatuses = true
        currentStatuses = statuses
        if let data = try? JSONEncoder().encode(statuses) {
            await statusStore.saveData(data, forKey: Self.statusStorageKey)
        }
        for continuation in continuations.values {
            continuation.yield(statuses)
        }
    }

    private func removeContinuation(id: UUID) {
        continuations.removeValue(forKey: id)
    }

    public func cachedStatuses() async -> HeadUnitStatuses {
        await hydrateStatusesIfNeeded()
        return currentStatuses
    }

    public func statusStream() async -> AsyncStream<HeadUnitStatuses> {
        await hydrateStatusesIfNeeded()
        let id = UUID()
        let initial = currentStatuses
        return AsyncStream { continuation in
            continuation.yield(initial)
            continuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task {
                    await self?.removeContinuation(id: id)
                }
            }
        }
    }

    public func integrationConnectionKey() async -> String {
        await connectionKeyStore.getOrCreateConnectionKey()
    }

    public func requestAuthorizeURL(
        provider: HeadUnitProvider,
        redirectOrigin: String = HeadUnitSyncService.defaultRedirectOrigin
    ) async throws -> URL {
        guard isProviderEnabled(provider) else {
            throw HeadUnitSyncError.pushDisabled
        }

        await hydrateStatusesIfNeeded()
        let connectionKey = await connectionKeyStore.getOrCreateConnectionKey()
        let body = HeadUnitAuthRequestBody(
            action: "authorize_url",
            connectionKey: connectionKey,
            provider: provider.rawValue,
            redirectOrigin: redirectOrigin
        )

        do {
            let response: HeadUnitAuthorizeResponse = try await edgeFunctionClient.invoke(
                "headunit-auth",
                body: body
            )
            if response.ok == true,
               let rawURL = response.authorizeUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
               !rawURL.isEmpty,
               let url = URL(string: rawURL) {
                return url
            }

            let reason = (response.reason?.isEmpty == false) ? response.reason! : "oauth_failed"
            var next = currentStatuses
            next.lastError = reason
            next.lastErrorProvider = provider
            await updateAndPersistStatuses(next)
            throw HeadUnitSyncError.missingAuthorizeURL(reason: reason)
        } catch let error as HeadUnitSyncError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            var next = currentStatuses
            next.lastError = "oauth_failed"
            next.lastErrorProvider = provider
            await updateAndPersistStatuses(next)
            throw HeadUnitSyncError.networkError(String(describing: error))
        }
    }

    @discardableResult
    public func handleOAuthCallback(_ url: URL) async -> HeadUnitStatuses? {
        guard url.scheme?.lowercased() == "cadence",
              url.host?.lowercased() == "oauth-callback",
              url.port == nil,
              url.user == nil,
              url.password == nil,
              (url.path.isEmpty || url.path == "/"),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.port == nil,
              components.user == nil,
              components.password == nil else {
            return nil
        }

        let items = components.queryItems ?? []
        let connectedRaw = items.first(where: { $0.name == "headunit_connected" })?.value
        let errorCode = items.first(where: { $0.name == "headunit_error" })?.value
        let errorProviderRaw = items.first(where: { $0.name == "headunit_provider" })?.value

        if (connectedRaw == nil || connectedRaw?.isEmpty == true),
           (errorCode == nil || errorCode?.isEmpty == true) {
            return nil
        }

        await hydrateStatusesIfNeeded()
        var next = currentStatuses

        if let connectedRaw,
           let provider = HeadUnitProvider(rawValue: connectedRaw.lowercased()) {
            next[provider] = true
            next.lastError = nil
            next.lastErrorProvider = nil
            await updateAndPersistStatuses(next)
            return next
        }

        next.lastError = (errorCode?.isEmpty == false) ? errorCode : "oauth_failed"
        next.lastErrorProvider = errorProviderRaw.flatMap { HeadUnitProvider(rawValue: $0.lowercased()) }
        await updateAndPersistStatuses(next)
        return next
    }

    public func fetchStatuses() async -> HeadUnitStatuses {
        await hydrateStatusesIfNeeded()
        let connectionKey = await connectionKeyStore.getOrCreateConnectionKey()
        let body = HeadUnitAuthRequestBody(
            action: "status",
            connectionKey: connectionKey,
            provider: nil,
            redirectOrigin: nil
        )

        do {
            let response: HeadUnitStatusResponse = try await edgeFunctionClient.invoke(
                "headunit-auth",
                body: body
            )
            guard response.ok == true, let statuses = response.statuses else {
                return currentStatuses
            }
            let next = HeadUnitStatuses(
                wahoo: statuses.wahoo ?? false,
                hammerhead: statuses.hammerhead ?? false,
                garmin: statuses.garmin ?? false
            )
            await updateAndPersistStatuses(next)
            return next
        } catch {
            return currentStatuses
        }
    }

    @discardableResult
    public func disconnect(provider: HeadUnitProvider) async -> Bool {
        await hydrateStatusesIfNeeded()
        var next = currentStatuses
        next[provider] = false
        if next.lastErrorProvider == provider {
            next.lastError = nil
            next.lastErrorProvider = nil
        }
        await updateAndPersistStatuses(next)

        let connectionKey = await connectionKeyStore.getOrCreateConnectionKey()
        let body = HeadUnitAuthRequestBody(
            action: "disconnect",
            connectionKey: connectionKey,
            provider: provider.rawValue,
            redirectOrigin: nil
        )

        do {
            let response: HeadUnitDisconnectResponse = try await edgeFunctionClient.invoke(
                "headunit-auth",
                body: body
            )
            return response.ok ?? true
        } catch {
            return false
        }
    }

    public nonisolated static func sanitizeCourseFileName(tripName: String, distanceKm: Double) -> String {
        let rawBase = (tripName.isEmpty ? "cadence-route" : tripName).lowercased()
        let replaced = rawBase.replacingOccurrences(
            of: #"[^a-z0-9_-]+"#,
            with: "-",
            options: [.regularExpression, .caseInsensitive]
        )
        let trimmed = replaced.replacingOccurrences(
            of: #"^-+|-+$"#,
            with: "",
            options: [.regularExpression]
        )
        let baseName = trimmed.isEmpty ? "cadence-route" : trimmed
        let cleanKm = distanceKm.isFinite ? JSCompat.jsRoundInt(distanceKm) : 0
        return "\(baseName)-\(cleanKm)km.fit"
    }

    public nonisolated static func inferGarminActivityType(for trip: TripProfile) -> String {
        let breakdown = trip.route.surfaceBreakdown ?? trip.route.terrainSummary?.surfaceBreakdown
        let singletrackPct = breakdown?.singletrackPct ?? trip.route.terrainSummary?.singletrackPct ?? 0
        let gravelPct = breakdown?.gravelPct ?? trip.route.terrainSummary?.gravelPct ?? 0
        if singletrackPct >= 40 {
            return "MOUNTAIN_BIKING"
        }
        if trip.route.terrainSummary?.surfaceLabel == "gravel" || (gravelPct + singletrackPct) >= 25 {
            return "GRAVEL_CYCLING"
        }
        return "ROAD_CYCLING"
    }

    private nonisolated static func buildRouteMeta(for trip: TripProfile, fallbackBaseName: String) -> PushCourseRouteMeta {
        let startCoord = trip.route.coordinates?.first ?? trip.route.originCoords
        let distanceMeters: Double? = (trip.route.distanceKm.isFinite && trip.route.distanceKm > 0)
            ? (trip.route.distanceKm * 1000.0 * 10.0).rounded() / 10.0
            : nil
        let ascentMeters: Double? = {
            guard let gain = trip.route.elevationGainM, gain.isFinite, gain >= 0 else { return nil }
            return (gain * 10.0).rounded() / 10.0
        }()
        let descentMeters: Double? = {
            guard let loss = trip.route.elevationLossM, loss.isFinite, loss >= 0 else { return nil }
            return (loss * 10.0).rounded() / 10.0
        }()
        let speedMetersPerSecond: Double? = (trip.route.targetSpeedKmH.isFinite && trip.route.targetSpeedKmH > 0)
            ? ((trip.route.targetSpeedKmH / 3.6) * 100.0).rounded() / 100.0
            : nil
        let trimmedDesc = trip.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let roundedKm = trip.route.distanceKm.isFinite ? JSCompat.jsRoundInt(trip.route.distanceKm) : 0
        let description = trimmedDesc.isEmpty
            ? "Planned in Cadence (\(roundedKm) km)"
            : String(trimmedDesc.prefix(200))
        let externalId = trip.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? fallbackBaseName
            : trip.id

        return PushCourseRouteMeta(
            externalId: externalId,
            description: description,
            startLat: startCoord?.lat,
            startLng: startCoord?.lon,
            distanceMeters: distanceMeters,
            ascentMeters: ascentMeters,
            descentMeters: descentMeters,
            speedMetersPerSecond: speedMetersPerSecond,
            activityType: inferGarminActivityType(for: trip)
        )
    }

    public func pushCourse(
        trip: TripProfile,
        to provider: HeadUnitProvider,
        options: FitExportOptions = FitExportOptions(),
        riderSpecs: RiderBikeSpecs = .defaultSpecs
    ) async -> HeadUnitPushResult {
        guard isProviderEnabled(provider) else {
            return HeadUnitPushResult(ok: false, reason: "headunit_push_disabled")
        }

        let fitData = FitExporterEngine.exportTripToFit(
            trip,
            options: options,
            riderSpecs: riderSpecs
        )
        let contentBase64 = fitData.base64EncodedString()
        let fileName = Self.sanitizeCourseFileName(
            tripName: trip.name,
            distanceKm: trip.route.distanceKm
        )
        let courseName = trip.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Cadence Route"
            : trip.name
        let baseName = fileName.replacingOccurrences(of: ".fit", with: "")
        let routeMeta = Self.buildRouteMeta(for: trip, fallbackBaseName: baseName)

        let connectionKey = await connectionKeyStore.getOrCreateConnectionKey()
        let body = PushCourseRequestBody(
            provider: provider.rawValue,
            connectionKey: connectionKey,
            fileName: fileName,
            courseName: courseName,
            contentBase64: contentBase64,
            routeMeta: routeMeta
        )

        do {
            let response: PushCourseResponse = try await edgeFunctionClient.invoke(
                "push-course",
                body: body
            )
            if response.ok == true {
                return HeadUnitPushResult(ok: true, reason: nil, externalId: response.externalId)
            }
            return HeadUnitPushResult(
                ok: false,
                reason: (response.reason?.isEmpty == false) ? response.reason : "push_failed",
                externalId: nil
            )
        } catch EdgeFunctionClientError.httpError(_, let rawBody) {
            if let rawBody,
               let data = rawBody.data(using: .utf8),
               let parsed = try? JSONDecoder().decode(PushCourseResponse.self, from: data),
               let reason = parsed.reason,
               !reason.isEmpty {
                return HeadUnitPushResult(ok: false, reason: reason)
            }
            return HeadUnitPushResult(ok: false, reason: "push_failed")
        } catch {
            return HeadUnitPushResult(ok: false, reason: "push_failed")
        }
    }
}
