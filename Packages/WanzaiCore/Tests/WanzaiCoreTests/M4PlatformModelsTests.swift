import Foundation
import XCTest
@testable import WanzaiCore

final class M4PlatformModelsTests: XCTestCase {
    func testCourseReminderPlannerFiltersSortsAndDeduplicates() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let reference = calendar.date(from: DateComponents(year: 2026, month: 4, day: 6, hour: 7, minute: 50))!
        let activeLater = slot(id: "later", day: 1, period: 3, weeks: 2...4)
        let outOfWeek = slot(id: "excluded", day: 1, period: 3, weeks: 5...8)
        let invalid = slot(id: "invalid", day: 1, period: 99, weeks: 2...4)
        let past = slot(id: "past", day: 1, period: 1, weeks: 2...4)
        let plans = CourseReminderPlanner.buildPlans(
            slots: [activeLater, outOfWeek, invalid, past],
            week: 3,
            leadMinutes: 15,
            referenceDate: reference,
            timeZone: calendar.timeZone
        )
        XCTAssertEqual(plans.map(\.id), ["later-w3-m15"])
        XCTAssertEqual(plans.first?.fireDate, calendar.date(from: DateComponents(year: 2026, month: 4, day: 6, hour: 9, minute: 35)))
        XCTAssertEqual(plans.first?.id, "later-w3-m15")
    }

    func testThemePreferencesStoreRoundtripValidationCorruptionAndClear() {
        let defaults = InMemoryKeyValueDefaults()
        let store = ThemePreferencesStore(defaults: defaults)
        var theme = ThemeCustomization(accent: "custom", manualTeachingWeek: 99)
        theme.homeQuickActions = ["timetable", "timetable"]
        store.save(theme)
        XCTAssertEqual(store.load().manualTeachingWeek, 30)
        XCTAssertEqual(store.load().homeQuickActions, ["timetable"])
        XCTAssertEqual(store.load().accent, "custom")

        defaults.set("{invalid", forKey: ThemePreferencesStore.storageKey)
        XCTAssertEqual(store.load(), ThemeCustomization().validated())
        store.save(theme)
        store.clear()
        XCTAssertEqual(store.load(), ThemeCustomization().validated())
    }

    func testTodayScheduleSnapshotJSONRoundtrip() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 4, day: 6, hour: 8))!
        let source = slot(id: "course-a", day: 1, period: 1, weeks: 1...16)
        let snapshot = TodayScheduleSnapshot.from(
            slots: [source], week: 7, termLabel: "示例学期", isDemo: true,
            pendingTodoCount: 4, activeRollcallCount: 2, now: now
        )
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(TodayScheduleSnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.items, [TodayCourseWidgetItem(id: "course-a", courseName: "示例课程", room: "A101", timeLabel: "08:00-09:35", sectionLabel: "第1-2节", teacher: "示例教师")])
        XCTAssertEqual(decoded.week, 7)
        XCTAssertTrue(decoded.isDemo)
        XCTAssertEqual(decoded.pendingTodoCount, 4)
        XCTAssertEqual(decoded.activeRollcallCount, 2)
    }

    private func slot(id: String, day: Int, period: Int, weeks: ClosedRange<Int>) -> ScheduleSlot {
        ScheduleSlot(
            id: id, courseID: 42, courseName: "示例课程", dayOfWeek: day,
            periodStart: period, periodEnd: period, weekStart: weeks.lowerBound,
            weekEnd: weeks.upperBound, timeLabel: "08:00-09:35", teacher: "示例教师",
            room: "A101", sourceLabel: "测试", sectionLabel: "第1-2节"
        )
    }
}
