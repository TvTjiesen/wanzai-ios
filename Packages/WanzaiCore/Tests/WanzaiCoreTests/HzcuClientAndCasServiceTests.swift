import Foundation
import XCTest
@testable import WanzaiCore

private final class ClientTestCredentials: PortalCredentials, @unchecked Sendable {
    private let lock = NSLock()
    private var token: String?
    private var cookies: String?

    init(token: String? = "test-access-token-123456") { self.token = token }
    func accessToken() -> String? { lock.lock(); defer { lock.unlock() }; return token }
    func portalCookiesJSON() -> String? { lock.lock(); defer { lock.unlock() }; return cookies }
    func userCode() -> String? { nil }
    func saveAccessToken(_ token: String, userCode: String?) throws { lock.lock(); self.token = token; lock.unlock() }
    func savePortalCookies(_ cookies: String) throws { lock.lock(); self.cookies = cookies; lock.unlock() }
    func savePortalSession(accessToken: String, userCode: String?, portalCookiesJSON: String) throws {
        lock.lock(); token = accessToken; cookies = portalCookiesJSON; lock.unlock()
    }
}

private final class ClientTestTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var queued: [HzcuRawResponse]
    private var recorded: [HzcuRequest] = []

    init(_ responses: [HzcuRawResponse]) { queued = responses }
    var requests: [HzcuRequest] { lock.lock(); defer { lock.unlock() }; return recorded }
    private func recordAndNext(_ request: HzcuRequest) -> HzcuRawResponse {
        lock.lock(); defer { lock.unlock() }
        recorded.append(request)
        return queued.isEmpty ? HzcuRawResponse(statusCode: 200, body: "{}", requestURL: request.url) : queued.removeFirst()
    }
    func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
        return (recordAndNext(request), [])
    }
}

final class HzcuClientAndCasServiceTests: XCTestCase {
    private func limiter() -> HzcuRateLimiter {
        HzcuRateLimiter(forTesting: { 0 }, sleeper: { _ in }, minIntervalMs: 0, perPathMinIntervalMs: 0)
    }

    func testPortalPostAddsTokenAndDecodesSuccess() async throws {
        let response = HzcuRawResponse(statusCode: 200, body: #"{"code":200,"success":true,"data":"ok"}"#, requestURL: "https://portal.test/api")
        let transport = ClientTestTransport([response])
        let client = HzcuClient(rateLimiter: limiter(), credentials: ClientTestCredentials(), portalBaseURL: "https://portal.test", transport: transport)

        let result = try await client.portalPost(path: "/api", fields: ["name": "sample"])

        XCTAssertTrue(result.success)
        XCTAssertEqual(result.data?.stringValue, "ok")
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.requests[0].fields?["token"], "test-access-token-123456")
        XCTAssertEqual(transport.requests[0].headers["token"], "test-access-token-123456")
    }

    func testPortalPostWithoutRequiredTokenDoesNotCallTransport() async {
        let transport = ClientTestTransport([])
        let client = HzcuClient(rateLimiter: limiter(), credentials: ClientTestCredentials(token: nil), transport: transport)
        do {
            _ = try await client.portalPost(path: "/api")
            XCTFail("Expected missing-token failure")
        } catch let error as HzcuError {
            XCTAssertTrue(error.isAuthFailure)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testCasServiceFindsTokenInPortalJSONEnvelopeAndPersistsSession() async throws {
        let form = #"<form id="fm1" action="/login" method="post"><input name="username" value=""><input name="password" value=""><input name="lt" value="lt1"><input name="execution" value="flow1"><input name="_eventId" value="submit"><input name="authType" value="pwd"></form>"#
        let token = "cas-access-token-123456"
        let responses = [
            HzcuRawResponse(statusCode: 200, body: form, requestURL: "https://cas.test/login"),
            HzcuRawResponse(statusCode: 302, body: "", requestURL: "https://cas.test/login", location: "https://portal.test/finish"),
            HzcuRawResponse(statusCode: 200, body: #"{"success":true,"code":200,"data":{"access_token":"cas-access-token-123456"}}"#, requestURL: "https://portal.test/finish")
        ]
        let transport = ClientTestTransport(responses)
        let credentials = ClientTestCredentials(token: nil)
        let client = HzcuClient(rateLimiter: limiter(), credentials: credentials, portalBaseURL: "https://portal.test", transport: transport)
        let service = HzcuCasService(client: client, pageURLBuilder: { _ in "https://cas.test/login" })

        let result = try await service.login(account: "demo-account", password: "demo-password")

        XCTAssertEqual(result.accessToken, token)
        XCTAssertEqual(result.probeName, "probeTokenInJsonEnvelope")
        XCTAssertEqual(credentials.accessToken(), token)
        XCTAssertEqual(transport.requests.count, 3)
        XCTAssertEqual(transport.requests[1].method, "POST")
        XCTAssertNotEqual(transport.requests[1].fields?["password"], "demo-password")
        XCTAssertFalse(result.description.contains(token))
    }

    func testCasServiceRejectsWrongPasswordWithoutRetry() async {
        let form = #"<form id="fm1" action="/login" method="post"><input name="username" value=""><input name="password" value=""><input name="lt" value="lt1"><input name="execution" value="flow1"><input name="_eventId" value="submit"><input name="authType" value="pwd"></form>"#
        let responses = [
            HzcuRawResponse(statusCode: 200, body: form, requestURL: "https://cas.test/login"),
            HzcuRawResponse(statusCode: 200, body: "<html><body>密码错误</body></html>", requestURL: "https://cas.test/login")
        ]
        let transport = ClientTestTransport(responses)
        let client = HzcuClient(rateLimiter: limiter(), credentials: ClientTestCredentials(token: nil), portalBaseURL: "https://portal.test", transport: transport)
        let service = HzcuCasService(client: client, pageURLBuilder: { _ in "https://cas.test/login" })
        do {
            _ = try await service.login(account: "demo-account", password: "wrong-password")
            XCTFail("Expected authenticationRejected")
        } catch let error as HzcuError {
            XCTAssertTrue(error.isCredentialRejected)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        XCTAssertEqual(transport.requests.count, 2)
    }
}
