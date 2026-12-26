import Foundation

public enum SessionState: String, Sendable, Equatable {
    case unknown
    case loggedOut
    case loggedIn
}

public protocol PortalCredentials: Sendable {
    func accessToken() -> String?
    func portalCookiesJSON() -> String?
    func userCode() -> String?
    func saveAccessToken(_ token: String, userCode: String?) throws
    func savePortalCookies(_ cookies: String) throws
    func savePortalSession(accessToken: String, userCode: String?, portalCookiesJSON: String) throws
}

/// Shared locked persistence/state machinery. Listener closures are always invoked after unlock.
open class StoredSession: @unchecked Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let store: any SecureStore
    fileprivate let lock = NSRecursiveLock()
    private var loaded = false
    fileprivate var currentState: SessionState = .unknown
    fileprivate var replacementRevision: Int64 = 0
    fileprivate var listeners: [UUID: @Sendable (SessionState, Int64) -> Void] = [:]

    public init(store: any SecureStore) { self.store = store }
    open var keys: [String] { [] }
    open func inferState() throws -> SessionState { .unknown }

    public final var description: String { "StoredSession(state: \(state.rawValue), revision: \(revision))" }
    public final var debugDescription: String { description }

    public final var state: SessionState {
        ensureLoaded()
        lock.lock(); defer { lock.unlock() }
        return currentState
    }

    public final var revision: Int64 {
        lock.lock(); defer { lock.unlock() }
        return replacementRevision
    }

    public final func ensureLoaded() {
        lock.lock()
        guard !loaded else { lock.unlock(); return }
        loaded = true
        let inferred = (try? inferState()) ?? .unknown
        currentState = inferred
        lock.unlock()
    }

    public final func persist(_ changes: [String: String?]) throws {
        lock.lock()
        do { try store.writeAtomically(changes) }
        catch { lock.unlock(); throw error }
        loaded = true
        currentState = (try? inferState()) ?? .unknown
        replacementRevision &+= 1
        let state = currentState, revision = replacementRevision, callbacks = Array(listeners.values)
        lock.unlock()
        callbacks.forEach { $0(state, revision) }
    }

    public final func clear() throws {
        lock.lock()
        do { try store.writeAtomically(Dictionary(uniqueKeysWithValues: keys.map { ($0, nil as String?) })) }
        catch { lock.unlock(); throw error }
        resetMemoryLocked()
        let state = currentState, revision = replacementRevision, callbacks = Array(listeners.values)
        lock.unlock()
        callbacks.forEach { $0(state, revision) }
    }

    public final func addListener(_ listener: @escaping @Sendable (SessionState, Int64) -> Void) -> UUID {
        let id = UUID()
        lock.lock(); listeners[id] = listener
        let state = currentState, revision = replacementRevision
        lock.unlock()
        listener(state, revision)
        return id
    }

    public final func removeListener(_ id: UUID) {
        lock.lock(); listeners.removeValue(forKey: id); lock.unlock()
    }

    fileprivate final func resetMemory() {
        lock.lock(); resetMemoryLocked()
        let state = currentState, revision = replacementRevision, callbacks = Array(listeners.values)
        lock.unlock()
        callbacks.forEach { $0(state, revision) }
    }

    fileprivate final func resetMemoryLocked() {
        loaded = true; currentState = .loggedOut; replacementRevision &+= 1
    }
}

public final class PortalSession: StoredSession, PortalCredentials, @unchecked Sendable {
    public static let accessTokenKey = "hzcu_access_token"
    public static let userCodeKey = "hzcu_user_code"
    public static let tokenSavedAtKey = "hzcu_token_saved_at"
    public static let portalCookiesKey = "hzcu_portal_cookies"
    public override var keys: [String] { [Self.accessTokenKey, Self.userCodeKey, Self.tokenSavedAtKey, Self.portalCookiesKey] }

    public func accessToken() -> String? { try? store.read(Self.accessTokenKey) }
    public func userCode() -> String? { try? store.read(Self.userCodeKey) }
    public func portalCookiesJSON() -> String? { try? store.read(Self.portalCookiesKey) }

    public func saveAccessToken(_ token: String, userCode: String?) throws {
        guard !token.isEmpty else { throw SessionError.emptyToken }
        try persist([Self.accessTokenKey: token, Self.userCodeKey: userCode,
                     Self.tokenSavedAtKey: Self.timestamp()])
    }

    public func savePortalCookies(_ cookies: String) throws { try persist([Self.portalCookiesKey: cookies]) }

    public func savePortalSession(accessToken: String, userCode: String?, portalCookiesJSON: String) throws {
        guard !accessToken.isEmpty else { throw SessionError.emptyToken }
        try persist([Self.accessTokenKey: accessToken, Self.userCodeKey: userCode,
                     Self.tokenSavedAtKey: Self.timestamp(), Self.portalCookiesKey: portalCookiesJSON])
    }

    public func save(accessToken: String, userCode: String?, portalCookiesJSON: String) throws {
        try savePortalSession(accessToken: accessToken, userCode: userCode, portalCookiesJSON: portalCookiesJSON)
    }

    public override func inferState() throws -> SessionState {
        guard let token = try store.read(Self.accessTokenKey), !token.isEmpty else { return .loggedOut }
        return .loggedIn
    }
}

public final class TronclassSession: StoredSession, @unchecked Sendable {
    public static let accessKey = "tron_access_token", refreshKey = "tron_refresh_token"
    public static let xSessionKey = "tron_x_session_id", deviceKey = "tron_device_id"
    public override var keys: [String] { [Self.accessKey, Self.refreshKey, Self.xSessionKey, Self.deviceKey] }
    public func accessToken() -> String? { try? store.read(Self.accessKey) }
    public func refreshToken() -> String? { try? store.read(Self.refreshKey) }
    public func xSessionID() -> String? { try? store.read(Self.xSessionKey) }
    public func saveTokens(access: String, refresh: String) throws { try persist([Self.accessKey: access, Self.refreshKey: refresh]) }
    public func saveXSessionID(_ value: String) throws { try persist([Self.xSessionKey: value]) }
    public func deviceID() throws -> String {
        lock.lock(); defer { lock.unlock() }
        if let existing = try store.read(Self.deviceKey), !existing.isEmpty { return existing }
        let generated = UUID().uuidString
        try store.write(Self.deviceKey, value: generated)
        return generated
    }
    public override func inferState() throws -> SessionState {
        guard let token = try store.read(Self.accessKey), !token.isEmpty else { return .loggedOut }
        return .loggedIn
    }
}

public final class Cjh52Session: StoredSession, @unchecked Sendable {
    public static let tokenKey = "cjh52_token", savedAtKey = "cjh52_saved_at"
    public override var keys: [String] { [Self.tokenKey, Self.savedAtKey] }
    public func token() -> String? { try? store.read(Self.tokenKey) }
    public func saveToken(_ token: String) throws { try persist([Self.tokenKey: token, Self.savedAtKey: Self.timestamp()]) }
    public override func inferState() throws -> SessionState {
        guard let token = try store.read(Self.tokenKey), !token.isEmpty else { return .loggedOut }
        return .loggedIn
    }
}

public final class JwSession: StoredSession, @unchecked Sendable {
    public static let accountKey = "jw_account", passwordKey = "jw_password", savedAtKey = "jw_saved_at"
    public override var keys: [String] { [Self.accountKey, Self.passwordKey, Self.savedAtKey] }
    public func account() -> String? { try? store.read(Self.accountKey) }
    public func password() -> String? { try? store.read(Self.passwordKey) }
    /// Saving is explicit; this session never opts into password persistence implicitly.
    public func saveCredentials(account: String, password: String, explicitOptIn: Bool) throws {
        guard explicitOptIn else { throw SessionError.optInRequired }
        try persist([Self.accountKey: account, Self.passwordKey: password, Self.savedAtKey: Self.timestamp()])
    }
    public override func inferState() throws -> SessionState {
        guard let account = try store.read(Self.accountKey), !account.isEmpty,
              try store.read(Self.passwordKey) != nil else { return .loggedOut }
        return .loggedIn
    }
}

public final class SztySession: StoredSession, @unchecked Sendable {
    public static let tokenKey = "szty_token", userIDKey = "szty_user_id", savedAtKey = "szty_saved_at"
    public override var keys: [String] { [Self.tokenKey, Self.userIDKey, Self.savedAtKey] }
    public func token() -> String? { try? store.read(Self.tokenKey) }
    public func userID() -> String? { try? store.read(Self.userIDKey) }
    public func save(token: String, userID: String) throws { try persist([Self.tokenKey: token, Self.userIDKey: userID, Self.savedAtKey: Self.timestamp()]) }
    public override func inferState() throws -> SessionState {
        guard let token = try store.read(Self.tokenKey), !token.isEmpty else { return .loggedOut }
        return .loggedIn
    }
}

public final class ZhgySession: StoredSession, @unchecked Sendable {
    public static let codeKey = "zhgy_code", savedAtKey = "zhgy_saved_at"
    public override var keys: [String] { [Self.codeKey, Self.savedAtKey] }
    public func code() -> String? { try? store.read(Self.codeKey) }
    public func save(code: String) throws { try persist([Self.codeKey: code, Self.savedAtKey: Self.timestamp()]) }
    public override func inferState() throws -> SessionState {
        guard let code = try store.read(Self.codeKey), !code.isEmpty else { return .loggedOut }
        return .loggedIn
    }
}

public enum SessionError: Error, Sendable, Equatable { case emptyToken, optInRequired }

extension StoredSession {
    fileprivate static func timestamp() -> String { String(Int64(Date().timeIntervalSince1970 * 1_000)) }
}

/// Coordinates the complete session set; storage deletion is a single atomic operation.
public final class SessionTransaction: Sendable {
    public let portal: PortalSession
    public let tronclass: TronclassSession
    public let cjh52: Cjh52Session
    public let jw: JwSession
    public let szty: SztySession
    public let zhgy: ZhgySession
    private let store: any SecureStore
    private let lock = NSLock()

    public init(store: any SecureStore, portal: PortalSession, tronclass: TronclassSession,
                cjh52: Cjh52Session, jw: JwSession, szty: SztySession, zhgy: ZhgySession) {
        self.store = store; self.portal = portal; self.tronclass = tronclass
        self.cjh52 = cjh52; self.jw = jw; self.szty = szty; self.zhgy = zhgy
    }

    public convenience init(store: any SecureStore) {
        self.init(store: store, portal: PortalSession(store: store), tronclass: TronclassSession(store: store),
                  cjh52: Cjh52Session(store: store), jw: JwSession(store: store),
                  szty: SztySession(store: store), zhgy: ZhgySession(store: store))
    }

    public func clearAll() throws {
        lock.lock()
        let sessions: [StoredSession] = [portal, tronclass, cjh52, jw, szty, zhgy]
        for session in sessions { session.lock.lock() }
        let allKeys = Array(Set(sessions.flatMap(\.keys)))
        do {
            try store.writeAtomically(Dictionary(uniqueKeysWithValues: allKeys.map { ($0, nil as String?) }))
        } catch {
            sessions.reversed().forEach { $0.lock.unlock() }
            lock.unlock()
            throw error
        }
        for session in sessions { session.resetMemoryLocked() }
        let notifications = sessions.map { $0.notificationSnapshot() }
        sessions.reversed().forEach { $0.lock.unlock() }
        lock.unlock()
        notifications.forEach { $0() }
    }
}

extension StoredSession {
    fileprivate func notificationSnapshot() -> @Sendable () -> Void {
        let state = currentState
        let revision = replacementRevision
        let callbacks = Array(listeners.values)
        return { callbacks.forEach { $0(state, revision) } }
    }

}
