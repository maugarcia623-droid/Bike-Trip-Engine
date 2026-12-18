import Foundation
import Testing
@testable import CadenceServices

@Suite("AnalyticsService Tests")
struct AnalyticsServiceTests {
    private func makeIsolatedDefaults() -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "cc.ridecadence.tests.analytics.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (defaults, suiteName)
    }

    private func cleanupDefaults(suiteName: String) {
        UserDefaults.standard.removePersistentDomain(forName: suiteName)
    }

    @Test("Captures and sanitizes creator ref attribution from incoming URL")
    func capturesAttribution() async throws {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { cleanupDefaults(suiteName: suiteName) }

        let service = AnalyticsService(
            configuration: SupabaseConfiguration(),
            userDefaults: defaults,
            sessionId: "test-session-1234"
        )

        let url = try #require(URL(string: "https://ridecadence.cc/p/abc123?ref=FR-Gravel_Pro!&utm_source=youtube"))
        await service.captureAttribution(from: url)

        let ref = await service.currentRefCode()
        #expect(ref == "fr-gravel_pro")
    }

    @Test("Sends log_app_event RPC payload with ios platform and captured ref")
    func sendsLogAppEventRPC() async throws {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { cleanupDefaults(suiteName: suiteName) }

        let captureBox = RequestCaptureBox()
        let (mockId, urlSession) = MockURLProtocol.registerSession { request, body in
            captureBox.set(request, body: body)
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 204,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data())
        }
        defer { MockURLProtocol.unregister(id: mockId) }

        let config = SupabaseConfiguration(
            supabaseURL: URL(string: "https://example.supabase.co")!,
            supabaseAnonKey: "test-anon-key",
            urlSession: urlSession
        )

        let service = AnalyticsService(
            configuration: config,
            userDefaults: defaults,
            sessionId: "ios-session-abcdef"
        )
        let refURL = try #require(URL(string: "cadence://open?via=bikepack-fr"))
        await service.captureAttribution(from: refURL)

        await service.track("headunit_course_pushed", locale: "fr", props: ["provider": "wahoo", "success": "true"])

        let captured = try #require(captureBox.get())
        #expect(captured.request.url?.absoluteString == "https://example.supabase.co/rest/v1/rpc/log_app_event")
        #expect(captured.request.httpMethod == "POST")
        #expect(captured.request.value(forHTTPHeaderField: "apikey") == "test-anon-key")

        let bodyData = try #require(captured.body)
        let json = try #require(try JSONSerialization.jsonObject(with: bodyData) as? [String: Any])
        #expect(json["p_platform"] as? String == "ios")
        #expect(json["p_event_name"] as? String == "headunit_course_pushed")
        #expect(json["p_locale"] as? String == "fr")
        #expect(json["p_ref_code"] as? String == "bikepack-fr")
    }

    @Test("Swallows HTTP 500 errors silently without throwing")
    func swallowsServerErrors() async {
        let (defaults, suiteName) = makeIsolatedDefaults()
        defer { cleanupDefaults(suiteName: suiteName) }

        let (mockId, urlSession) = MockURLProtocol.registerSession { request, _ in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 500,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data("server error".utf8))
        }
        defer { MockURLProtocol.unregister(id: mockId) }

        let config = SupabaseConfiguration(
            supabaseURL: URL(string: "https://example.supabase.co")!,
            supabaseAnonKey: "test-anon-key",
            urlSession: urlSession
        )

        let service = AnalyticsService(
            configuration: config,
            userDefaults: defaults,
            sessionId: "ios-session-err-1"
        )
        await service.track("app_opened", locale: "en")
    }
}

private final class RequestCaptureBox: @unchecked Sendable {
    private let lock = NSLock()
    private var captured: (request: URLRequest, body: Data?)?

    func set(_ request: URLRequest, body: Data?) {
        lock.lock()
        defer { lock.unlock() }
        self.captured = (request, body)
    }

    func get() -> (request: URLRequest, body: Data?)? {
        lock.lock()
        defer { lock.unlock() }
        return captured
    }
}
