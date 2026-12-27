import Foundation
import XCTest
@testable import WanzaiCore

private final class PreM5Credentials: PortalCredentials, @unchecked Sendable {
    func accessToken() -> String? { "demo" }
    func portalCookiesJSON() -> String? { nil }
    func userCode() -> String? { nil }
    func saveAccessToken(_ token: String, userCode: String?) throws {}
    func savePortalCookies(_ cookies: String) throws {}
    func savePortalSession(accessToken: String, userCode: String?, portalCookiesJSON: String) throws {}
}

private final class PreM5PortalTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var statusCode = 200
    private var unreadPayload: String?

    func configure(statusCode: Int, unreadPayload: String? = nil) {
        lock.lock(); self.statusCode = statusCode; self.unreadPayload = unreadPayload; lock.unlock()
    }

    private func snapshot() -> (Int, String?) {
        lock.lock(); defer { lock.unlock() }
        return (statusCode, unreadPayload)
    }

    func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
        let (code, unread) = snapshot()
        let path = URL(string: request.url)?.path ?? ""
        let body: String
        if path.contains("noread") || path.contains("unread") {
            body = unread ?? #"{"success":true,"code":200}"#
        } else if path.contains("news") {
            let start = request.jsonBody?["start"]?.intValue ?? 1
            let count = start == 1 ? 8 : 2
            let firstID = start == 1 ? 1 : 9
            let rows = (0..<count).map { offset in
                #"{"id":"\#(firstID + offset)","title":"演示资讯 \#(firstID + offset)"}"#
            }.joined(separator: ",")
            body = #"{"success":true,"code":200,"data":["# + rows + #"]}"#
        } else if path.contains("message") {
            let page = request.jsonBody?["page"]?.intValue ?? 1
            let rows = (1...2).map { offset in
                let id = (page - 1) * 2 + offset
                return #"{"id":"\#(id)","title":"演示消息 \#(id)","messagegroup":"demo"}"#
            }.joined(separator: ",")
            body = #"{"success":true,"code":200,"rows":["# + rows + #"]}"#
        } else {
            body = #"{"success":true,"code":200,"data":[{"id":1,"groupname":"演示","appinfolist":[{"id":1,"app_name":"演示","app_url":"https://demo.test"}]}]}"#
        }
        return (HzcuRawResponse(statusCode: code, body: body, requestURL: request.url), [])
    }
}

private final class PreM5TronTransport: TronHTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var statusCode = 200
    func setStatus(_ value: Int) { lock.lock(); statusCode = value; lock.unlock() }
    private func status() -> Int { lock.lock(); defer { lock.unlock() }; return statusCode }

    func execute(_ request: HzcuRequest) async throws -> TronHTTPResult {
        if request.url.contains("/api/login?") {
            return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: "{}", requestURL: request.url), headers: ["x-session-id": "demo"])
        }
        let code = status()
        let body = #"{"rollcalls":[{"rollcall_id":1,"course_title":"演示"}]}"#
        return TronHTTPResult(response: HzcuRawResponse(statusCode: code, body: body, requestURL: request.url), headers: [:])
    }
}

final class PreM5CoverageTests: XCTestCase {
    private func limiter() -> HzcuRateLimiter {
        HzcuRateLimiter(forTesting: { 0 }, sleeper: { _ in }, minIntervalMs: 0, perPathMinIntervalMs: 0)
    }

    private func portalRepository(transport: PreM5PortalTransport) -> PortalCampusRepository {
        let client = HzcuClient(rateLimiter: limiter(), credentials: PreM5Credentials(), portalBaseURL: "https://demo.test", transport: transport)
        return PortalCampusRepository(api: PortalApi(client: client), clockMillis: { 1 })
    }

    func testPortalCatalogSuccessAndFailureRetainsStaleCatalog() async {
        let transport = PreM5PortalTransport()
        let repository = portalRepository(transport: transport)
        await repository.refreshCatalog()
        if case .content(let groups, _) = repository.catalogState {
            XCTAssertEqual(groups.first?.title, "演示")
        } else { XCTFail("Expected catalog content") }

        transport.configure(statusCode: 500)
        await repository.refreshCatalog()
        XCTAssertEqual(repository.catalogState.items.first?.title, "演示")
        XCTAssertTrue(repository.catalogState.meta?.stale ?? false)
    }

    func testPortalMessagesUseTopLevelRowsAndAppendPages() async {
        let repository = portalRepository(transport: PreM5PortalTransport())
        await repository.refreshMessages(group: "demo", page: 1, pageSize: 2)
        XCTAssertEqual(repository.messagesState.items.count, 2)
        XCTAssertTrue(repository.messagesState.meta?.hasMore ?? false)
        await repository.refreshMessages(group: "demo", page: 2, pageSize: 2)
        XCTAssertEqual(repository.messagesState.items.map(\.id), ["1", "2", "3", "4"])
    }

    func testPortalNewsPaginationAndUnreadCountRetention() async {
        let transport = PreM5PortalTransport()
        let repository = portalRepository(transport: transport)
        await repository.refreshNews(cataID: 1, page: 1, pageSize: 8)
        XCTAssertEqual(repository.newsState.items.count, 8)
        XCTAssertTrue(repository.newsState.meta?.hasMore ?? false)
        await repository.refreshNews(cataID: 1, page: 2, pageSize: 8)
        XCTAssertEqual(repository.newsState.items.count, 10)
        XCTAssertFalse(repository.newsState.meta?.hasMore ?? true)

        await repository.refreshUnreadCount()
        XCTAssertNil(repository.unreadCount)
        transport.configure(statusCode: 200, unreadPayload: #"{"success":true,"code":200,"data":5}"#)
        await repository.refreshUnreadCount()
        XCTAssertEqual(repository.unreadCount, 5)
        transport.configure(statusCode: 500)
        await repository.refreshUnreadCount()
        XCTAssertEqual(repository.unreadCount, 5)
    }

    func testTronRollcallSuccessFailureUnauthorizedAndEpochReset() async {
        let transport = PreM5TronTransport()
        let client = TronclassClient(transport: transport, rateLimiter: limiter(), accountProvider: { "20260001" }, accessTokenProvider: { "demo" })
        let epoch = AccountEpoch()
        epoch.activate(nonSecretAccount: "20260001")
        let repository = TronCampusRepository(client: client, epoch: epoch, clockMillis: { 1 })

        await repository.refreshRollcalls()
        XCTAssertEqual(repository.rollcallsState.items.count, 1)
        transport.setStatus(500)
        await repository.refreshRollcalls()
        XCTAssertEqual(repository.rollcallsState.items.count, 1)
        XCTAssertTrue(repository.rollcallsState.meta?.stale ?? false)

        transport.setStatus(401)
        await repository.refreshRollcalls()
        if case .sessionExpired = repository.rollcallsState {} else { XCTFail("Expected expired session") }

        epoch.invalidateCurrent()
        if case .firstLoad = repository.rollcallsState {} else { XCTFail("Expected reset state") }
    }

    func testSchoolCalendarTeachingWeekBoundariesAndRoundTrips() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let termMonday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 14)))
        let schoolCalendar = SchoolCalendar(termStart: termMonday, calendar: calendar)
        let beforeTerm = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: termMonday))
        let weekOneSunday = try XCTUnwrap(calendar.date(byAdding: .day, value: 6, to: termMonday))
        let weekTwoMonday = try XCTUnwrap(calendar.date(byAdding: .day, value: 7, to: termMonday))

        XCTAssertNil(schoolCalendar.teachingWeek(for: beforeTerm))
        XCTAssertEqual(schoolCalendar.teachingWeek(for: termMonday), 1)
        XCTAssertEqual(schoolCalendar.teachingWeek(for: weekOneSunday), 1)
        XCTAssertEqual(schoolCalendar.teachingWeek(for: weekTwoMonday), 2)

        for week in 1...2 {
            for weekday in 1...7 {
                let date = try XCTUnwrap(schoolCalendar.date(week: week, weekday: weekday))
                XCTAssertEqual(schoolCalendar.teachingWeek(for: date), week)
                XCTAssertEqual(schoolCalendar.weekday(for: date), weekday)
            }
        }
        XCTAssertNil(schoolCalendar.date(week: 0, weekday: 1))
        XCTAssertNil(schoolCalendar.date(week: 1, weekday: 8))
    }
}
