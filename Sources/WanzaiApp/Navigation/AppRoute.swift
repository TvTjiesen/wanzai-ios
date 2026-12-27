import Foundation

enum MainTab: Int, CaseIterable, Identifiable, Hashable, Sendable {
    case home = 0
    case timetable = 1
    case notify = 2
    case apps = 3
    case settings = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .home: "首页"
        case .timetable: "课表"
        case .notify: "消息"
        case .apps: "应用"
        case .settings: "设置"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house"
        case .timetable: "calendar"
        case .notify: "message"
        case .apps: "square.grid.2x2"
        case .settings: "gearshape"
        }
    }
}

enum AppRoute: Hashable, Sendable {
    case todoBoard
    case rollcall
    case jw
    case tronHome
    case szty
    case zy
    case cjhHome
    case zhgy
    case courseDetail(Int)
    case appearance
    case about
    case accounts
}
