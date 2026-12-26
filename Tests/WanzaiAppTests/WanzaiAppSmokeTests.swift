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
}
