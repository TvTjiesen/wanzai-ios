import XCTest
@testable import WanzaiCore

final class Cjh52ParsersTests: XCTestCase {
    func testEmptyArrayProducesEmptyEntries() {
        XCTAssertEqual(Cjh52Parsers.parseEntries([], category: "演示"), [])
    }

    func testSkipsMissingOrEmptyTitles() {
        let items: [JSONValue] = [
            .object(["title": .string("  ")]),
            .object(["address": .string("地点")]),
            .object(["title": .string("有效")])
        ]
        XCTAssertEqual(Cjh52Parsers.parseEntries(items, category: "活动").map(\.title), ["有效"])
    }

    func testExtractsActivityAndNoticeFields() {
        let items: [JSONValue] = [
            .object(["id": .string("demo"), "activityName": .string("活动名"), "address": .string("地点"), "startTime": .string("2026-01-01")]),
            .object(["id": .string("demo-2"), "noticeTitle": .string("通知标题"), "content": .string("通知内容"), "publishTime": .string("2026-01-02")])
        ]
        let entries = Cjh52Parsers.parseEntries(items, category: "综合")
        XCTAssertEqual(entries[0].title, "活动名"); XCTAssertEqual(entries[0].subtitle, "地点"); XCTAssertEqual(entries[0].timeLabel, "2026-01-01")
        XCTAssertEqual(entries[1].title, "通知标题"); XCTAssertEqual(entries[1].subtitle, "通知内容"); XCTAssertEqual(entries[1].timeLabel, "2026-01-02")
    }
}
