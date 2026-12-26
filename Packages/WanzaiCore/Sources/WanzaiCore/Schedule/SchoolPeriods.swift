import Foundation

public struct SchoolPeriod: Identifiable, Hashable, Sendable {
    public let number: Int
    public let start: String?
    public let end: String?

    public var id: Int { number }

    public init(number: Int, start: String?, end: String?) {
        self.number = number
        self.start = start
        self.end = end
    }
}

public struct SchoolPeriodObservedRange: Hashable, Sendable {
    public let firstPeriod: Int
    public let lastPeriod: Int
    public let label: String

    public init(firstPeriod: Int, lastPeriod: Int, label: String) {
        self.firstPeriod = firstPeriod
        self.lastPeriod = lastPeriod
        self.label = label
    }
}

public enum SchoolPeriods {
    /// Observed ZUCC timetable boundary times (11 periods; nil means not observed in isolation).
    public static let all: [SchoolPeriod] = [
        .init(number: 1, start: "08:00", end: nil),
        .init(number: 2, start: nil, end: "09:35"),
        .init(number: 3, start: "09:50", end: nil),
        .init(number: 4, start: nil, end: "11:25"),
        .init(number: 5, start: "11:30", end: nil),
        .init(number: 6, start: "13:30", end: "14:15"),
        .init(number: 7, start: "14:20", end: "15:05"),
        .init(number: 8, start: "15:20", end: "16:05"),
        .init(number: 9, start: "16:10", end: "16:55"),
        .init(number: 10, start: "18:30", end: "19:15"),
        .init(number: 11, start: nil, end: "20:05")
    ]

    public static let observedRanges: [SchoolPeriodObservedRange] = [
        .init(firstPeriod: 1, lastPeriod: 2, label: "08:00-09:35"),
        .init(firstPeriod: 3, lastPeriod: 4, label: "09:50-11:25"),
        .init(firstPeriod: 1, lastPeriod: 4, label: "08:00-11:25"),
        .init(firstPeriod: 5, lastPeriod: 6, label: "11:30-14:15"),
        .init(firstPeriod: 5, lastPeriod: 8, label: "11:30-16:05"),
        .init(firstPeriod: 6, lastPeriod: 7, label: "13:30-15:05"),
        .init(firstPeriod: 6, lastPeriod: 9, label: "13:30-16:55"),
        .init(firstPeriod: 7, lastPeriod: 8, label: "14:20-16:05"),
        .init(firstPeriod: 8, lastPeriod: 9, label: "15:20-16:55"),
        .init(firstPeriod: 9, lastPeriod: 10, label: "16:10-19:15"),
        .init(firstPeriod: 10, lastPeriod: 11, label: "18:30-20:05")
    ]

    public static func period(number: Int) -> SchoolPeriod? {
        all.first { $0.number == number }
    }

    public static func startOf(_ period: Int) -> String? {
        self.period(number: period)?.start
    }

    public static func endOf(_ period: Int) -> String? {
        self.period(number: period)?.end
    }

    public static func rangeLabel(start: Int, end: Int) -> String? {
        guard let s = startOf(start), let e = endOf(end) else { return nil }
        return "\(s)-\(e)"
    }
}
