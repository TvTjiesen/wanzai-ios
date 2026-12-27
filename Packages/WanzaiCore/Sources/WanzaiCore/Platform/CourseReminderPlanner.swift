import Foundation

public struct CourseReminderPlan: Sendable, Equatable, Identifiable {
    public let id: String
    public let courseID: Int
    public let title: String
    public let body: String
    public let fireDate: Date
    public let leadMinutes: Int

    public init(id: String, courseID: Int, title: String, body: String, fireDate: Date, leadMinutes: Int) {
        self.id = id
        self.courseID = courseID
        self.title = title
        self.body = body
        self.fireDate = fireDate
        self.leadMinutes = leadMinutes
    }
}

public enum CourseReminderPlanner: Sendable {
    public static func buildPlans(
        slots: [ScheduleSlot],
        week: Int,
        leadMinutes: Int = 15,
        referenceDate: Date = Date(),
        timeZone: TimeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    ) -> [CourseReminderPlan] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        calendar.timeZone = timeZone
        let weekday = calendar.component(.weekday, from: referenceDate)
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        guard let mondayOfWeek = calendar.date(byAdding: .day, value: 1 - isoWeekday, to: calendar.startOfDay(for: referenceDate)) else {
            return []
        }

        var plans: [CourseReminderPlan] = []
        var seen = Set<String>()
        for slot in slots where (slot.weekStart...slot.weekEnd).contains(week) {
            guard (1...7).contains(slot.dayOfWeek),
                  let start = SchoolPeriods.period(number: slot.periodStart)?.start,
                  let parsedTime = parseTime(start),
                  let day = calendar.date(byAdding: .day, value: slot.dayOfWeek - 1, to: mondayOfWeek),
                  let startOfDay = calendar.dateInterval(of: .day, for: day)?.start,
                  let classDate = calendar.date(byAdding: .minute, value: parsedTime.hour * 60 + parsedTime.minute, to: startOfDay) else {
                continue
            }
            let fireDate = classDate.addingTimeInterval(-Double(leadMinutes) * 60)
            let id = "\(slot.id)-w\(week)-m\(leadMinutes)"
            guard fireDate > referenceDate, seen.insert(id).inserted else { continue }
            plans.append(CourseReminderPlan(
                id: id,
                courseID: slot.courseID,
                title: "\(slot.courseName) 即将开始",
                body: "\(leadMinutes) 分钟后 · \(slot.room.isEmpty ? "教室未知" : slot.room)",
                fireDate: fireDate,
                leadMinutes: leadMinutes
            ))
        }
        return plans.sorted { $0.fireDate < $1.fireDate }
    }

    private static func parseTime(_ value: String) -> (hour: Int, minute: Int)? {
        let parts = value.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...23).contains(hour), (0...59).contains(minute) else { return nil }
        return (hour, minute)
    }
}

public protocol KeyValueDefaults: Sendable {
    func string(forKey: String) -> String?
    func set(_ value: String?, forKey: String)
}

public final class InMemoryKeyValueDefaults: KeyValueDefaults, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String] = [:]

    public init() {}

    public func string(forKey: String) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return values[forKey]
    }

    public func set(_ value: String?, forKey: String) {
        lock.lock()
        defer { lock.unlock() }
        values[forKey] = value
    }
}

public final class SystemUserDefaultsStore: KeyValueDefaults, @unchecked Sendable {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func string(forKey: String) -> String? {
        defaults.string(forKey: forKey)
    }

    public func set(_ value: String?, forKey: String) {
        defaults.set(value, forKey: forKey)
    }
}

public final class ThemePreferencesStore: @unchecked Sendable {
    public static let storageKey = "wanzai_theme_customization_v1"

    private let defaults: any KeyValueDefaults

    public init(defaults: any KeyValueDefaults) {
        self.defaults = defaults
    }

    public convenience init(userDefaults: UserDefaults = .standard) {
        self.init(defaults: SystemUserDefaultsStore(defaults: userDefaults))
    }

    public func load() -> ThemeCustomization {
        guard let raw = defaults.string(forKey: Self.storageKey),
              let data = raw.data(using: .utf8),
              let theme = try? JSONDecoder().decode(ThemeCustomization.self, from: data) else {
            return ThemeCustomization().validated()
        }
        return theme.validated()
    }

    public func save(_ theme: ThemeCustomization) {
        guard let data = try? JSONEncoder().encode(theme.validated()),
              let raw = String(data: data, encoding: .utf8) else { return }
        defaults.set(raw, forKey: Self.storageKey)
    }

    public func clear() {
        defaults.set(nil, forKey: Self.storageKey)
    }
}
