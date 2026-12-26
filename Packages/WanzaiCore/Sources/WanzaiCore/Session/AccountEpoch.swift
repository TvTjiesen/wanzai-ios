import CryptoKit
import Foundation

/// Synchronizes account ownership, request epochs, and guarded UI/data publication.
public final class AccountEpoch: @unchecked Sendable {
    private let lock = NSLock()
    private var generation: Int64 = 0
    private var owner: String?
    private var accepting = true
    private var dataAllowed = true
    private var resets: [@Sendable () -> Void] = []

    public init() {}

    public func identity() -> RequestIdentity? {
        lock.lock(); defer { lock.unlock() }
        guard accepting, let owner else { return nil }
        return RequestIdentity(ownerDigest: owner, generation: generation)
    }

    public func token() -> Int64 {
        lock.lock(); defer { lock.unlock() }
        return generation
    }

    public func isCurrent(_ token: Int64) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return accepting && generation == token
    }

    public func isDataCurrent(_ token: Int64) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return accepting && dataAllowed && generation == token
    }

    @discardableResult
    /// The action runs while locked to make validation and publication atomic. Do not
    /// call back into this instance from the action; NSLock is intentionally nonrecursive.
    public func publish(_ token: Int64, _ action: () -> Void) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard accepting, generation == token else { return false }
        action()
        return true
    }

    @discardableResult
    /// The action runs while locked; it must not re-enter this instance.
    public func publishData(_ token: Int64, _ action: () -> Void) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard accepting, dataAllowed, generation == token else { return false }
        action()
        return true
    }

    @discardableResult
    public func allowData(_ token: Int64) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard accepting, generation == token else { return false }
        dataAllowed = true
        return true
    }

    public func registerReset(_ callback: @escaping @Sendable () -> Void) {
        lock.lock(); resets.append(callback); lock.unlock()
    }

    public func suspendOwner() {
        lock.lock()
        accepting = false; dataAllowed = false; generation &+= 1
        let callbacks = resets
        lock.unlock()
        callbacks.forEach { $0() }
    }

    public func invalidateCurrent() {
        lock.lock()
        generation &+= 1
        let callbacks = resets
        lock.unlock()
        callbacks.forEach { $0() }
    }

    public func activate(nonSecretAccount: String?, allowData: Bool = true) {
        let digest = nonSecretAccount.map { SHA256.hash(data: Data($0.utf8)).map { String(format: "%02x", $0) }.joined() }
        lock.lock()
        if owner != digest || !accepting {
            generation &+= 1
            let callbacks = resets
            owner = digest; accepting = true; dataAllowed = allowData
            lock.unlock()
            callbacks.forEach { $0() }
        } else {
            dataAllowed = allowData
            lock.unlock()
        }
    }
}
