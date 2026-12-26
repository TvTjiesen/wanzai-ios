import Foundation
import XCTest
@testable import WanzaiCore

private final class PortalTronTestCredentials: PortalCredentials, @unchecked Sendable {
    private let lock = NSLock()
    private var savedToken: String?
    init(token: String? = "portal-token-123456789") { savedToken = token }
    func accessToken() -> String? { lock.lock(); defer { lock.unlock() }; return savedToken }
    func portalCookiesJSON() -> String? { nil }
    func userCode() -> String? { nil }
    func saveAccessToken(_ token: String, userCode: String?) throws { lock.lock(); savedToken = token; lock.unlock() }
    func savePortalCookies(_ cookies: String) throws {}
    func savePortalSession(accessToken: String, userCode: String?, portalCookiesJSON: String) throws {
        lock.lock(); savedToken = accessToken; lock.unlock()
    }
}

private final class PortalTronTestTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var captured: [HzcuRequest] = []
    var requests: [HzcuRequest] { lock.lock(); defer { lock.unlock() }; return captured }
    private func record(_ request: HzcuRequest) { lock.lock(); captured.append(request); lock.unlock() }
    func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
        record(request)
        return (HzcuRawResponse(statusCode: 200, body: #"{"success":true,"code":200,"data":[]}"#, requestURL: request.url), [])
    }
}

private final class PortalTronTestTronTransport: TronHTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var captured: [HzcuRequest] = []
    var requests: [HzcuRequest] { lock.lock(); defer { lock.unlock() }; return captured }
    private func record(_ request: HzcuRequest) { lock.lock(); captured.append(request); lock.unlock() }
    func execute(_ request: HzcuRequest) async throws -> TronHTTPResult {
        record(request)
        if request.url.contains("/api/login?") {
            return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: "{}", requestURL: request.url), headers: ["x-session-id": "session-test"])
        }
        return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: #"{"items":[]}"#, requestURL: request.url), headers: [:])
    }
}

final class PortalTronCjh52ClientsTests: XCTestCase {
    private func limiter() -> HzcuRateLimiter {
        HzcuRateLimiter(forTesting: { 0 }, sleeper: { _ in }, minIntervalMs: 0, perPathMinIntervalMs: 0)
    }

    func testPortalApiBuildsJSONSearchRequestWithToken() async throws {
        let transport = PortalTronTestTransport()
        let client = HzcuClient(rateLimiter: limiter(), credentials: PortalTronTestCredentials(), portalBaseURL: "https://portal.test", transport: transport)
        let api = PortalApi(client: client)

        let response = try await api.searchApps(keyword: "library", pageIndex: 2, pageSize: 7)

        XCTAssertTrue(response.success)
        let request = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(request.method, "POST")
        XCTAssertEqual(request.jsonBody?["appName"]?.stringValue, "library")
        XCTAssertEqual(request.jsonBody?["pageindex"]?.intValue, 2)
        XCTAssertEqual(request.jsonBody?["pagesize"]?.intValue, 7)
        XCTAssertEqual(request.jsonBody?["token"]?.stringValue, "portal-token-123456789")
    }

    func testTronclassClientExchangesSessionAndFetchesJSON() async throws {
        let transport = PortalTronTestTronTransport()
        let client = TronclassClient(transport: transport, rateLimiter: limiter(), accountProvider: { "demo-account" }, accessTokenProvider: { "access-token-123456" })

        let result = try await client.todos()

        XCTAssertEqual(result["items"]?.arrayValue, [])
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertTrue(transport.requests[0].url.contains("/api/login?login=access_token"))
        XCTAssertEqual(transport.requests[0].jsonBody?["user_name"]?.stringValue, "demo-account")
        XCTAssertEqual(transport.requests[1].headers["X-SESSION-ID"], "session-test")
        XCTAssertTrue(transport.requests[1].url.hasSuffix("/api/todos"))
    }

    func testCjh52SignatureHasDeterministicHeadersAndLetterNonce() {
        let nonce = "AbCdEfGhIjKlMnOp"
        let signature = Cjh52Signature.sign(path: "/dapi/v2/test", bodyJSON: nil, appCode: "6", timestampMillis: 1_700_000_000_000, nonce: nonce)

        XCTAssertEqual(signature.xBd, nonce)
        XCTAssertEqual(signature.xXw, "1700000000000")
        XCTAssertEqual(signature.asDictionary.keys.sorted(), ["X-BD", "X-QW", "X-XW"])
        XCTAssertEqual(signature.xQw.count, 32)
        XCTAssertTrue(signature.xQw.allSatisfy { $0.isHexDigit && !$0.isUppercase })
    }

    func testPortalApiNewsRangeAndEmptyReadIdGuard() async throws {
        let transport = PortalTronTestTransport()
        let client = HzcuClient(rateLimiter: limiter(), credentials: PortalTronTestCredentials(), portalBaseURL: "https://portal.test", transport: transport)
        let api = PortalApi(client: client)

        let skipped = try await api.markMessageRead(id: "")
        XCTAssertFalse(skipped)
        XCTAssertTrue(transport.requests.isEmpty)

        _ = try await api.fetchNewsList(cataID: 42, page: 2, pageSize: 8)
        let req = try XCTUnwrap(transport.requests.first)
        XCTAssertEqual(req.jsonBody?["start"]?.intValue, 9)
        XCTAssertEqual(req.jsonBody?["end"]?.intValue, 16)
        XCTAssertEqual(req.jsonBody?["cataid"]?.intValue, 42)
    }

    func testCjh52ClientAttachesSignatureAndHandlesNullArrayAndUnauthorized() async throws {
        final class Flag: @unchecked Sendable {
            private let lock = NSLock()
            private var value = false
            func set() { lock.lock(); value = true; lock.unlock() }
            func get() -> Bool { lock.lock(); defer { lock.unlock() }; return value }
        }
        final class CustomTransport: HTTPTransport, @unchecked Sendable {
            private let lock = NSLock()
            var body: String
            var status: Int
            var last: HzcuRequest?
            init(status: Int, body: String) { self.status = status; self.body = body }
            private func recordAndRead(_ request: HzcuRequest) -> (Int, String) {
                lock.lock(); defer { lock.unlock() }
                last = request
                return (status, body)
            }
            func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
                let (s, b) = recordAndRead(request)
                return (HzcuRawResponse(statusCode: s, body: b, requestURL: request.url), [])
            }
        }

        let t1 = CustomTransport(status: 200, body: #"{"code":200,"msg":"ok","data":null}"#)
        let c1 = HzcuClient(rateLimiter: limiter(), credentials: PortalTronTestCredentials(), portalBaseURL: "https://portal.test", transport: t1)
        let cjh1 = Cjh52Client(transport: c1, tokenProvider: { "cjh-token-123456" })
        let items = try await cjh1.postForArray(path: "/dapi/v2/test")
        XCTAssertTrue(items.isEmpty)
        XCTAssertEqual(t1.last?.headers["Authorization"], "Bearer cjh-token-123456")
        XCTAssertNotNil(t1.last?.headers["X-BD"])
        XCTAssertNotNil(t1.last?.headers["X-XW"])
        XCTAssertNotNil(t1.last?.headers["X-QW"])

        let flag = Flag()
        let t2 = CustomTransport(status: 200, body: #"{"code":401,"msg":"expired","data":null}"#)
        let c2 = HzcuClient(rateLimiter: limiter(), credentials: PortalTronTestCredentials(), portalBaseURL: "https://portal.test", transport: t2)
        let cjh2 = Cjh52Client(transport: c2, tokenProvider: { "cjh-token-123456" }, onUnauthorized: { flag.set() })
        do {
            _ = try await cjh2.postForObject(path: "/dapi/v2/test")
            XCTFail("Expected loginExpired")
        } catch let error as HzcuError {
            XCTAssertTrue(error.isAuthFailure)
        }
        XCTAssertTrue(flag.get())
    }
}
