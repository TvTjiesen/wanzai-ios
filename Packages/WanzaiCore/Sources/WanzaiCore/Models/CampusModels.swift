import Foundation

public enum BackgroundPresetID: String, Sendable, Codable, CaseIterable, Identifiable {
    case porcelain, cream, mist, sakura, lake
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .porcelain: "瓷白"
        case .cream: "暖纸"
        case .mist: "雾灰"
        case .sakura: "樱粉"
        case .lake: "湖蓝"
        }
    }
}

public enum ColorSchemePreference: String, Sendable, Codable, CaseIterable, Identifiable {
    case system, light, dark
    public var id: String { rawValue }
    public var displayName: String {
        switch self { case .system: "跟随系统"; case .light: "浅色"; case .dark: "深色" }
    }
}

public enum HomeBallWorkPhase: String, Sendable, Codable, Equatable {
    case waiting, reading, error, unknown, ready
    public var displayTitle: String {
        switch self { case .waiting: "等待中"; case .reading: "读取中"; case .error: "暂不可用"; case .unknown: "状态未知"; case .ready: "已就绪" }
    }
}

public enum HomeTaskStatus: String, Sendable, Codable, Equatable { case ready, unknown, failed }

public struct HomeBallObservation: Sendable, Codable, Equatable {
    public let reading: Bool
    public let failed: Bool
    public let unknown: Bool
    public let waiting: Bool
    public let updates: [Int64]
    private let legacySummary: String?
    private let legacyHasFreshData: Bool

    public init(reading: Bool = false, failed: Bool = false, unknown: Bool = false, waiting: Bool = false, updates: [Int64] = []) {
        self.reading = reading; self.failed = failed; self.unknown = unknown; self.waiting = waiting; self.updates = updates
        self.legacySummary = nil; self.legacyHasFreshData = false
    }
    public init(phase: HomeBallWorkPhase, summary: String? = nil, hasFreshData: Bool = false) {
        self.reading = phase == .reading; self.failed = phase == .error; self.unknown = phase == .unknown; self.waiting = phase == .waiting; self.updates = []
        self.legacySummary = summary; self.legacyHasFreshData = hasFreshData
    }
    public static let unavailable = HomeBallObservation(unknown: true)
    public var phase: HomeBallWorkPhase {
        if waiting { return .waiting }; if reading { return .reading }; if failed { return .error }; if unknown { return .unknown }; return .ready
    }
    public var summary: String? { legacySummary }
    public var hasFreshData: Bool { legacyHasFreshData || phase == .ready }
    public var snapshot: HomeBallSnapshot { HomeBallSnapshot(observation: self) }
}

public struct HomeBallSnapshot: Sendable, Codable, Equatable {
    public let previous: HomeBallObservation?
    public let readUpdates: [Int64]?
    public let resultRevision: Int
    public let errorRevision: Int
    public let phase: HomeBallWorkPhase
    public let summary: String?
    public let hasFreshData: Bool

    public init(previous: HomeBallObservation? = nil, readUpdates: [Int64]? = nil, resultRevision: Int = 0, errorRevision: Int = 0) {
        self.previous = previous; self.readUpdates = readUpdates; self.resultRevision = resultRevision; self.errorRevision = errorRevision
        self.phase = .unknown; self.summary = nil; self.hasFreshData = false
    }
    fileprivate init(observation: HomeBallObservation) {
        previous = nil; readUpdates = observation.updates; resultRevision = 0; errorRevision = 0
        phase = observation.phase; summary = observation.summary; hasFreshData = observation.hasFreshData
    }
    public func observe(_ next: HomeBallObservation) -> HomeBallSnapshot {
        let nextPhase = next.phase
        return HomeBallSnapshot(previous: HomeBallObservation(phase: phase), readUpdates: next.updates,
            resultRevision: resultRevision + (phase != .ready && nextPhase == .ready ? 1 : 0),
            errorRevision: errorRevision + (phase != .error && nextPhase == .error ? 1 : 0),
            phase: nextPhase, summary: next.summary, hasFreshData: next.hasFreshData)
    }
    private init(previous: HomeBallObservation?, readUpdates: [Int64]?, resultRevision: Int, errorRevision: Int, phase: HomeBallWorkPhase, summary: String?, hasFreshData: Bool) {
        self.previous = previous; self.readUpdates = readUpdates; self.resultRevision = resultRevision; self.errorRevision = errorRevision
        self.phase = phase; self.summary = summary; self.hasFreshData = hasFreshData
    }
}

public enum HomeBallFacts {
    public static func observe(_ observation: HomeBallObservation) -> HomeBallSnapshot { observation.snapshot }
    public static func observe(_ previous: HomeBallSnapshot?, next: HomeBallObservation) -> HomeBallSnapshot {
        (previous ?? HomeBallSnapshot()).observe(next)
    }
}

public struct ScheduleSlot: Sendable, Codable, Identifiable, Equatable {
    public let id: String; public let courseID: Int; public let courseName: String; public let dayOfWeek: Int
    public let periodStart: Int; public let periodEnd: Int; public let weekStart: Int; public let weekEnd: Int
    public let timeLabel: String; public let teacher: String; public let room: String; public let sourceLabel: String; public let sectionLabel: String
    public init(id: String, courseID: Int, courseName: String, dayOfWeek: Int, periodStart: Int, periodEnd: Int, weekStart: Int, weekEnd: Int, timeLabel: String, teacher: String, room: String, sourceLabel: String, sectionLabel: String) {
        self.id=id; self.courseID=courseID; self.courseName=courseName; self.dayOfWeek=dayOfWeek; self.periodStart=periodStart; self.periodEnd=periodEnd; self.weekStart=weekStart; self.weekEnd=weekEnd; self.timeLabel=timeLabel; self.teacher=teacher; self.room=room; self.sourceLabel=sourceLabel; self.sectionLabel=sectionLabel
    }
}

public struct CampusCourse: Sendable, Codable, Identifiable, Equatable {
    public let id: Int; public let name: String; public let courseCode: String; public let teachingClass: String; public let department: String; public let credit: String; public let teachers: String; public let semesterName: String
    public init(id: Int, name: String, courseCode: String, teachingClass: String, department: String, credit: String, teachers: String, semesterName: String) {
        self.id=id; self.name=name; self.courseCode=courseCode; self.teachingClass=teachingClass; self.department=department; self.credit=credit; self.teachers=teachers; self.semesterName=semesterName
    }
}

public enum TodoSource: String, Sendable, Codable, CaseIterable { case portal, tronclass, other }
public struct TodoItem: Sendable, Codable, Identifiable, Equatable {
    public let id: String; public let source: TodoSource; public let title: String; public let subtitle: String; public let deadlineLabel: String; public let isCompleted: Bool; public let isUrgent: Bool; public let courseID: Int?
    public init(id: String, source: TodoSource, title: String, subtitle: String, deadlineLabel: String, isCompleted: Bool, isUrgent: Bool, courseID: Int? = nil) { self.id=id; self.source=source; self.title=title; self.subtitle=subtitle; self.deadlineLabel=deadlineLabel; self.isCompleted=isCompleted; self.isUrgent=isUrgent; self.courseID=courseID }
}
public struct TodoGroup: Sendable, Codable, Identifiable, Equatable { public let id: String; public let title: String; public let items: [TodoItem]; public init(id: String, title: String, items: [TodoItem]) { self.id=id; self.title=title; self.items=items } }
public struct TodoBoard: Sendable, Codable, Equatable { public let groups: [TodoGroup]; public init(groups: [TodoGroup]) { self.groups=groups } }

public struct RollcallItem: Sendable, Codable, Identifiable, Equatable {
    public let id: Int; public let courseID: Int; public let title: String; public let source: String; public let status: String; public let expired: Bool; public let rollcallTime: String; public let endTime: String; public let myStatus: String
    public init(id: Int, courseID: Int, title: String, source: String, status: String, expired: Bool, rollcallTime: String, endTime: String, myStatus: String) { self.id=id; self.courseID=courseID; self.title=title; self.source=source; self.status=status; self.expired=expired; self.rollcallTime=rollcallTime; self.endTime=endTime; self.myStatus=myStatus }
}

public struct PortalBroadcastItem: Sendable, Codable, Identifiable, Equatable { public let id: String; public let title: String; public let summary: String; public let source: String; public let timeLabel: String; public let isUnread: Bool; public let category: String; public init(id: String,title: String,summary: String,source: String,timeLabel: String,isUnread: Bool,category: String) { self.id=id;self.title=title;self.summary=summary;self.source=source;self.timeLabel=timeLabel;self.isUnread=isUnread;self.category=category } }
public struct PortalMessageItem: Sendable, Codable, Identifiable, Equatable { public let id: String; public let title: String; public let summary: String; public let source: String; public let timeLabel: String; public let isUnread: Bool; public let category: String; public init(id: String,title: String,summary: String,source: String,timeLabel: String,isUnread: Bool,category: String) { self.id=id;self.title=title;self.summary=summary;self.source=source;self.timeLabel=timeLabel;self.isUnread=isUnread;self.category=category } }
public struct PortalNewsItem: Sendable, Codable, Identifiable, Equatable { public let id: String; public let title: String; public let summary: String; public let source: String; public let timeLabel: String; public let isUnread: Bool; public let category: String; public init(id: String,title: String,summary: String,source: String,timeLabel: String,isUnread: Bool,category: String) { self.id=id;self.title=title;self.summary=summary;self.source=source;self.timeLabel=timeLabel;self.isUnread=isUnread;self.category=category } }

public struct PortalAppEntry: Sendable, Codable, Identifiable, Equatable { public let id: Int; public let name: String; public let category: String; public let symbolName: String; public let subtitle: String; public let isNative: Bool; public let routeKey: String?; public init(id: Int,name: String,category: String,symbolName: String,subtitle: String,isNative: Bool,routeKey: String? = nil) { self.id=id;self.name=name;self.category=category;self.symbolName=symbolName;self.subtitle=subtitle;self.isNative=isNative;self.routeKey=routeKey } }
public struct PortalAppGroup: Sendable, Codable, Identifiable, Equatable { public let id: String; public let title: String; public let apps: [PortalAppEntry]; public init(id: String,title: String,apps: [PortalAppEntry]) { self.id=id;self.title=title;self.apps=apps } }

public struct HomeQuickActionSpec: Sendable, Identifiable, Equatable { public let id: String; public let title: String; public let symbolName: String; public init(id: String,title: String,symbolName: String) { self.id=id;self.title=title;self.symbolName=symbolName } }
public enum HomeQuickActionCatalog {
    public static let all: [HomeQuickActionSpec] = [HomeQuickActionSpec(id:"timetable",title:"课表",symbolName:"calendar"),HomeQuickActionSpec(id:"jw",title:"教务",symbolName:"graduationcap"),HomeQuickActionSpec(id:"messages",title:"消息",symbolName:"envelope"),HomeQuickActionSpec(id:"appearance",title:"外观",symbolName:"paintpalette"),HomeQuickActionSpec(id:"todo",title:"待办",symbolName:"checklist"),HomeQuickActionSpec(id:"rollcall",title:"签到",symbolName:"person.badge.clock"),HomeQuickActionSpec(id:"courses",title:"课程",symbolName:"books.vertical"),HomeQuickActionSpec(id:"portal",title:"门户",symbolName:"globe"),HomeQuickActionSpec(id:"news",title:"校园资讯",symbolName:"newspaper"),HomeQuickActionSpec(id:"calendar",title:"校历",symbolName:"calendar.day.timeline.left"),HomeQuickActionSpec(id:"library",title:"图书馆",symbolName:"books.vertical.fill"),HomeQuickActionSpec(id:"settings",title:"设置",symbolName:"gearshape")]
    public static let defaults = ["timetable", "jw", "messages", "appearance"]
    public static func normalize(_ ids: [String]) -> [String] {
        var seen = Set<String>(); let known = Set(all.map(\.id))
        return ids.filter { known.contains($0) && seen.insert($0).inserted }
    }
}

public struct ThemeCustomization: Sendable, Codable, Equatable {
    public var accent: String; public var backgroundPresetID: BackgroundPresetID; public var colorSchemeMode: ColorSchemePreference; public var fontFamily: String; public var fontWeightScheme: String; public var bottomBarElasticity: Bool; public var scrollSpringEnabled: Bool; public var showNavigationBadges: Bool; public var manualTeachingWeek: Int?; public var homeQuickActions: [String]
    public init(accent: String = "qingdai", backgroundPresetID: BackgroundPresetID = .cream, colorSchemeMode: ColorSchemePreference = .system, fontFamily: String = "system", fontWeightScheme: String = "regular", bottomBarElasticity: Bool = true, scrollSpringEnabled: Bool = true, showNavigationBadges: Bool = true, manualTeachingWeek: Int? = nil, homeQuickActions: [String] = HomeQuickActionCatalog.defaults) {
        self.accent=accent;self.backgroundPresetID=backgroundPresetID;self.colorSchemeMode=colorSchemeMode;self.fontFamily=fontFamily;self.fontWeightScheme=fontWeightScheme;self.bottomBarElasticity=bottomBarElasticity;self.scrollSpringEnabled=scrollSpringEnabled;self.showNavigationBadges=showNavigationBadges;self.manualTeachingWeek=manualTeachingWeek;self.homeQuickActions=homeQuickActions
    }
    public func validated() -> ThemeCustomization {
        var copy = self; if let week = manualTeachingWeek { copy.manualTeachingWeek = min(max(week, 1), 30) }; copy.homeQuickActions = HomeQuickActionCatalog.normalize(homeQuickActions); return copy
    }
}
