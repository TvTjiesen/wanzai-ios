import XCTest
@testable import WanzaiCore

final class SchoolScheduleTests: XCTestCase {
    func testAllElevenObservedPeriodRangesAreSelfConsistent() {
        XCTAssertEqual(SchoolPeriods.all.map(\.number), Array(1...11))
        XCTAssertEqual(SchoolPeriods.observedRanges.count, 11)
        for range in SchoolPeriods.observedRanges {
            XCTAssertEqual(
                SchoolPeriods.rangeLabel(start: range.firstPeriod, end: range.lastPeriod),
                range.label,
                "Mismatch for periods \(range.firstPeriod)-\(range.lastPeriod)"
            )
        }
        XCTAssertNil(SchoolPeriods.period(number: 0))
        XCTAssertNil(SchoolPeriods.period(number: 12))
    }

    func testSchoolCalendarUsesMondayBasedTeachingWeeks() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let termStart = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 14)))
        let schoolCalendar = SchoolCalendar(termStart: termStart, calendar: calendar)
        let weekTwoMonday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 21)))

        XCTAssertEqual(schoolCalendar.teachingWeek(for: termStart), 1)
        XCTAssertEqual(schoolCalendar.teachingWeek(for: weekTwoMonday), 2)
        XCTAssertEqual(schoolCalendar.weekday(for: termStart), 1)
        XCTAssertEqual(schoolCalendar.date(week: 2, weekday: 1), weekTwoMonday)
    }
}
