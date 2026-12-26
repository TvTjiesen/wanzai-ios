import Foundation

/// Fictional, offline-only campus data for previews and demos.
public enum DemoCampusData {
    public static let demoAccount = "20260001"
    public static let studentName = "林屿"
    public static let demoCurrentWeek = 14
    public static let demoTermLabel = "2026-2027 学年第一学期"

    public static let courses: [CampusCourse] = [
        CampusCourse(id: 101, name: "程序设计基础", courseCode: "CS101", teachingClass: "软工演示班", department: "计算机学院", credit: "4", teachers: "周老师", semesterName: demoTermLabel),
        CampusCourse(id: 102, name: "离散数学", courseCode: "MATH120", teachingClass: "理科演示班", department: "理学院", credit: "3", teachers: "陈老师", semesterName: demoTermLabel),
        CampusCourse(id: 103, name: "大学英语（提升）", courseCode: "ENG202", teachingClass: "英语演示班", department: "外国语学院", credit: "2", teachers: "林老师", semesterName: demoTermLabel),
        CampusCourse(id: 104, name: "数据结构与算法", courseCode: "CS204", teachingClass: "软工演示班", department: "计算机学院", credit: "4", teachers: "许老师", semesterName: demoTermLabel),
        CampusCourse(id: 105, name: "数据库系统", courseCode: "CS230", teachingClass: "软工演示班", department: "计算机学院", credit: "3", teachers: "沈老师", semesterName: demoTermLabel),
        CampusCourse(id: 106, name: "软件工程导论", courseCode: "SE201", teachingClass: "软工演示班", department: "计算机学院", credit: "2", teachers: "顾老师", semesterName: demoTermLabel),
        CampusCourse(id: 107, name: "中国近现代史纲要", courseCode: "HIST110", teachingClass: "通识演示班", department: "人文学院", credit: "3", teachers: "唐老师", semesterName: demoTermLabel),
        CampusCourse(id: 108, name: "体育（羽毛球）", courseCode: "PE118", teachingClass: "体育演示班", department: "体育部", credit: "1", teachers: "吴老师", semesterName: demoTermLabel)
    ]

    public static let schedule: [ScheduleSlot] = [
        slot("s101", 101, "程序设计基础", 1, 1, 2, "08:00–09:35", "周老师", "知行楼 201"),
        slot("s102", 102, "离散数学", 1, 3, 4, "10:00–11:35", "陈老师", "知行楼 305"),
        slot("s103", 104, "数据结构与算法", 2, 1, 2, "08:00–09:35", "许老师", "明理楼 402"),
        slot("s104", 103, "大学英语（提升）", 2, 5, 6, "13:30–15:05", "林老师", "语音中心 106"),
        slot("s105", 105, "数据库系统", 3, 3, 4, "10:00–11:35", "沈老师", "知行楼 203"),
        slot("s106", 106, "软件工程导论", 4, 1, 2, "08:00–09:35", "顾老师", "明理楼 208"),
        slot("s107", 107, "中国近现代史纲要", 4, 5, 6, "13:30–15:05", "唐老师", "人文楼 101"),
        slot("s108", 108, "体育（羽毛球）", 5, 3, 4, "10:00–11:35", "吴老师", "风雨操场 2号馆")
    ]

    public static let rollcalls: [RollcallItem] = [
        RollcallItem(id: 1, courseID: 101, title: "程序设计课堂签到", source: "智云课堂", status: "待签到", expired: false, rollcallTime: "今天 08:05", endTime: "08:15", myStatus: "待签到"),
        RollcallItem(id: 2, courseID: 108, title: "体育课到课确认", source: "校园服务", status: "未知", expired: false, rollcallTime: "周五 10:05", endTime: "10:20", myStatus: "状态未知"),
        RollcallItem(id: 3, courseID: 104, title: "算法课课堂签到", source: "智云课堂", status: "已结束", expired: true, rollcallTime: "周二 08:05", endTime: "08:20", myStatus: "已结束")
    ]

    public static let todos = TodoBoard(groups: [
        TodoGroup(id: "today", title: "今天", items: [
            TodoItem(id: "todo-01", source: .tronclass, title: "完成链表练习", subtitle: "数据结构与算法", deadlineLabel: "今天 21:00", isCompleted: false, isUrgent: true, courseID: 104),
            TodoItem(id: "todo-02", source: .portal, title: "确认本周课表", subtitle: "教务服务", deadlineLabel: "今天", isCompleted: false, isUrgent: false),
            TodoItem(id: "todo-03", source: .tronclass, title: "阅读单元材料", subtitle: "大学英语（提升）", deadlineLabel: "今天 23:00", isCompleted: true, isUrgent: false, courseID: 103)
        ]),
        TodoGroup(id: "upcoming", title: "近期", items: [
            TodoItem(id: "todo-04", source: .tronclass, title: "数据库概念模型作业", subtitle: "数据库系统", deadlineLabel: "周四 20:00", isCompleted: false, isUrgent: true, courseID: 105),
            TodoItem(id: "todo-05", source: .other, title: "提交课程反馈", subtitle: "软件工程导论", deadlineLabel: "周日", isCompleted: false, isUrgent: false, courseID: 106)
        ])
    ])

    public static let broadcasts = [
        PortalBroadcastItem(id: "b-01", title: "关于教学楼开放时间的提示", summary: "本周自习区域开放时间有调整，请留意楼宇公告。", source: "校园门户", timeLabel: "今天 09:10", isUnread: true, category: "通知"),
        PortalBroadcastItem(id: "b-02", title: "校园网络维护安排", summary: "部分区域将进行例行维护，服务可能短时波动。", source: "信息服务中心", timeLabel: "昨天", isUnread: false, category: "服务")
    ]
    public static let messages = [
        PortalMessageItem(id: "m-01", title: "课程资料已更新", summary: "数据结构与算法：新增本周讲义与练习说明。", source: "课程平台", timeLabel: "今天 10:20", isUnread: true, category: "课程"),
        PortalMessageItem(id: "m-02", title: "教务提醒", summary: "请在个人课表中核对教学周安排。", source: "教务服务", timeLabel: "昨天 16:40", isUnread: false, category: "教务")
    ]
    public static let news = [
        PortalNewsItem(id: "n-01", title: "春日校园公共艺术展开展", summary: "展览汇集学生创作与校园公共空间设计作品。", source: "校园新闻", timeLabel: "今天", isUnread: true, category: "校园文化"),
        PortalNewsItem(id: "n-02", title: "图书馆推出专题书展", summary: "以科学思维与数字人文为主题的馆藏书展开放。", source: "图书馆", timeLabel: "昨天", isUnread: false, category: "阅读")
    ]
    public static let appGroups = [
        PortalAppGroup(id: "study", title: "学习与教务", apps: [
            PortalAppEntry(id: 1, name: "教务系统", category: "学习与教务", symbolName: "graduationcap", subtitle: "课程与成绩", isNative: true, routeKey: "jw"),
            PortalAppEntry(id: 2, name: "智云课堂", category: "学习与教务", symbolName: "books.vertical", subtitle: "课程学习", isNative: false, routeKey: "tronclass"),
            PortalAppEntry(id: 3, name: "校园课表", category: "学习与教务", symbolName: "calendar", subtitle: "教学安排", isNative: true, routeKey: "timetable")
        ]),
        PortalAppGroup(id: "life", title: "校园生活", apps: [
            PortalAppEntry(id: 4, name: "图书馆", category: "校园生活", symbolName: "books.vertical.fill", subtitle: "馆藏与服务", isNative: false, routeKey: "library"),
            PortalAppEntry(id: 5, name: "校园消息", category: "校园生活", symbolName: "envelope", subtitle: "通知与动态", isNative: true, routeKey: "messages"),
            PortalAppEntry(id: 6, name: "外观设置", category: "校园生活", symbolName: "paintpalette", subtitle: "个性化体验", isNative: true, routeKey: "appearance")
        ])
    ]
    public static let homeSummary = HomeCampusSummary(week: demoCurrentWeek, termLabel: demoTermLabel, todayCourseCount: 2, pendingTodoCount: 3, unreadMessageCount: 1)
    public static let courseSummary = CampusCourseSummary(totalCourses: courses.count, totalCredits: 22, semesterName: demoTermLabel)

    private static func slot(_ id: String, _ courseID: Int, _ name: String, _ day: Int, _ start: Int, _ end: Int, _ time: String, _ teacher: String, _ room: String) -> ScheduleSlot {
        ScheduleSlot(id: id, courseID: courseID, courseName: name, dayOfWeek: day, periodStart: start, periodEnd: end, weekStart: 1, weekEnd: 18, timeLabel: time, teacher: teacher, room: room, sourceLabel: "教务课表", sectionLabel: "第\(start)–\(end)节")
    }
}

public struct HomeCampusSummary: Sendable, Codable, Equatable {
    public let week: Int; public let termLabel: String; public let todayCourseCount: Int; public let pendingTodoCount: Int; public let unreadMessageCount: Int
    public init(week: Int, termLabel: String, todayCourseCount: Int, pendingTodoCount: Int, unreadMessageCount: Int) { self.week=week; self.termLabel=termLabel; self.todayCourseCount=todayCourseCount; self.pendingTodoCount=pendingTodoCount; self.unreadMessageCount=unreadMessageCount }
}
public struct CampusCourseSummary: Sendable, Codable, Equatable {
    public let totalCourses: Int; public let totalCredits: Double; public let semesterName: String
    public init(totalCourses: Int, totalCredits: Double, semesterName: String) { self.totalCourses=totalCourses; self.totalCredits=totalCredits; self.semesterName=semesterName }
}
