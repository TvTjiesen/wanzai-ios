import Foundation

public enum SearchCategory: String, Sendable, Equatable, CaseIterable {
    case feature
    case course
    case todo
    case app
    case notice

    public var boost: Int {
        switch self {
        case .feature: 16
        case .course: 12
        case .todo: 10
        case .app: 6
        case .notice: 4
        }
    }
}

public enum UnifiedSearchAction: Sendable {
    case openTab(Int)
    case openRoute(String)
    case openCourse(Int)
    case openPortalApp(PortalAppEntry)
    case showInfo(title: String, detail: String)
}

public struct UnifiedSearchHit: Sendable, Identifiable {
    public let id: String
    public let category: SearchCategory
    public let title: String
    public let subtitle: String
    public let badge: String
    public let score: Int
    public let action: UnifiedSearchAction

    public init(
        id: String,
        category: SearchCategory,
        title: String,
        subtitle: String = "",
        badge: String = "",
        score: Int,
        action: UnifiedSearchAction
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
        self.score = score
        self.action = action
    }
}

public struct SearchCorpus: Sendable {
    public var apps: [PortalAppEntry]
    public var scheduleSlots: [ScheduleSlot]
    public var courses: [CampusCourse]
    public var todoBoard: TodoBoard
    public var broadcasts: [PortalBroadcastItem]
    public var messages: [PortalMessageItem]
    public var news: [PortalNewsItem]

    public init(
        apps: [PortalAppEntry],
        scheduleSlots: [ScheduleSlot],
        courses: [CampusCourse],
        todoBoard: TodoBoard,
        broadcasts: [PortalBroadcastItem],
        messages: [PortalMessageItem],
        news: [PortalNewsItem]
    ) {
        self.apps = apps
        self.scheduleSlots = scheduleSlots
        self.courses = courses
        self.todoBoard = todoBoard
        self.broadcasts = broadcasts
        self.messages = messages
        self.news = news
    }
}

public struct UnifiedSearchEngine: Sendable {
    public init() {}

    private struct Candidate: Sendable {
        let hit: UnifiedSearchHit
        let searchable: String
        let keywords: String
    }

    private static let aliases: [String: String] = [
        "kb": "课表", "db": "待办", "qd": "签到", "jw": "教务", "ty": "体育",
        "tc": "体测", "xzcy": "学在城院", "xx": "消息", "tz": "通知", "zt": "主题",
        "wg": "外观", "jc": "节次", "tx": "提醒", "zh": "账号", "sys": "扫一扫",
        "zy": "智云", "zhgy": "智慧公寓", "cj": "成绩", "xyk": "校园卡",
        "sjjg": "数据结构", "czxt": "操作系统", "rjgc": "软件工程", "sjk": "数据库"
    ]

    private static let nativeShortcuts: [Candidate] = [
        Candidate(
            hit: UnifiedSearchHit(id: "feat:timetable", category: .feature, title: "课表", subtitle: "本周与今日课程安排", badge: "功能", score: 0, action: .openTab(1)),
            searchable: "课表 周课表 日程 schedule timetable",
            keywords: "kb kc kecheng"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:todos", category: .feature, title: "待办看板", subtitle: "跨源作业与审批任务", badge: "功能", score: 0, action: .openRoute("todoBoard")),
            searchable: "待办 作业 审批 ddl todo",
            keywords: "db zy"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:rollcall", category: .feature, title: "课堂签到", subtitle: "查看并处理进行中的签到", badge: "功能", score: 0, action: .openRoute("rollcall")),
            searchable: "签到 点名 扫码 rollcall",
            keywords: "qd"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:jw", category: .feature, title: "教务系统", subtitle: "课表、考试与成绩概览", badge: "功能", score: 0, action: .openRoute("jw")),
            searchable: "教务 成绩 绩点 gpa 学分 考试",
            keywords: "jw cj"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:tron", category: .feature, title: "学在城院", subtitle: "课程、作业与动态", badge: "功能", score: 0, action: .openRoute("tronHome")),
            searchable: "学在城院 课程 资料 课件 tronclass",
            keywords: "xzcy"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:zy", category: .feature, title: "智云课堂", subtitle: "回放列表与官方同步引导", badge: "功能", score: 0, action: .openRoute("zy")),
            searchable: "智云课堂 回放 录播",
            keywords: "zy zykt"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:szty", category: .feature, title: "数智体育", subtitle: "体测与校园跑查询", badge: "功能", score: 0, action: .openRoute("szty")),
            searchable: "数智体育 校园跑 跑步 体测",
            keywords: "szty ty tc"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:zhgy", category: .feature, title: "智慧公寓", subtitle: "宿舍服务入口", badge: "功能", score: 0, action: .openRoute("zhgy")),
            searchable: "智慧公寓 宿舍",
            keywords: "zhgy"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:notify", category: .feature, title: "通知与消息", subtitle: "门户广播、消息与新闻", badge: "功能", score: 0, action: .openTab(2)),
            searchable: "消息 通知 公告 新闻 notify message",
            keywords: "xx tz"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:appearance", category: .feature, title: "主题与设置", subtitle: "背景预设、深浅色与教学周校准", badge: "设置", score: 0, action: .openRoute("appearance")),
            searchable: "主题 外观 壁纸 液态玻璃 深色 设置",
            keywords: "zt wg sz"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:accounts", category: .feature, title: "账号源", subtitle: "六路会话与安全边界", badge: "设置", score: 0, action: .openRoute("accounts")),
            searchable: "账号 登录 认证 cookie 会话",
            keywords: "zh dl"
        ),
        Candidate(
            hit: UnifiedSearchHit(id: "feat:about", category: .feature, title: "关于柒合院", subtitle: "署名、许可与构建声明", badge: "设置", score: 0, action: .openRoute("about")),
            searchable: "关于 许可 开源 TvTjiesen",
            keywords: "gy"
        )
    ]

    public func search(query: String, in corpus: SearchCorpus, limit: Int = 30) -> [UnifiedSearchHit] {
        guard limit > 0 else { return [] }
        let terms = Self.tokens(query)
        guard !terms.isEmpty else { return [] }
        let expanded = terms.map { Self.aliases[$0] ?? $0 }

        var candidates = Self.nativeShortcuts

        for app in corpus.apps {
            let routeKey = app.routeKey ?? ""
            candidates.append(Candidate(
                hit: UnifiedSearchHit(
                    id: "app:\(app.id)",
                    category: .app,
                    title: app.name,
                    subtitle: app.subtitle,
                    badge: app.isNative ? "原生" : "应用",
                    score: 0,
                    action: .openPortalApp(app)
                ),
                searchable: "\(app.name) \(app.subtitle) \(app.category) \(routeKey)",
                keywords: routeKey.lowercased()
            ))
        }

        for course in corpus.courses {
            candidates.append(Candidate(
                hit: UnifiedSearchHit(
                    id: "course:\(course.id)",
                    category: .course,
                    title: course.name,
                    subtitle: "\(course.courseCode) · \(course.teachers) · \(course.department)",
                    badge: "课程",
                    score: 0,
                    action: .openCourse(course.id)
                ),
                searchable: "\(course.name) \(course.courseCode) \(course.teachers) \(course.department) \(course.teachingClass)",
                keywords: course.courseCode.lowercased()
            ))
        }

        for slot in corpus.scheduleSlots {
            candidates.append(Candidate(
                hit: UnifiedSearchHit(
                    id: "slot:\(slot.id)",
                    category: .course,
                    title: slot.courseName,
                    subtitle: "\(slot.sectionLabel) · \(slot.timeLabel) · \(slot.room)",
                    badge: "课表",
                    score: 0,
                    action: .openCourse(slot.courseID)
                ),
                searchable: "\(slot.courseName) \(slot.room) \(slot.teacher) \(slot.sectionLabel)",
                keywords: ""
            ))
        }

        for item in corpus.todoBoard.groups.flatMap(\.items) {
            candidates.append(Candidate(
                hit: UnifiedSearchHit(
                    id: "todo:\(item.id)",
                    category: .todo,
                    title: item.title,
                    subtitle: "\(item.subtitle) · \(item.deadlineLabel)",
                    badge: item.isCompleted ? "已完成" : "待办",
                    score: 0,
                    action: .openRoute("todoBoard")
                ),
                searchable: "\(item.title) \(item.subtitle) \(item.deadlineLabel)",
                keywords: "db todo"
            ))
        }

        for item in corpus.broadcasts {
            candidates.append(Candidate(
                hit: UnifiedSearchHit(id: "broadcast:\(item.id)", category: .notice, title: item.title, subtitle: item.summary, badge: "广播", score: 0, action: .openTab(2)),
                searchable: "\(item.title) \(item.summary) \(item.source) \(item.category)",
                keywords: "tz"
            ))
        }

        for item in corpus.messages {
            candidates.append(Candidate(
                hit: UnifiedSearchHit(id: "message:\(item.id)", category: .notice, title: item.title, subtitle: item.summary, badge: "消息", score: 0, action: .openTab(2)),
                searchable: "\(item.title) \(item.summary) \(item.source) \(item.category)",
                keywords: "xx"
            ))
        }

        for item in corpus.news {
            candidates.append(Candidate(
                hit: UnifiedSearchHit(id: "news:\(item.id)", category: .notice, title: item.title, subtitle: item.summary, badge: "新闻", score: 0, action: .openTab(2)),
                searchable: "\(item.title) \(item.summary) \(item.source) \(item.category)",
                keywords: "xw"
            ))
        }

        return candidates.compactMap { candidate -> UnifiedSearchHit? in
            let titleNorm = Self.normalize(candidate.hit.title)
            let haystack = Self.normalize(candidate.searchable)
            let keywordNorm = Self.normalize(candidate.keywords)
            var totalScore = 0
            for (raw, term) in zip(terms, expanded) {
                let rawNorm = Self.normalize(raw)
                let expNorm = Self.normalize(term)
                let termScore: Int
                if titleNorm == expNorm || titleNorm == rawNorm {
                    termScore = 100
                } else if titleNorm.hasPrefix(expNorm) || titleNorm.hasPrefix(rawNorm) {
                    termScore = 80
                } else if titleNorm.contains(expNorm) || titleNorm.contains(rawNorm) {
                    termScore = 65
                } else if keywordNorm.split(whereSeparator: \.isWhitespace).contains(where: { $0 == rawNorm || $0.hasPrefix(rawNorm) }) {
                    termScore = 60
                } else if haystack.contains(expNorm) || haystack.contains(rawNorm) {
                    termScore = 45
                } else if Self.fuzzyMatch(rawNorm, in: haystack) || Self.fuzzyMatch(expNorm, in: haystack) {
                    termScore = 25
                } else {
                    return nil
                }
                totalScore += termScore
            }
            return UnifiedSearchHit(
                id: candidate.hit.id,
                category: candidate.hit.category,
                title: candidate.hit.title,
                subtitle: candidate.hit.subtitle,
                badge: candidate.hit.badge,
                score: totalScore + candidate.hit.category.boost,
                action: candidate.hit.action
            )
        }
        .sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            let cmp = $0.title.localizedStandardCompare($1.title)
            if cmp != .orderedSame { return cmp == .orderedAscending }
            return $0.id < $1.id
        }
        .prefix(limit)
        .map { $0 }
    }

    private static func tokens(_ value: String) -> [String] {
        value.split(whereSeparator: \.isWhitespace).map { String($0).lowercased() }
    }

    private static func normalize(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX")).lowercased()
    }

    private static func fuzzyMatch(_ term: String, in text: String) -> Bool {
        guard term.count > 2 else { return false }
        return text.split(whereSeparator: \.isWhitespace).contains { token in
            levenshtein(term, String(token)) <= 1
        }
    }

    private static func levenshtein(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs)
        let b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var row = Array(0...b.count)
        for (i, ca) in a.enumerated() {
            var next = [i + 1]
            for (j, cb) in b.enumerated() {
                next.append(min(next[j] + 1, row[j + 1] + 1, row[j] + (ca == cb ? 0 : 1)))
            }
            row = next
        }
        return row[b.count]
    }
}
