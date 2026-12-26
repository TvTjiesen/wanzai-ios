import Foundation
import Security

public protocol SecureStore: Sendable {
    func read(_ key: String) throws -> String?
    func write(_ key: String, value: String?) throws
    func delete(_ key: String) throws
    func writeAtomically(_ changes: [String: String?]) throws
}

public final class InMemorySecureStore: SecureStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String] = [:]

    public init() {}

    public func read(_ key: String) throws -> String? {
        lock.lock(); defer { lock.unlock() }
        return values[key]
    }

    public func write(_ key: String, value: String?) throws {
        try writeAtomically([key: value])
    }

    public func delete(_ key: String) throws {
        try writeAtomically([key: nil])
    }

    public func writeAtomically(_ changes: [String: String?]) throws {
        lock.lock(); defer { lock.unlock() }
        for (key, value) in changes {
            if let value { values[key] = value } else { values.removeValue(forKey: key) }
        }
    }
}

public final class KeychainSecureStore: SecureStore, @unchecked Sendable {
    public let service: String
    private let lock = NSRecursiveLock()

    public init(service: String = "io.github.tvtjiesen.wanzai.secure") {
        self.service = service
    }

    public func read(_ key: String) throws -> String? {
        lock.lock(); defer { lock.unlock() }
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let string = String(data: data, encoding: .utf8) else { throw failure(status) }
        return string
    }

    public func write(_ key: String, value: String?) throws {
        try writeAtomically([key: value])
    }

    public func delete(_ key: String) throws {
        try writeAtomically([key: nil])
    }

    public func writeAtomically(_ changes: [String: String?]) throws {
        lock.lock(); defer { lock.unlock() }
        var previous: [String: String?] = [:]
        for key in changes.keys { previous.updateValue(try read(key), forKey: key) }
        do {
            for (key, value) in changes {
                if let value { try set(key, value: value) } else { try deleteOne(key) }
            }
        } catch {
            for (key, value) in previous {
                do {
                    if let value { try set(key, value: value) } else { try deleteOne(key) }
                } catch { /* Preserve the original operation error; never expose values. */ }
            }
            throw error
        }
    }

    private func set(_ key: String, value: String) throws {
        let query = baseQuery(key)
        let attrs: [String: Any] = [
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attrs as CFDictionary)
        if status == errSecSuccess { return }
        guard status == errSecItemNotFound else { throw failure(status) }
        var insertion = query
        insertion[kSecValueData as String] = Data(value.utf8)
        insertion[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(insertion as CFDictionary, nil)
        guard addStatus == errSecSuccess else { throw failure(addStatus) }
    }

    private func deleteOne(_ key: String) throws {
        let status = SecItemDelete(baseQuery(key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw failure(status) }
    }

    private func baseQuery(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    private func failure(_ status: OSStatus) -> HzcuError {
        .storage(op: "Keychain", code: String(status))
    }
}
