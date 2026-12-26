import Foundation
import Observation
import WanzaiCore

/// Single live networking & session bundle wired once inside `AppGraph`.
final class LiveServices: Sendable {
    let store: any SecureStore
    let epoch: AccountEpoch
    let sessions: SessionTransaction
    let cookieJar: HzcuCookieJar
    let client: HzcuClient
    let casService: HzcuCasService
    let portalAPI: PortalApi
    let tronclass: TronclassClient
    let cjh52: Cjh52Client
    let szty: SztyClient
    let httpCache: ResponseCache

    init(store: any SecureStore = KeychainSecureStore(), cacheDirectoryURL: URL? = nil) {
        self.store = store
        let epoch = AccountEpoch()
        self.epoch = epoch
        let sessions = SessionTransaction(store: store)
        self.sessions = sessions
        let jar = HzcuCookieJar()
        self.cookieJar = jar
        let client = HzcuClient(
            cookieJar: jar,
            rateLimiter: .shared,
            credentials: sessions.portal,
            epoch: epoch
        )
        self.client = client
        let cas = HzcuCasService(client: client)
        self.casService = cas
        client.setRenewSession { _ in
            (try? await cas.renewWithExistingSession()) ?? false
        }
        self.portalAPI = PortalApi(client: client)
        self.tronclass = TronclassClient(
            rateLimiter: .shared,
            accountProvider: { sessions.portal.userCode() },
            accessTokenProvider: { sessions.tronclass.accessToken() },
            cachedSessionIDProvider: { sessions.tronclass.xSessionID() },
            onSessionID: { sid in try? sessions.tronclass.saveXSessionID(sid) }
        )
        self.cjh52 = Cjh52Client(
            transport: client,
            tokenProvider: { sessions.cjh52.token() },
            onUnauthorized: { try? sessions.cjh52.clear() }
        )
        self.szty = SztyClient()
        let dir = cacheDirectoryURL ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!.appendingPathComponent("wanzai_http_cache", isDirectory: true)
        let cache = ResponseCache(directoryURL: dir)
        cache.bindEpoch(epoch)
        self.httpCache = cache
    }

    /// Restores paired token + cookie jar off the main thread without blocking first frame.
    func restorePairedSession() async -> SessionState {
        await Task.detached(priority: .userInitiated) { [sessions, client, epoch] in
            sessions.portal.ensureLoaded()
            let state = sessions.portal.state
            if state == .loggedIn {
                epoch.activate(nonSecretAccount: sessions.portal.userCode(), allowData: true)
                client.restoreCookieJar()
            }
            return state
        }.value
    }
}

/// Application-scoped composition root. Demo data stays purely in memory.
@MainActor
@Observable
final class AppGraph {
    let isDemo: Bool
    let rateLimiter = HzcuRateLimiter.shared
    let liveServices: LiveServices?

    var portalSessionState: SessionState = .loggedOut
    var theme: ThemeCustomization = ThemeCustomization(backgroundPresetID: .porcelain)
    var scheduleSlots: [ScheduleSlot] = DemoCampusData.schedule
    var courses: [CampusCourse] = DemoCampusData.courses
    var todoBoard: TodoBoard = DemoCampusData.todos
    var rollcalls: [RollcallItem] = DemoCampusData.rollcalls
    var broadcasts: [PortalBroadcastItem] = DemoCampusData.broadcasts
    var messages: [PortalMessageItem] = DemoCampusData.messages
    var news: [PortalNewsItem] = DemoCampusData.news
    var appGroups: [PortalAppGroup] = DemoCampusData.appGroups

    var selectedTab: MainTab = .home
    var path: [AppRoute] = []
    var searchPresented = false
    var settingsPresented = false
    var loginPresented = false
    var inFlightCount = 0
    var readMessageIDs: Set<String> = []
    var lastErrorMessage: String?

    private var fetchTasks: [String: Task<Void, Never>] = [:]

    init(isDemo: Bool = true, liveServices: LiveServices? = nil) {
        self.isDemo = isDemo
        self.liveServices = liveServices
    }

    static func demo() -> AppGraph {
        AppGraph(isDemo: true, liveServices: nil)
    }

    static func withLiveServices(store: any SecureStore = KeychainSecureStore()) -> AppGraph {
        AppGraph(isDemo: true, liveServices: LiveServices(store: store))
    }

    func restoreSessionInBackground() {
        guard let services = liveServices else { return }
        fetch(key: "session-restore") { [weak self] in
            let restored = await services.restorePairedSession()
            await MainActor.run {
                self?.portalSessionState = restored
            }
        }
    }

    func loginPortal(account: String, password: String) async throws -> HzcuCasLoginResult {
        let services = liveServices ?? LiveServices()
        let result = try await services.casService.login(account: account, password: password)
        services.epoch.activate(nonSecretAccount: result.userCode ?? account, allowData: true)
        services.client.restoreCookieJar()
        portalSessionState = .loggedIn
        lastErrorMessage = nil
        return result
    }

    func logoutPortal() {
        guard let services = liveServices else {
            portalSessionState = .loggedOut
            return
        }
        services.epoch.suspendOwner()
        try? services.sessions.clearAll()
        services.cookieJar.clear()
        services.httpCache.clearAll()
        portalSessionState = .loggedOut
    }

    var cacheSizeBytes: Int64 {
        liveServices?.httpCache.totalBytes() ?? 0
    }

    func clearHTTPCache() {
        liveServices?.httpCache.clearAll()
    }

    var pendingTodoCount: Int {
        todoBoard.groups.flatMap(\.items).filter { !$0.isCompleted }.count
    }

    var activeRollcallCount: Int {
        rollcalls.filter { !$0.expired && $0.myStatus != "已签到" }.count
    }

    var unreadCount: Int {
        let b = broadcasts.filter { $0.isUnread && !readMessageIDs.contains($0.id) }.count
        let m = messages.filter { $0.isUnread && !readMessageIDs.contains($0.id) }.count
        let n = news.filter { $0.isUnread && !readMessageIDs.contains($0.id) }.count
        return b + m + n
    }

    var ballObservation: HomeBallObservation {
        HomeBallObservation(
            reading: inFlightCount > 0,
            failed: lastErrorMessage != nil,
            unknown: scheduleSlots.isEmpty,
            waiting: activeRollcallCount > 0,
            updates: [Int64(scheduleSlots.count), Int64(pendingTodoCount), Int64(unreadCount)]
        )
    }

    var ballStatusSummary: String {
        if inFlightCount > 0 { return "正在同步校内数据（\(inFlightCount) 项进行中）" }
        if let err = lastErrorMessage { return "部分数据暂不可用：\(err)" }
        if activeRollcallCount > 0 { return "有 \(activeRollcallCount) 项课堂签到待处理" }
        let todayCount = todaySlots().count
        return "今日 \(todayCount) 节课 · 待办 \(pendingTodoCount) 项 · 未读 \(unreadCount) 条"
    }

    var effectiveTeachingWeek: (week: Int, isManual: Bool) {
        if let manual = theme.manualTeachingWeek, (1...25).contains(manual) {
            return (manual, true)
        }
        return (DemoCampusData.demoCurrentWeek, false)
    }

    /// Executes asynchronous work in application lifetime rather than a view task.
    func fetch(key: String = UUID().uuidString, operation: @escaping @Sendable () async -> Void) {
        fetchTasks[key]?.cancel()
        inFlightCount += 1
        fetchTasks[key] = Task { @MainActor [weak self] in
            await operation()
            guard let self else { return }
            self.inFlightCount = max(0, self.inFlightCount - 1)
            self.fetchTasks[key] = nil
        }
    }

    func todaySlots(on date: Date = Date()) -> [ScheduleSlot] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let weekday = calendar.component(.weekday, from: date)
        let isoDay = weekday == 1 ? 7 : weekday - 1
        let matching = scheduleSlots.filter { $0.dayOfWeek == isoDay }
        return matching.isEmpty ? scheduleSlots.filter { $0.dayOfWeek == 1 } : matching
    }

    func answerDemoRollcall(id: Int) {
        rollcalls = rollcalls.map { item in
            guard item.id == id else { return item }
            return RollcallItem(
                id: item.id,
                courseID: item.courseID,
                title: item.title,
                source: item.source,
                status: "已完成",
                expired: true,
                rollcallTime: item.rollcallTime,
                endTime: item.endTime,
                myStatus: "已签到"
            )
        }
    }

    func toggleTodoCompleted(id: String) {
        todoBoard = TodoBoard(groups: todoBoard.groups.map { group in
            TodoGroup(
                id: group.id,
                title: group.title,
                items: group.items.map { item in
                    guard item.id == id else { return item }
                    return TodoItem(
                        id: item.id,
                        source: item.source,
                        title: item.title,
                        subtitle: item.subtitle,
                        deadlineLabel: item.deadlineLabel,
                        isCompleted: !item.isCompleted,
                        isUrgent: item.isUrgent,
                        courseID: item.courseID
                    )
                }
            )
        })
    }

    func markNoticeRead(id: String) {
        readMessageIDs.insert(id)
    }

    func isUnread(id: String, original: Bool) -> Bool {
        original && !readMessageIDs.contains(id)
    }

    func searchCorpus() -> SearchCorpus {
        SearchCorpus(
            apps: appGroups.flatMap(\.apps),
            scheduleSlots: scheduleSlots,
            courses: courses,
            todoBoard: todoBoard,
            broadcasts: broadcasts,
            messages: messages,
            news: news
        )
    }

    func handleSearchAction(_ action: UnifiedSearchAction) {
        switch action {
        case let .openTab(index):
            if let tab = MainTab(rawValue: index) { selectedTab = tab }
        case let .openRoute(routeKey):
            openRouteKey(routeKey)
        case let .openCourse(courseID):
            path.append(.courseDetail(courseID))
        case let .openPortalApp(app):
            openRouteKey(app.routeKey ?? "")
        case .showInfo:
            break
        }
    }

    func openQuickAction(id: String) {
        switch id {
        case "timetable": selectedTab = .timetable
        case "messages": selectedTab = .notify
        case "appearance", "settings": settingsPresented = true
        case "jw": path.append(.jw)
        case "todo": path.append(.todoBoard)
        case "rollcall": path.append(.rollcall)
        case "courses": path.append(.tronHome)
        default: selectedTab = .apps
        }
    }

    func openRouteKey(_ key: String) {
        switch key {
        case "timetable": selectedTab = .timetable
        case "messages", "notify": selectedTab = .notify
        case "appearance", "settings": settingsPresented = true
        case "todo", "todos", "todoBoard": path.append(.todoBoard)
        case "rollcall": path.append(.rollcall)
        case "jw": path.append(.jw)
        case "tronclass", "tronHome": path.append(.tronHome)
        case "szty": path.append(.szty)
        case "zy": path.append(.zy)
        case "cjhHome": path.append(.cjhHome)
        case "zhgy": path.append(.zhgy)
        case "about": path.append(.about)
        case "accounts": path.append(.accounts)
        default: break
        }
    }
}
