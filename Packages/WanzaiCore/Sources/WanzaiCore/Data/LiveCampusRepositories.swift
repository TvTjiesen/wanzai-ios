import Foundation

/// Thread-safe live portal state. Network work is always performed outside the lock.
public final class PortalCampusRepository: @unchecked Sendable {
    private let api: PortalApi
    private let cache: ResponseCache?
    private let epoch: AccountEpoch?
    private let clockMillis: @Sendable () -> Int64
    private let lock = NSLock()
    private var catalog: ListState<PortalAppGroup> = .firstLoad
    private var broadcasts: ListState<PortalBroadcastItem> = .firstLoad
    private var messages: ListState<PortalMessageItem> = .firstLoad
    private var news: ListState<PortalNewsItem> = .firstLoad
    private var unread: Int?

    public init(api: PortalApi, cache: ResponseCache? = nil, epoch: AccountEpoch? = nil, clockMillis: @escaping @Sendable () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }) {
        self.api = api; self.cache = cache; self.epoch = epoch; self.clockMillis = clockMillis
        cache?.bindEpoch(epoch)
        epoch?.registerReset { [weak self] in self?.reset() }
    }
    private func reset() { lock.lock(); catalog = .firstLoad; broadcasts = .firstLoad; messages = .firstLoad; news = .firstLoad; unread = nil; lock.unlock() }
    private func withLock(_ action: () -> Void) { lock.lock(); defer { lock.unlock() }; action() }
    public var catalogState: ListState<PortalAppGroup> { lock.lock(); defer { lock.unlock() }; return catalog }
    public var broadcastsState: ListState<PortalBroadcastItem> { lock.lock(); defer { lock.unlock() }; return broadcasts }
    public var messagesState: ListState<PortalMessageItem> { lock.lock(); defer { lock.unlock() }; return messages }
    public var newsState: ListState<PortalNewsItem> { lock.lock(); defer { lock.unlock() }; return news }
    public var unreadCount: Int? { lock.lock(); defer { lock.unlock() }; return unread }
    private func token() -> Int64? { epoch?.token() }
    private func publish(_ token: Int64?, _ action: () -> Void) {
        if let epoch { guard let token else { return }; _ = epoch.publish(token, action) } else { action() }
    }
    private func failure(_ error: Error) -> (String, Bool) {
        guard let hzcuError = error as? HzcuError else { return ("请求失败", false) }
        return (hzcuError.userText, hzcuError.isAuthFailure)
    }
    private func failed<T: Sendable>(_ previous: ListState<T>, _ error: Error) -> ListState<T> {
        let (message, expired) = failure(error)
        return expired ? .sessionExpired : retainCachedOnFailure(previous: previous, error: message, nowMillis: clockMillis())
    }
    private func state<T: Sendable>(_ items: [T], _ previous: ListState<T>, returned: Int? = nil, pageSize: Int? = nil) -> ListState<T> {
        let more = returned.flatMap { count in pageSize.map { PortalParsers.hasMoreByReturnedCount(returned: count, pageSize: $0) } } ?? false
        return items.isEmpty ? .empty(ListMeta(updatedAtMillis: clockMillis(), hasMore: more)) : .content(items, ListMeta(updatedAtMillis: clockMillis(), hasMore: more))
    }
    public func refreshCatalog() async {
        let t = token(), previous = catalogState
        do { let value = try await api.fetchCatalog(); let next = state(PortalParsers.parseCatalog(value), previous); publish(t) { withLock { catalog = next } } }
        catch { let next = failed(previous, error); publish(t) { withLock { catalog = next } } }
    }
    public func refreshBroadcasts() async {
        let t = token(), previous = broadcastsState
        do { let value = try await api.fetchBroadcasts(); let next = state(PortalParsers.parseBroadcasts(value), previous); publish(t) { withLock { broadcasts = next } } }
        catch { let next = failed(previous, error); publish(t) { withLock { broadcasts = next } } }
    }
    public func refreshMessages(group: String, page: Int = 1, pageSize: Int = 10) async {
        let t = token(), previous = messagesState
        do { let value = try await api.fetchMessages(group: group, page: page, pageSize: pageSize); let parsed = PortalParsers.parseMessageRows(value)
            let combined = page > 1 ? previous.items + parsed : parsed, next = state(combined, previous, returned: parsed.count, pageSize: pageSize)
            publish(t) { withLock { messages = next } }
        } catch { let next = failed(previous, error); publish(t) { withLock { messages = next } } }
    }
    public func refreshNews(cataID: Int, page: Int = 1, pageSize: Int = 8) async {
        let t = token(), previous = newsState
        do { let value = try await api.fetchNewsList(cataID: cataID, page: page, pageSize: pageSize); let parsed = PortalParsers.parseNewsList(value)
            let combined = page > 1 ? previous.items + parsed : parsed, next = state(combined, previous, returned: parsed.count, pageSize: pageSize)
            publish(t) { withLock { news = next } }
        } catch { let next = failed(previous, error); publish(t) { withLock { news = next } } }
    }
    public func refreshUnreadCount() async {
        let t = token()
        do { let value = try await api.fetchUnreadCount(); let count = PortalParsers.parseUnreadCount(value); publish(t) { withLock { unread = count } } }
        catch { }
    }
    public func markMessageRead(id: String) async throws -> Bool { try await api.markMessageRead(id: id) }
}

/// Thread-safe learning-platform repository bound to the current account epoch.
public final class TronCampusRepository: @unchecked Sendable {
    private let client: TronclassClient
    private let epoch: AccountEpoch?
    private let clockMillis: @Sendable () -> Int64
    private let lock = NSLock()
    private var courses: ListState<CampusCourse> = .firstLoad
    private var todos: ListState<TodoItem> = .firstLoad
    private var rollcalls: ListState<RollcallItem> = .firstLoad
    public init(client: TronclassClient, epoch: AccountEpoch? = nil, clockMillis: @escaping @Sendable () -> Int64 = { Int64(Date().timeIntervalSince1970 * 1000) }) {
        self.client = client; self.epoch = epoch; self.clockMillis = clockMillis
        epoch?.registerReset { [weak self] in self?.reset() }
    }
    private func reset() { lock.lock(); courses = .firstLoad; todos = .firstLoad; rollcalls = .firstLoad; lock.unlock() }
    private func withLock(_ action: () -> Void) { lock.lock(); defer { lock.unlock() }; action() }
    public var coursesState: ListState<CampusCourse> { lock.lock(); defer { lock.unlock() }; return courses }
    public var todosState: ListState<TodoItem> { lock.lock(); defer { lock.unlock() }; return todos }
    public var rollcallsState: ListState<RollcallItem> { lock.lock(); defer { lock.unlock() }; return rollcalls }
    private func token() -> Int64? { epoch?.token() }
    private func publish(_ t: Int64?, _ action: () -> Void) { if let epoch { guard let t else { return }; _ = epoch.publish(t, action) } else { action() } }
    private func makeState<T: Sendable>(_ items: [T]) -> ListState<T> { items.isEmpty ? .empty(ListMeta(updatedAtMillis: clockMillis())) : .content(items, ListMeta(updatedAtMillis: clockMillis())) }
    private func retained<T: Sendable>(_ previous: ListState<T>, _ error: Error) -> ListState<T> {
        if (error as? HzcuError)?.isAuthFailure == true { return .sessionExpired }
        let message = (error as? HzcuError)?.userText ?? "请求失败"
        return retainCachedOnFailure(previous: previous, error: message, nowMillis: clockMillis())
    }
    public func refreshCourses() async {
        let t = token(), old = coursesState
        do { let value = try await client.myCourses(); let next = makeState(TronParsers.parseCourses(value)); publish(t) { withLock { courses = next } } }
        catch { let next = retained(old, error); publish(t) { withLock { courses = next } } }
    }
    public func refreshTodos() async {
        let t = token(), old = todosState
        do { let value = try await client.todos(); let next = makeState(TronParsers.parseTodos(value)); publish(t) { withLock { todos = next } } }
        catch { let next = retained(old, error); publish(t) { withLock { todos = next } } }
    }
    public func refreshRollcalls() async {
        let t = token(), old = rollcallsState
        do { let value = try await client.rollcalls(); let next = makeState(TronParsers.parseRollcalls(value)); publish(t) { withLock { rollcalls = next } } }
        catch { let next = retained(old, error); publish(t) { withLock { rollcalls = next } } }
    }
    public func refreshHome() async {
        let t = token(), oldCourses = coursesState, oldTodos = todosState
        async let courseResult: Result<JSONValue, Error> = capture { try await client.myCourses() }
        async let todoResult: Result<JSONValue, Error> = capture { try await client.todos() }
        let (course, todo) = await (courseResult, todoResult)
        publish(t) {
            withLock {
                switch course { case .success(let root): courses = makeState(TronParsers.parseCourses(root)); case .failure(let error): courses = retained(oldCourses, error) }
                switch todo { case .success(let root): todos = makeState(TronParsers.parseTodos(root)); case .failure(let error): todos = retained(oldTodos, error) }
            }
        }
    }
    private func capture<T: Sendable>(_ operation: @Sendable () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await operation()) } catch { return .failure(error) }
    }
}

public enum TodoBoardAggregator: Sendable {
    public static func build(portalItems: [TodoItem], portalError: String?, tronItems: [TodoItem], tronError: String?) -> TodoBoard {
        func unique(_ items: [TodoItem], source: TodoSource) -> [TodoItem] {
            var seen = Set<String>()
            return items.filter { $0.source == source && seen.insert($0.id).inserted }
        }
        let portal = unique(portalItems, source: .portal), tron = unique(tronItems, source: .tronclass)
        var groups: [TodoGroup] = []
        if !tron.isEmpty { groups.append(TodoGroup(id: "tronclass", title: "学在城院作业", items: tron)) }
        else if let tronError { groups.append(TodoGroup(id: "tronclass-unavailable", title: "学在城院（暂不可用：\(tronError)）", items: [])) }
        if !portal.isEmpty { groups.append(TodoGroup(id: "portal", title: "门户待办", items: portal)) }
        else if let portalError { groups.append(TodoGroup(id: "portal-unavailable", title: "门户待办（暂不可用：\(portalError)）", items: [])) }
        return TodoBoard(groups: groups)
    }
}
