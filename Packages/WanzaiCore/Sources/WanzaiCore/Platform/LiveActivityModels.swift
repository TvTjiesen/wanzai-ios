import Foundation

public struct TodayCourseWidgetItem: Sendable, Codable, Equatable, Identifiable {
    public let id: String
    public let courseName: String
    public let room: String
    public let timeLabel: String
    public let sectionLabel: String
    public let teacher: String

    public init(id: String, courseName: String, room: String, timeLabel: String, sectionLabel: String, teacher: String) {
        self.id = id
        self.courseName = courseName
        self.room = room
        self.timeLabel = timeLabel
        self.sectionLabel = sectionLabel
        self.teacher = teacher
    }
}

public struct TodayScheduleSnapshot: Sendable, Codable, Equatable {
    public let termLabel: String
    public let week: Int
    public let isDemo: Bool
    public let updatedAtISO: String
    public let items: [TodayCourseWidgetItem]
    public let pendingTodoCount: Int
    public let activeRollcallCount: Int

    public init(termLabel: String, week: Int, isDemo: Bool, updatedAtISO: String, items: [TodayCourseWidgetItem], pendingTodoCount: Int, activeRollcallCount: Int) {
        self.termLabel = termLabel
        self.week = week
        self.isDemo = isDemo
        self.updatedAtISO = updatedAtISO
        self.items = items
        self.pendingTodoCount = pendingTodoCount
        self.activeRollcallCount = activeRollcallCount
    }

    public static func from(
        slots: [ScheduleSlot],
        week: Int,
        termLabel: String,
        isDemo: Bool,
        pendingTodoCount: Int,
        activeRollcallCount: Int,
        now: Date = Date()
    ) -> TodayScheduleSnapshot {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let weekday = calendar.component(.weekday, from: now)
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        let items = slots.filter {
            ( $0.weekStart...$0.weekEnd ).contains(week) && $0.dayOfWeek == isoWeekday
        }.map {
            TodayCourseWidgetItem(id: $0.id, courseName: $0.courseName, room: $0.room, timeLabel: $0.timeLabel, sectionLabel: $0.sectionLabel, teacher: $0.teacher)
        }
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = calendar.timeZone
        return TodayScheduleSnapshot(
            termLabel: termLabel,
            week: week,
            isDemo: isDemo,
            updatedAtISO: formatter.string(from: now),
            items: items,
            pendingTodoCount: pendingTodoCount,
            activeRollcallCount: activeRollcallCount
        )
    }
}

#if canImport(ActivityKit) && os(iOS)
import ActivityKit

public struct ClassActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var courseName: String
        public var room: String
        public var timeLabel: String
        public var sectionLabel: String
        public var statusText: String
        public var progress: Double

        public init(courseName: String, room: String, timeLabel: String, sectionLabel: String, statusText: String, progress: Double) {
            self.courseName = courseName
            self.room = room
            self.timeLabel = timeLabel
            self.sectionLabel = sectionLabel
            self.statusText = statusText
            self.progress = progress
        }
    }

    public var courseID: Int
    public var termLabel: String

    public init(courseID: Int, termLabel: String) {
        self.courseID = courseID
        self.termLabel = termLabel
    }
}
#endif
