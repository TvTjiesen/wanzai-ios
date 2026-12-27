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
    let portalRepo: PortalCampusRepository
    let tronRepo: TronCampusRepository

    init(
        store: any SecureStore = KeychainSecureStore(),
        cacheDirectoryURL: URL? = nil,
        rateLimiter: HzcuRateLimiter = .shared,
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        tronTransport: any TronHTTPTransport = URLSessionTronHTTPTransport()
    ) {
        self.store = store
        let epoch = AccountEpoch()
        self.epoch = epoch
        let sessions = SessionTransaction(store: store)
        self.sessions = sessions
        let jar = HzcuCookieJar()
        self.cookieJar = jar
        let client = HzcuClient(
            cookieJar: jar,
            rateLimiter: rateLimiter,
            credentials: sessions.portal,
            transport: transport,
            epoch: epoch
        )
        self.client = client
        let cas = HzcuCasService(client: client)
        self.casService = cas
        client.setRenewSession { _ in
            (try? await cas.renewWithExistingSession()) ?? false
        }
        let portalAPI = PortalApi(client: client)
        self.portalAPI = portalAPI
        let tronclass = TronclassClient(
            transport: tronTransport,
            rateLimiter: rateLimiter,
            accountProvider: { sessions.portal.userCode() },
            accessTokenProvider: { sessions.tronclass.accessToken() },
            cachedSessionIDProvider: { sessions.tronclass.xSessionID() },
            onSessionID: { sid in try? sessions.tronclass.saveXSessionID(sid) }
        )
        self.tronclass = tronclass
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
        self.portalRepo = PortalCampusRepository(api: portalAPI, cache: cache, epoch: epoch)
        self.tronRepo = TronCampusRepository(client: tronclass, epoch: epoch)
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
    var isDemo: Bool
    let rateLimiter = HzcuRateLimiter.shared
    let liveServices: LiveServices?
    let themeStore: ThemePreferencesStore
    let reminderService = LocalReminderService()
    let liveActivityService = LiveActivityService()

    var portalSessionState: SessionState = .loggedOut
    var theme: ThemeCustomization {
        didSet {
            themeStore.save(theme)
        }
    }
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
    var liveUnreadCount: Int?
    var lastScannedRollcallCode: String?
    var dataStatusBanner: String?
    var lastPlatformStatusMessage: String?
    var isLiveActivityRunning = false

    private var fetchTasks: [String: Task<Void, Never>] = [:]

    init(
        isDemo: Bool = true,
        liveServices: LiveServices? = nil,
        themeStore: ThemePreferencesStore = ThemePreferencesStore(defaults: InMemoryKeyValueDefaults())
    ) {
        self.isDemo = isDemo
        self.liveServices = liveServices
        self.themeStore = themeStore
        let loaded = themeStore.load()
        self.theme = loaded == ThemeCustomization() ? ThemeCustomization(backgroundPresetID: .porcelain) : loaded
    }

    static func demo() -> AppGraph {
        AppGraph(isDemo: true, liveServices: nil)
    }

    static func withLiveServices(store: any SecureStore = KeychainSecureStore()) -> AppGraph {
        AppGraph(isDemo: true, liveServices: LiveServices(store: store))
    }

    static func production() -> AppGraph {
        AppGraph(
            isDemo: true,
            liveServices: LiveServices(store: KeychainSecureStore()),
            themeStore: ThemePreferencesStore(userDefaults: .standard)
        )
    }

    func restoreSessionInBackground() {
        guard let services = liveServices else { return }
        fetch(key: "session-restore") { [weak self] in
            let restored = await services.restorePairedSession()
            await MainActor.run {
                guard let self else { return }
                self.portalSessionState = restored
                if restored == .loggedIn {
                    self.isDemo = false
                    self.fetch(key: "live-restore-refresh") { [weak self] in
                        await self?.refreshLiveCampusData()
                    }
                }
            }
        }
    }

    func loginPortal(account: String, password: String) async throws -> HzcuCasLoginResult {
        let services = liveServices ?? LiveServices()
        let result = try await services.casService.login(account: account, password: password)
        services.epoch.activate(nonSecretAccount: result.userCode ?? account, allowData: true)
        services.client.restoreCookieJar()
        portalSessionState = .loggedIn
        isDemo = false
        lastErrorMessage = nil
        dataStatusBanner = nil
        fetch(key: "live-initial-refresh") { [weak self] in
            await self?.refreshLiveCampusData()
        }
        return result
    }

    func logoutPortal() {
        if let services = liveServices {
            services.epoch.suspendOwner()
            try? services.sessions.clearAll()
            services.cookieJar.clear()
            services.httpCache.clearAll()
        }
        portalSessionState = .loggedOut
        isDemo = true
        scheduleSlots = DemoCampusData.schedule
        courses = DemoCampusData.courses
        todoBoard = DemoCampusData.todos
        rollcalls = DemoCampusData.rollcalls
        broadcasts = DemoCampusData.broadcasts
        messages = DemoCampusData.messages
        news = DemoCampusData.news
        appGroups = DemoCampusData.appGroups
        readMessageIDs = []
        liveUnreadCount = nil
        lastErrorMessage = nil
        lastScannedRollcallCode = nil
        dataStatusBanner = nil
    }

    func refreshIfLive() async {
        guard !isDemo else { return }
        await refreshLiveCampusData()
    }

    func refreshLiveCampusData() async {
        guard !isDemo, let services = liveServices else { return }
        inFlightCount += 1
        defer { inFlightCount = max(0, inFlightCount - 1) }

        await services.portalRepo.refreshCatalog()
        await services.portalRepo.refreshBroadcasts()
        await services.portalRepo.refreshUnreadCount()
        await services.tronRepo.refreshHome()
        await services.tronRepo.refreshRollcalls()

        var errors: [String] = []
        if case let .content(items, meta) = services.portalRepo.catalogState {
            appGroups = items
            if let err = meta.lastRefreshError { errors.append(err) }
        } else if case let .failed(err, _) = services.portalRepo.catalogState {
            errors.append(err)
        } else if case .sessionExpired = services.portalRepo.catalogState {
            errors.append("门户登录已失效")
        }

        if case let .content(items, meta) = services.portalRepo.broadcastsState {
            broadcasts = items
            if let err = meta.lastRefreshError { errors.append(err) }
        } else if case let .failed(err, _) = services.portalRepo.broadcastsState {
            errors.append(err)
        } else if case .sessionExpired = services.portalRepo.broadcastsState {
            errors.append("门户登录已失效")
        }

        if case let .content(items, meta) = services.tronRepo.coursesState {
            courses = items
            if let err = meta.lastRefreshError { errors.append(err) }
        } else if case let .failed(err, _) = services.tronRepo.coursesState {
            errors.append(err)
        } else if case .sessionExpired = services.tronRepo.coursesState {
            errors.append("学在城院登录已失效")
        }

        var tronError: String?
        let tronTodos: [TodoItem]
        switch services.tronRepo.todosState {
        case let .content(items, meta):
            tronTodos = items
            tronError = meta.lastRefreshError
            if let err = meta.lastRefreshError { errors.append(err) }
        case let .empty(meta):
            tronTodos = []
            tronError = meta.lastRefreshError
            if let err = meta.lastRefreshError { errors.append(err) }
        case let .failed(err, _):
            tronTodos = todoBoard.groups.flatMap(\.items).filter { $0.source == .tronclass }
            tronError = err
            errors.append(err)
        case .sessionExpired:
            tronTodos = todoBoard.groups.flatMap(\.items).filter { $0.source == .tronclass }
            tronError = "学在城院登录已失效"
            errors.append("学在城院登录已失效")
        case .firstLoad:
            tronTodos = []
        }

        todoBoard = TodoBoardAggregator.build(
            portalItems: todoBoard.groups.flatMap(\.items).filter { $0.source == .portal },
            portalError: nil,
            tronItems: tronTodos,
            tronError: tronError
        )

        switch services.tronRepo.rollcallsState {
        case let .content(items, meta):
            rollcalls = items
            if let err = meta.lastRefreshError { errors.append(err) }
        case .empty:
            rollcalls = []
        case let .failed(err, _):
            errors.append(err)
        case .sessionExpired:
            errors.append("学在城院登录已失效")
        case .firstLoad:
            break
        }

        liveUnreadCount = services.portalRepo.unreadCount
        lastErrorMessage = errors.first
        dataStatusBanner = errors.isEmpty ? nil : "部分来源已回退缓存：\(errors.first ?? "")"
    }

    @discardableResult
    func handleScannedQrPayload(_ raw: String) -> String? {
        guard QrPayloadParser.looksLikeRollcallCode(raw),
              let code = QrPayloadParser.extract(raw) else {
            return nil
        }
        lastScannedRollcallCode = code
        return code
    }

    func scheduleCourseReminders(leadMinutes: Int = 15) async {
        let granted = await reminderService.requestAuthorizationIfNeeded()
        guard granted else {
            lastPlatformStatusMessage = "未获得通知权限，请在系统设置中开启通知。"
            return
        }
        let plans = CourseReminderPlanner.buildPlans(
            slots: scheduleSlots,
            week: effectiveTeachingWeek.week,
            leadMinutes: leadMinutes
        )
        let count = await reminderService.schedule(plans: plans)
        lastPlatformStatusMessage = count > 0 ? "已安排 \(count) 条课前提醒（提前 \(leadMinutes) 分钟）。" : "本周暂无可调度的未来课程提醒。"
    }

    func startLiveActivityPreview() {
        guard let slot = todaySlots().first else {
            lastPlatformStatusMessage = "今日无课程，暂未启动灵动岛。"
            return
        }
        let started = liveActivityService.start(
            courseID: slot.courseID,
            termLabel: DemoCampusData.demoTermLabel,
            courseName: slot.courseName,
            room: slot.room,
            timeLabel: slot.timeLabel,
            sectionLabel: slot.sectionLabel,
            statusText: isDemo ? "演示预览" : "即将上课",
            progress: 0.25
        )
        isLiveActivityRunning = started
        lastPlatformStatusMessage = started ? "已启动灵动岛实时活动。" : "无法启动灵动岛（请确认系统已开启实时活动权限）。"
    }

    func stopLiveActivity() async {
        await liveActivityService.endAll()
        isLiveActivityRunning = false
        lastPlatformStatusMessage = "已结束灵动岛实时活动。"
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
        if !isDemo, let liveUnreadCount {
            return max(0, liveUnreadCount)
        }
        let b = broadcasts.filter { $0.isUnread && !readMessageIDs.contains($0.id) }.count
        let m = messages.filter { $0.isUnread && !readMessageIDs.contains($0.id) }.count
        let n = news.filter { $0.isUnread && !readMessageIDs.contains($0.id) }.count
        return b + m + n
    }

    func updateQuickActions(_ ids: [String]) {
        let normalized = Array(HomeQuickActionCatalog.normalize(ids).prefix(4))
        theme.homeQuickActions = normalized.isEmpty ? HomeQuickActionCatalog.defaults : normalized
    }

    func currentISOWeekday(on date: Date = Date()) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let weekday = calendar.component(.weekday, from: date)
        return weekday == 1 ? 7 : weekday - 1
    }

    func slots(forDay day: Int, inWeek week: Int) -> [ScheduleSlot] {
        scheduleSlots
            .filter { $0.dayOfWeek == day && ($0.weekStart...$0.weekEnd).contains(week) }
            .sorted {
                if $0.periodStart != $1.periodStart { return $0.periodStart < $1.periodStart }
                return $0.courseName < $1.courseName
            }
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
        case "appearance": path.append(.appearance)
        case "settings": selectedTab = .settings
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
        case "appearance": path.append(.appearance)
        case "settings": selectedTab = .settings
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
