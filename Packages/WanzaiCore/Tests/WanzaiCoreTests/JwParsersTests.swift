import Foundation
import XCTest
@testable import WanzaiCore

final class JwParsersTests: XCTestCase {
    func testDayPeriodDoesNotConfuseWeekRangeWithPeriod() {
        let value = JwTimetableParser.dayPeriod("1-16周 星期二 第3-4节")
        XCTAssertEqual(value?.day, 2)
        XCTAssertEqual(value?.start, 3)
        XCTAssertEqual(value?.end, 4)
    }

    func testPeriodOnlyAndLongHeaderRejection() {
        let period = JwTimetableParser.periodOnly("1-2")
        XCTAssertEqual(period?.start, 1)
        XCTAssertEqual(period?.end, 2)
        XCTAssertNil(JwTimetableParser.periodOnly("课程安排标题"))
    }

    func testParseJSONKeepsUnparseableEntries() throws {
        let root = try JSONValue.parse(jsonString: #"{"kbList":[{"kcmc":"demo course","xqj":2,"jc":"1-2","zcd":"1-16周"},{"unknown":"kept"}]}"#)
        let result = JwTimetableParser.parseJSON(root)
        XCTAssertEqual(result.slots.count, 1)
        XCTAssertEqual(result.unparsed.count, 1)
        XCTAssertTrue(result.unparsed[0].contains("unknown"))
    }

    func testLetterGradeRetainsCreditsButIsExcludedFromWeightedAverage() {
        let summary = JwScoreSummarizer.summarize([
            JwScore(id: "a", courseName: "numeric", credit: 3, rawScore: "90", score: nil, gradePoint: 4, termLabel: "demo"),
            JwScore(id: "b", courseName: "letter", credit: 2, rawScore: "优秀", score: nil, gradePoint: nil, termLabel: "demo")
        ])
        XCTAssertEqual(summary.credits, 5)
        XCTAssertEqual(summary.creditCount, 2)
        XCTAssertEqual(summary.weightedScore, 90)
        XCTAssertEqual(summary.excludedFromAverage, 1)
    }
}
