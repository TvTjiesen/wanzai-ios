import Foundation

/// Calendar helpers for the Monday-based, seven-day teaching week.
public struct SchoolCalendar: Sendable {
    public let calendar: Calendar
    public let termStart: Date

    public init(termStart: Date, calendar: Calendar = .current) {
        var mondayCalendar = calendar
        mondayCalendar.firstWeekday = 2
        mondayCalendar.minimumDaysInFirstWeek = 4
        self.termStart = mondayCalendar.startOfDay(for: termStart)
        self.calendar = mondayCalendar
    }

    public func teachingWeek(for date: Date) -> Int? {
        let day = calendar.startOfDay(for: date)
        let start = calendar.startOfDay(for: termStart)
        guard let weekday = calendar.dateComponents([.weekday], from: start).weekday,
              let monday = calendar.date(byAdding: .day, value: -(weekday + 5) % 7, to: start),
              day >= monday,
              let dayOffset = calendar.dateComponents([.day], from: monday, to: day).day
        else { return nil }
        return dayOffset / 7 + 1
    }

    public func weekday(for date: Date) -> Int {
        let value = calendar.component(.weekday, from: date)
        return value == 1 ? 7 : value - 1
    }

    public func date(week: Int, weekday: Int) -> Date? {
        guard week > 0, (1...7).contains(weekday) else { return nil }
        let startWeekday = calendar.component(.weekday, from: termStart)
        guard let monday = calendar.date(byAdding: .day, value: -(startWeekday + 5) % 7, to: termStart) else { return nil }
        return calendar.date(byAdding: .day, value: (week - 1) * 7 + weekday - 1, to: monday)
    }
}
