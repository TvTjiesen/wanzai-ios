import Foundation
import XCTest
@testable import WanzaiCore

private final class RepositoryCredentials: PortalCredentials, @unchecked Sendable {
    func accessToken() -> String? { "demo-token" }
    func portalCookiesJSON() -> String? { nil }
    func userCode() -> String? { nil }
    func saveAccessToken(_ token: String, userCode: String?) throws {}
    func savePortalCookies(_ cookies: String) throws {}
    func savePortalSession(accessToken: String, userCode: String?, portalCookiesJSON: String) throws {}
}

private final class QueuedTronTransport: TronHTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var coursesStatus = 200
    private var todosStatus = 200
    private func status(for url: String) -> Int { lock.lock(); defer { lock.unlock() }; return url.contains("my-courses") ? coursesStatus : todosStatus }
    func setCoursesStatus(_ status: Int) { lock.lock(); coursesStatus = status; lock.unlock() }
    func setTodosStatus(_ status: Int) { lock.lock(); todosStatus = status; lock.unlock() }
    func execute(_ request: HzcuRequest) async throws -> TronHTTPResult {
        if request.url.contains("/api/login?") {
            return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: "{}", requestURL: request.url), headers: ["x-session-id": "demo-session"])
        }
        let code = status(for: request.url)
        let body = request.url.contains("my-courses") ? #"{"courses":[{"id":1,"name":"演示课程"}]}"# : #"{"todos":[{"id":"101","title":"演示待办"}]}"#
        return TronHTTPResult(response: HzcuRawResponse(statusCode: code, body: body, requestURL: request.url), headers: [:])
    }
}

private final class QueuedHTTPTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var status = 200
    private var reads = 0
    func setStatus(_ value: Int) { lock.lock(); status = value; lock.unlock() }
    var readCount: Int { lock.lock(); defer { lock.unlock() }; return reads }
    private func nextStatusAndRead() -> Int {
        lock.lock(); defer { lock.unlock() }
        reads += 1
        return status
    }
    func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
        let code = nextStatusAndRead()
        return (HzcuRawResponse(statusCode: code, body: #"{"code":200,"success":true,"rows":[{"id":"demo","title":"演示公告","content":"内容"}]}"#, requestURL: request.url), [])
    }
}

final class TronAndTodoRepositoryTests: XCTestCase {
    private func limiter() -> HzcuRateLimiter { HzcuRateLimiter(forTesting: { 0 }, sleeper: { _ in }, minIntervalMs: 0, perPathMinIntervalMs: 0) }
    private func json(_ value: String) -> JSONValue { try! JSONValue.parse(jsonString: value) }

    func testTronParsersCoursesTodosAndRollcalls() {
        let courses = TronParsers.parseCourses(json(#"{"courses":[{"id":1,"name":"演示课程","instructors":[{"name":"演示教师"}]}]}"#))
        XCTAssertEqual(courses.first?.name, "演示课程"); XCTAssertEqual(courses.first?.teachers, "演示教师")
        let todos = TronParsers.parseTodos(json(#"{"todos":[{"id":"101","title":"待办"},{"id":"101","title":"重复"}]}"#))
        XCTAssertEqual(todos.count, 1); XCTAssertEqual(todos.first?.deadlineLabel, "未知截止时间")
        let rollcalls = TronParsers.parseRollcalls(json(#"{"rollcalls":[{"rollcall_id":7,"course_title":"签到演示"}]}"#))
        XCTAssertEqual(rollcalls.first?.id, 7); XCTAssertEqual(rollcalls.first?.title, "签到演示")
    }

    func testAggregatorKeepsCrossSourceDuplicateAndUnavailableGroup() {
        let portal = TodoItem(id: "101", source: .portal, title: "门户", subtitle: "", deadlineLabel: "", isCompleted: false, isUrgent: false)
        let tron = TodoItem(id: "101", source: .tronclass, title: "课堂", subtitle: "", deadlineLabel: "", isCompleted: false, isUrgent: false)
        let board = TodoBoardAggregator.build(portalItems: [portal], portalError: nil, tronItems: [tron], tronError: nil)
        XCTAssertEqual(board.groups.flatMap(\.items).count, 2)
        let unavailable = TodoBoardAggregator.build(portalItems: [], portalError: nil, tronItems: [], tronError: "HTTP 500")
        XCTAssertTrue(unavailable.groups.contains { $0.id == "tronclass-unavailable" && $0.title.contains("暂不可用") })
    }

    func testTronRepositoryRefreshHomeRetainsOnlyFailedSourceAndEpochReset() async {
        let transport = QueuedTronTransport()
        let client = TronclassClient(transport: transport, rateLimiter: limiter(), accountProvider: { "20260001" }, accessTokenProvider: { "demo-token" })
        let epoch = AccountEpoch(); epoch.activate(nonSecretAccount: "20260001")
        let repository = TronCampusRepository(client: client, epoch: epoch, clockMillis: { 1 })
        await repository.refreshHome()
        XCTAssertEqual(repository.coursesState.items.count, 1); XCTAssertEqual(repository.todosState.items.count, 1)
        transport.setTodosStatus(500)
        await repository.refreshHome()
        XCTAssertEqual(repository.coursesState.items.count, 1); XCTAssertFalse(repository.coursesState.meta?.stale ?? true)
        XCTAssertEqual(repository.todosState.items.count, 1); XCTAssertTrue(repository.todosState.meta?.stale ?? false)
        epoch.invalidateCurrent()
        if case .firstLoad = repository.coursesState {} else { XCTFail("courses not reset") }
        if case .firstLoad = repository.todosState {} else { XCTFail("todos not reset") }
    }

    func testPortalRepositoryRetainsBroadcastsHandlesUnauthorizedResetsAndUsesIdLabel() async throws {
        let transport = QueuedHTTPTransport()
        let client = HzcuClient(rateLimiter: limiter(), credentials: RepositoryCredentials(), portalBaseURL: "https://portal.test", transport: transport)
        let api = PortalApi(client: client)
        let epoch = AccountEpoch(); epoch.activate(nonSecretAccount: "20260001")
        let repository = PortalCampusRepository(api: api, epoch: epoch, clockMillis: { 1 })
        await repository.refreshBroadcasts()
        XCTAssertEqual(repository.broadcastsState.items.count, 1)
        transport.setStatus(500); await repository.refreshBroadcasts()
        XCTAssertEqual(repository.broadcastsState.items.count, 1); XCTAssertTrue(repository.broadcastsState.meta?.stale ?? false)
        transport.setStatus(401); await repository.refreshBroadcasts()
        if case .sessionExpired = repository.broadcastsState {} else { XCTFail("expected session expired") }
        transport.setStatus(200)
        _ = try await repository.markMessageRead(id: "demo")
        epoch.suspendOwner()
        if case .firstLoad = repository.broadcastsState {} else { XCTFail("broadcasts not reset") }
    }
}
