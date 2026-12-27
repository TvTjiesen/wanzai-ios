import XCTest
import WanzaiCore
@testable import WanzaiApp

@MainActor
final class WanzaiAppSmokeTests: XCTestCase {
    func testDemoGraphPopulatesCoreDatasets() {
        let graph = AppGraph.demo()
        XCTAssertTrue(graph.isDemo)
        XCTAssertFalse(graph.courses.isEmpty)
        XCTAssertFalse(graph.scheduleSlots.isEmpty)
        XCTAssertFalse(graph.todoBoard.groups.isEmpty)
        XCTAssertFalse(graph.rollcalls.isEmpty)
        XCTAssertFalse(graph.appGroups.isEmpty)
    }

    func testAnswerDemoRollcallMarksSignedIn() throws {
        let graph = AppGraph.demo()
        let active = try XCTUnwrap(graph.rollcalls.first { !$0.expired })
        graph.answerDemoRollcall(id: active.id)
        let updated = try XCTUnwrap(graph.rollcalls.first { $0.id == active.id })
        XCTAssertEqual(updated.myStatus, "已签到")
        XCTAssertTrue(updated.expired)
    }

    func testToggleTodoUpdatesPendingCount() throws {
        let graph = AppGraph.demo()
        let firstIncomplete = try XCTUnwrap(graph.todoBoard.groups.flatMap(\.items).first { !$0.isCompleted })
        let before = graph.pendingTodoCount
        graph.toggleTodoCompleted(id: firstIncomplete.id)
        XCTAssertEqual(graph.pendingTodoCount, before - 1)
    }

    func testUnifiedSearchResolvesSjjgFromDemoCorpus() {
        let graph = AppGraph.demo()
        let hits = UnifiedSearchEngine().search(query: "sjjg", in: graph.searchCorpus())
        XCTAssertFalse(hits.isEmpty)
    }

    func testLiveServicesRestoreUsesPairedInMemoryStore() async {
        let store = InMemorySecureStore()
        let graph = AppGraph.withLiveServices(store: store)
        let services = try? XCTUnwrap(graph.liveServices)
        XCTAssertNotNil(services)
        try? services?.sessions.portal.savePortalSession(
            accessToken: "demo-test-token-123456",
            userCode: "20260001",
            portalCookiesJSON: #"{"ca.hzcu.edu.cn":{"CASTGC":"opaque"}}"#
        )
        let restored = await services?.restorePairedSession()
        XCTAssertEqual(restored, .loggedIn)
        XCTAssertTrue(services?.cookieJar.hasCookie(host: "ca.hzcu.edu.cn", name: "CASTGC") == true)
    }

    func testM2Phase2ParsersAreReachableFromAppTarget() {
        XCTAssertTrue(ZyFirstLoginSync.shouldPromptAfterLogin(demoMode: false, skipped: false, alreadyPrompted: false))
        XCTAssertFalse(ZyFirstLoginSync.shouldPromptAfterLogin(demoMode: true, skipped: false, alreadyPrompted: false))
        XCTAssertEqual(QrPayloadParser.extract(#"{"scan_code":{"scan_result":"abc"}}"#), "abc")
        let pasted = parseSztyPaste("SPORT_API_demo_token_abc userId: 80001")
        XCTAssertEqual(pasted.userID, 80001)
    }

    func testLiveRefreshRetainsCachedDataOnFailureAndSignalsBallError() async {
        final class MockPortalTransport: HTTPTransport, @unchecked Sendable {
            private let lock = NSLock()
            private var shouldFail = false
            func setFail(_ value: Bool) { lock.lock(); shouldFail = value; lock.unlock() }
            private func isFailing() -> Bool { lock.lock(); defer { lock.unlock() }; return shouldFail }
            func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
                if isFailing() {
                    return (HzcuRawResponse(statusCode: 500, body: "{}", requestURL: request.url), [])
                }
                if request.url.contains(HzcuEndpoints.portalBroadcastListPath) {
                    return (HzcuRawResponse(statusCode: 200, body: #"{"code":200,"success":true,"rows":[{"id":"b1","title":"实时测试公告","content":"内容","isread":false}]}"#, requestURL: request.url), [])
                }
                if request.url.contains(HzcuEndpoints.portalAppGroupPath) {
                    return (HzcuRawResponse(statusCode: 200, body: #"{"code":200,"success":true,"data":[{"id":1,"groupname":"教学","appinfolist":[{"id":10,"app_name":"课程表","app_url":"https://portal.test/kb"}]}]}"#, requestURL: request.url), [])
                }
                return (HzcuRawResponse(statusCode: 200, body: #"{"code":200,"success":true,"data":3}"#, requestURL: request.url), [])
            }
        }
        final class MockTronTransport: TronHTTPTransport, @unchecked Sendable {
            private let lock = NSLock()
            private var shouldFail = false
            func setFail(_ value: Bool) { lock.lock(); shouldFail = value; lock.unlock() }
            private func isFailing() -> Bool { lock.lock(); defer { lock.unlock() }; return shouldFail }
            func execute(_ request: HzcuRequest) async throws -> TronHTTPResult {
                if request.url.contains("/api/login?") {
                    return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: "{}", requestURL: request.url), headers: ["x-session-id": "sid-test"])
                }
                if isFailing() {
                    return TronHTTPResult(response: HzcuRawResponse(statusCode: 500, body: "{}", requestURL: request.url), headers: [:])
                }
                if request.url.contains("/api/my-courses") {
                    return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: #"{"courses":[{"id":77,"name":"实时软件工程","course_code":"SE101"}]}"#, requestURL: request.url), headers: [:])
                }
                if request.url.contains("/api/todos") {
                    return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: #"{"todo_list":[{"id":9,"title":"实验报告","course_name":"实时软件工程","is_locked":false}]}"#, requestURL: request.url), headers: [:])
                }
                return TronHTTPResult(response: HzcuRawResponse(statusCode: 200, body: #"{"rollcalls":[]}"#, requestURL: request.url), headers: [:])
            }
        }

        let portalTransport = MockPortalTransport()
        let tronTransport = MockTronTransport()
        let store = InMemorySecureStore()
        let limiter = HzcuRateLimiter(forTesting: { 0 }, sleeper: { _ in }, minIntervalMs: 0, perPathMinIntervalMs: 0)
        let services = LiveServices(store: store, rateLimiter: limiter, transport: portalTransport, tronTransport: tronTransport)
        try? services.sessions.portal.savePortalSession(accessToken: "demo-token-123456", userCode: "20260001", portalCookiesJSON: "{}")
        try? services.sessions.tronclass.saveTokens(access: "tron-access", refresh: "tron-refresh")
        services.epoch.activate(nonSecretAccount: "20260001", allowData: true)

        let graph = AppGraph(isDemo: false, liveServices: services)
        await graph.refreshLiveCampusData()

        XCTAssertEqual(graph.courses.first?.name, "实时软件工程")
        XCTAssertEqual(graph.broadcasts.first?.title, "实时测试公告")
        XCTAssertEqual(graph.liveUnreadCount, 3)
        XCTAssertNil(graph.lastErrorMessage)
        XCTAssertFalse(UnifiedSearchEngine().search(query: "实时软件工程", in: graph.searchCorpus()).isEmpty)

        portalTransport.setFail(true)
        tronTransport.setFail(true)
        await graph.refreshLiveCampusData()

        XCTAssertEqual(graph.courses.first?.name, "实时软件工程")
        XCTAssertEqual(graph.broadcasts.first?.title, "实时测试公告")
        XCTAssertNotNil(graph.lastErrorMessage)
        XCTAssertEqual(graph.ballObservation.phase, .error)
    }

    func testHandleScannedQrPayloadValidatesAndRejectsUnrelatedJSON() {
        let graph = AppGraph.demo()
        XCTAssertEqual(graph.handleScannedQrPayload(#"{"scan_code":{"scan_result":" code-42 "}}"#), "code-42")
        XCTAssertEqual(graph.lastScannedRollcallCode, "code-42")
        XCTAssertNil(graph.handleScannedQrPayload(#"{"unrelated":"value"}"#))
        XCTAssertEqual(graph.lastScannedRollcallCode, "code-42")
    }

    func testThemePreferencePersistsAndReminderPlannerRunsInAppTarget() {
        let defaults = InMemoryKeyValueDefaults()
        let store = ThemePreferencesStore(defaults: defaults)
        let graph = AppGraph(isDemo: true, liveServices: nil, themeStore: store)
        graph.theme.backgroundPresetID = .lake
        graph.theme.manualTeachingWeek = 9

        let reloaded = AppGraph(isDemo: true, liveServices: nil, themeStore: store)
        XCTAssertEqual(reloaded.theme.backgroundPresetID, .lake)
        XCTAssertEqual(reloaded.theme.manualTeachingWeek, 9)

        let reference = Date(timeIntervalSince1970: 1_700_000_000)
        let plans = CourseReminderPlanner.buildPlans(
            slots: graph.scheduleSlots,
            week: DemoCampusData.demoCurrentWeek,
            referenceDate: reference
        )
        XCTAssertTrue(plans.allSatisfy { $0.fireDate > reference })
    }

    func testTimetableFiltersByWeekAndDay() {
        let graph = AppGraph.demo()
        graph.scheduleSlots = [
            ScheduleSlot(id: "s1", courseID: 1, courseName: "单周课", dayOfWeek: 2, periodStart: 1, periodEnd: 2, weekStart: 1, weekEnd: 8, timeLabel: "08:00-09:35", teacher: "A", room: "R1", sourceLabel: "演示", sectionLabel: "1-2"),
            ScheduleSlot(id: "s2", courseID: 2, courseName: "后半学期课", dayOfWeek: 2, periodStart: 3, periodEnd: 4, weekStart: 9, weekEnd: 16, timeLabel: "09:50-11:25", teacher: "B", room: "R2", sourceLabel: "演示", sectionLabel: "3-4")
        ]
        XCTAssertEqual(graph.slots(forDay: 2, inWeek: 4).map(\.id), ["s1"])
        XCTAssertEqual(graph.slots(forDay: 2, inWeek: 12).map(\.id), ["s2"])
        XCTAssertTrue(graph.slots(forDay: 3, inWeek: 4).isEmpty)
    }

    func testUnreadCountPrefersLiveAndLogoutResetsToDemo() {
        let store = InMemorySecureStore()
        let services = LiveServices(store: store)
        services.httpCache.write(key: "k", value: "v")
        let graph = AppGraph(isDemo: false, liveServices: services)
        graph.liveUnreadCount = 7
        graph.lastErrorMessage = "HTTP 500"
        graph.lastScannedRollcallCode = "qr-1"
        XCTAssertEqual(graph.unreadCount, 7)

        graph.logoutPortal()
        XCTAssertTrue(graph.isDemo)
        XCTAssertEqual(graph.portalSessionState, .loggedOut)
        XCTAssertNil(graph.liveUnreadCount)
        XCTAssertNil(graph.lastErrorMessage)
        XCTAssertNil(graph.lastScannedRollcallCode)
        XCTAssertEqual(services.httpCache.totalBytes(), 0)
    }

    func testQuickActionUpdateNormalizesAndCapsToFour() {
        let graph = AppGraph.demo()
        graph.updateQuickActions(["timetable", "timetable", "unknown_id", "jw", "messages", "todo", "rollcall"])
        XCTAssertEqual(graph.theme.homeQuickActions, ["timetable", "jw", "messages", "todo"])
        graph.updateQuickActions(["invalid"])
        XCTAssertEqual(graph.theme.homeQuickActions, HomeQuickActionCatalog.defaults)
    }
}
