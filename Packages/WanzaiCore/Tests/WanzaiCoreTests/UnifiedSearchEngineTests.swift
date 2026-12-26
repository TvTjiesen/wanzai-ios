import XCTest
@testable import WanzaiCore

final class UnifiedSearchEngineTests: XCTestCase {
    private let engine = UnifiedSearchEngine()

    private var demoCorpus: SearchCorpus {
        SearchCorpus(
            apps: DemoCampusData.appGroups.flatMap(\.apps),
            scheduleSlots: DemoCampusData.schedule,
            courses: DemoCampusData.courses,
            todoBoard: DemoCampusData.todos,
            broadcasts: DemoCampusData.broadcasts,
            messages: DemoCampusData.messages,
            news: DemoCampusData.news
        )
    }

    func testEmptyQueryReturnsNoHits() {
        XCTAssertTrue(engine.search(query: "   ", in: demoCorpus).isEmpty)
    }

    func testPinyinAliasMatchesCourseAndFeature() {
        let hits = engine.search(query: "sjjg", in: demoCorpus)
        XCTAssertFalse(hits.isEmpty)
        XCTAssertTrue(hits.contains { $0.title.contains("数据结构") || $0.subtitle.contains("数据结构") })
    }

    func testLimitIsRespected() {
        let hits = engine.search(query: "课", in: demoCorpus, limit: 2)
        XCTAssertLessThanOrEqual(hits.count, 2)
        XCTAssertTrue(engine.search(query: "课", in: demoCorpus, limit: 0).isEmpty)
    }
}
