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
}
