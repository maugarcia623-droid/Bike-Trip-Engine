import Foundation

/// Privacy-friendly, write-only analytics & attribution actor for Native iOS.
/// Sends anonymous milestones to Supabase `log_app_event` RPC and never throws or blocks UI.
public actor AnalyticsService {
    private static let refCodeDefaultsKey = "cadence.attribution.refCode"
    private static let utmSourceDefaultsKey = "cadence.attribution.utmSource"
    private static let utmCampaignDefaultsKey = "cadence.attribution.utmCampaign"

    private let configuration: SupabaseConfiguration
    private let authTokenProvider: (@Sendable () async -> String?)?
    private let userDefaults: UserDefaults
    private let sessionId: String

    private var cachedRefCode: String?
    private var cachedUtmSource: String?
    private var cachedUtmCampaign: String?

    public init(
        configuration: SupabaseConfiguration = SupabaseConfiguration(),
        authService: AuthService? = nil,
        authTokenProvider: (@Sendable () async -> String?)? = nil,
        userDefaults: UserDefaults = .standard,
        sessionId: String = UUID().uuidString.lowercased()
    ) {
        self.configuration = configuration
        if let authTokenProvider {
            self.authTokenProvider = authTokenProvider
        } else if let authService {
            self.authTokenProvider = {
                await authService.currentSession()?.accessToken
            }
        } else {
            self.authTokenProvider = nil
        }
        self.userDefaults = userDefaults
        self.sessionId = String(sessionId.prefix(64))
        self.cachedRefCode = Self.sanitizeRefSlug(userDefaults.string(forKey: Self.refCodeDefaultsKey))
        self.cachedUtmSource = Self.sanitizeUtm(userDefaults.string(forKey: Self.utmSourceDefaultsKey))
        self.cachedUtmCampaign = Self.sanitizeUtm(userDefaults.string(forKey: Self.utmCampaignDefaultsKey))
    }

    public static func sanitizeRefSlug(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let lowered = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed = lowered.unicodeScalars.filter { scalar in
            (scalar.value >= 97 && scalar.value <= 122)
                || (scalar.value >= 48 && scalar.value <= 57)
                || scalar == "_"
                || scalar == "-"
        }
        let cleaned = String(String.UnicodeScalarView(allowed).prefix(64))
        return cleaned.isEmpty ? nil : cleaned
    }

    private static func sanitizeUtm(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(64))
        return trimmed.isEmpty ? nil : trimmed
    }

    public func captureAttribution(from url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems, !items.isEmpty else {
            return
        }

        let queryMap = Dictionary(
            items.compactMap { item -> (String, String)? in
                guard let value = item.value else { return nil }
                return (item.name.lowercased(), value)
            },
            uniquingKeysWith: { _, latest in latest }
        )

        if let incomingRef = Self.sanitizeRefSlug(queryMap["ref"] ?? queryMap["via"]) {
            cachedRefCode = incomingRef
            userDefaults.set(incomingRef, forKey: Self.refCodeDefaultsKey)
        }
        if let incomingSource = Self.sanitizeUtm(queryMap["utm_source"]) {
            cachedUtmSource = incomingSource
            userDefaults.set(incomingSource, forKey: Self.utmSourceDefaultsKey)
        }
        if let incomingCampaign = Self.sanitizeUtm(queryMap["utm_campaign"]) {
            cachedUtmCampaign = incomingCampaign
            userDefaults.set(incomingCampaign, forKey: Self.utmCampaignDefaultsKey)
        }
    }

    public func currentRefCode() -> String? {
        cachedRefCode
    }

    public func track(
        _ eventName: String,
        locale: String = "en",
        path: String? = nil,
        props: [String: String] = [:]
    ) async {
        let normalizedName = eventName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedName.isEmpty else { return }

        let safeLocale = (locale == "fr") ? "fr" : "en"
        let endpointURL = configuration.supabaseURL
            .appendingPathComponent("rest")
            .appendingPathComponent("v1")
            .appendingPathComponent("rpc")
            .appendingPathComponent("log_app_event")

        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 5.0
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(configuration.supabaseAnonKey, forHTTPHeaderField: "apikey")
        if let token = await authTokenProvider?(), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        } else {
            request.setValue("Bearer \(configuration.supabaseAnonKey)", forHTTPHeaderField: "Authorization")
        }

        let payload = LogAppEventPayload(
            p_session_id: sessionId,
            p_platform: "ios",
            p_event_name: normalizedName,
            p_locale: safeLocale,
            p_path: path.map { String($0.prefix(200)) },
            p_ref_code: cachedRefCode,
            p_utm_source: cachedUtmSource,
            p_utm_campaign: cachedUtmCampaign,
            p_props: props
        )

        guard let body = try? JSONEncoder().encode(payload) else { return }
        request.httpBody = body

        _ = try? await configuration.urlSession.data(for: request)
    }
}

private struct LogAppEventPayload: Encodable {
    let p_session_id: String
    let p_platform: String
    let p_event_name: String
    let p_locale: String
    let p_path: String?
    let p_ref_code: String?
    let p_utm_source: String?
    let p_utm_campaign: String?
    let p_props: [String: String]
}
