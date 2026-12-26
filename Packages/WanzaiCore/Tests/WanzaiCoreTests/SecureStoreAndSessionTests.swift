import XCTest
@testable import WanzaiCore

private final class SessionNotifications: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [(SessionState, Int64)] = []

    var states: [SessionState] {
        lock.lock(); defer { lock.unlock() }
        return values.map(\.0)
    }

    var revisions: [Int64] {
        lock.lock(); defer { lock.unlock() }
        return values.map(\.1)
    }

    func append(state: SessionState, revision: Int64) {
        lock.lock(); values.append((state, revision)); lock.unlock()
    }
}

final class SecureStoreAndSessionTests: XCTestCase {
    func testInMemorySecureStoreWritesUpdatesAndDeletesAtomically() throws {
        let store = InMemorySecureStore()
        try store.write("first", value: "one")
        try store.write("second", value: "two")
        try store.writeAtomically(["first": "updated", "second": nil, "third": "three"])

        XCTAssertEqual(try store.read("first"), "updated")
        XCTAssertNil(try store.read("second"))
        XCTAssertEqual(try store.read("third"), "three")
        try store.delete("first")
        XCTAssertNil(try store.read("first"))
    }

    func testPortalSessionPersistsCredentialsAndNotifiesRevision() throws {
        let store = InMemorySecureStore()
        let session = PortalSession(store: store)
        let notifications = SessionNotifications()
        let listener = session.addListener { state, revision in
            notifications.append(state: state, revision: revision)
        }

        XCTAssertEqual(session.state, .loggedOut)
        try session.savePortalSession(accessToken: "opaque-token", userCode: "demo", portalCookiesJSON: #"{"portal.example.edu.cn":{"sid":"opaque"}}"#)
        XCTAssertEqual(session.state, .loggedIn)
        XCTAssertEqual(session.accessToken(), "opaque-token")
        XCTAssertEqual(session.userCode(), "demo")
        XCTAssertEqual(session.portalCookiesJSON(), #"{"portal.example.edu.cn":{"sid":"opaque"}}"#)
        XCTAssertEqual(session.revision, 1)
        XCTAssertEqual(notifications.revisions, [0, 1])
        XCTAssertEqual(notifications.states, [.unknown, .loggedIn])

        session.removeListener(listener)
    }

    func testPortalSessionRejectsEmptyTokenWithoutChangingStoredState() throws {
        let store = InMemorySecureStore()
        let session = PortalSession(store: store)
        XCTAssertThrowsError(try session.saveAccessToken("", userCode: nil)) { error in
            XCTAssertEqual(error as? SessionError, .emptyToken)
        }
        XCTAssertNil(try store.read(PortalSession.accessTokenKey))
        XCTAssertEqual(session.revision, 0)
    }

    func testClearAllRemovesEverySessionAndReportsLoggedOut() throws {
        let store = InMemorySecureStore()
        let transaction = SessionTransaction(store: store)
        try transaction.portal.saveAccessToken("portal-token", userCode: "demo")
        try transaction.tronclass.saveTokens(access: "access", refresh: "refresh")
        try transaction.cjh52.saveToken("class-token")
        try transaction.jw.saveCredentials(account: "demo", password: "local-test-value", explicitOptIn: true)
        try transaction.szty.save(token: "schedule-token", userID: "demo")
        try transaction.zhgy.save(code: "code")

        try transaction.clearAll()
        XCTAssertEqual(transaction.portal.state, .loggedOut)
        XCTAssertEqual(transaction.tronclass.state, .loggedOut)
        XCTAssertEqual(transaction.cjh52.state, .loggedOut)
        XCTAssertEqual(transaction.jw.state, .loggedOut)
        XCTAssertEqual(transaction.szty.state, .loggedOut)
        XCTAssertEqual(transaction.zhgy.state, .loggedOut)
        for key in transaction.portal.keys + transaction.tronclass.keys + transaction.cjh52.keys + transaction.jw.keys + transaction.szty.keys + transaction.zhgy.keys {
            XCTAssertNil(try store.read(key), "Expected cleared key: \(key)")
        }
    }

    func testJwSessionRequiresExplicitOptIn() throws {
        let store = InMemorySecureStore()
        let session = JwSession(store: store)
        XCTAssertThrowsError(try session.saveCredentials(account: "demo", password: "local-test-value", explicitOptIn: false)) { error in
            XCTAssertEqual(error as? SessionError, .optInRequired)
        }
        XCTAssertNil(session.account())
        XCTAssertNil(session.password())
    }
}
