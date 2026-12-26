import Foundation

/// Thread-safe, exact-host cookie storage. Diagnostic output never includes cookie values.
public final class HzcuCookieJar: @unchecked Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    private let lock = NSLock()
    private var buckets: [String: [String: String]] = [:]
    private var epoch: AccountEpoch?

    public init() {}

    /// Changing account epochs invalidates all cookies; nil is also an epoch state.
    public func bindEpoch(_ epoch: AccountEpoch?) {
        lock.lock()
        guard self.epoch !== epoch else {
            lock.unlock()
            return
        }
        buckets.removeAll(keepingCapacity: false)
        self.epoch = epoch
        lock.unlock()
        guard let epoch else { return }
        epoch.registerReset { [weak self, weak epoch] in
            guard let self, let epoch else { return }
            self.lock.lock()
            defer { self.lock.unlock() }
            if self.epoch === epoch { self.buckets.removeAll(keepingCapacity: false) }
        }
    }

    /// Parses Set-Cookie headers into the exact URL-host bucket.
    public func saveFromResponse(url: URL, setCookieHeaders: [String]) {
        guard let host = Self.host(url.host) else { return }
        lock.lock()
        defer { lock.unlock() }
        for header in setCookieHeaders {
            for field in Self.splitCombinedHeader(header) {
                let parts = field.split(separator: ";", omittingEmptySubsequences: false)
                guard let first = parts.first,
                      let equals = first.firstIndex(of: "=") else { continue }
                let name = String(first[..<equals]).trimmingCharacters(in: .whitespacesAndNewlines)
                let value = String(first[first.index(after: equals)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                guard Self.isSafeCookiePart(name), !name.contains("="),
                      value.isEmpty || Self.isSafeCookiePart(value) else { continue }
                let deletes = parts.dropFirst().contains { attribute in
                    let pair = attribute.trimmingCharacters(in: .whitespacesAndNewlines)
                    let fields = pair.split(separator: "=", maxSplits: 1).map(String.init)
                    return fields.first?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "max-age"
                        && fields.count > 1 && fields[1].trimmingCharacters(in: .whitespacesAndNewlines) == "0"
                }
                if value.isEmpty || deletes {
                    buckets[host]?.removeValue(forKey: name)
                } else {
                    buckets[host, default: [:]][name] = value
                }
            }
            if buckets[host]?.isEmpty == true { buckets.removeValue(forKey: host) }
        }
    }

    /// Accepts URLResponse-style headers, finding Set-Cookie case-insensitively.
    public func saveFromResponse(url: URL, headerFields: [AnyHashable: Any]) {
        let values = headerFields.compactMap { key, value -> String? in
            guard String(describing: key).caseInsensitiveCompare("Set-Cookie") == .orderedSame else { return nil }
            if let strings = value as? [String] { return strings.joined(separator: ",") }
            return value as? String ?? String(describing: value)
        }
        saveFromResponse(url: url, setCookieHeaders: values)
    }

    public func cookieHeader(for url: URL) -> String? {
        guard let host = Self.host(url.host) else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard let values = buckets[host], !values.isEmpty else { return nil }
        return values.keys.sorted().compactMap { name in
            values[name].map { "\(name)=\($0)" }
        }.joined(separator: "; ")
    }

    /// JSON persistence representation of the host buckets. Treat as sensitive storage data.
    public func toJSON() -> String {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? JSONSerialization.data(withJSONObject: buckets, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else { return "{}" }
        return json
    }

    public func loadFrom(json: String?) {
        let decoded: [String: [String: String]]
        if let json, let data = json.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let parsed = object as? [String: [String: String]] {
            var merged: [String: [String: String]] = [:]
            for key in parsed.keys.sorted() {
                guard let normalized = Self.host(key), let entries = parsed[key] else { continue }
                for name in entries.keys.sorted() {
                    guard Self.isSafeCookiePart(name), !name.contains("="),
                          Self.isSafeCookiePart(entries[name] ?? "") else { continue }
                    merged[normalized, default: [:]][name] = entries[name]
                }
            }
            decoded = merged
        } else {
            decoded = [:]
        }
        lock.lock()
        buckets = decoded.filter { !$0.value.isEmpty }
        lock.unlock()
    }

    public var hostNames: Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return Set(buckets.keys)
    }

    public func names(for host: String) -> Set<String> {
        guard let host = Self.host(host) else { return [] }
        lock.lock()
        defer { lock.unlock() }
        return Set(buckets[host]?.keys ?? Dictionary<String, String>().keys)
    }

    public func hasCookie(host: String, name: String) -> Bool {
        value(of: name, for: host) != nil
    }

    public var isEmpty: Bool {
        lock.lock()
        defer { lock.unlock() }
        return buckets.values.allSatisfy(\.isEmpty)
    }

    public func clear() {
        lock.lock()
        buckets.removeAll(keepingCapacity: false)
        lock.unlock()
    }

    public var description: String {
        lock.lock()
        defer { lock.unlock() }
        let count = buckets.values.reduce(0) { $0 + $1.count }
        return "HzcuCookieJar(hosts: \(buckets.count), cookies: \(count))"
    }

    public var debugDescription: String { description }

    /// Returns a cookie value for storage/session use only; never include it in diagnostics.
    public func value(of name: String, for host: String) -> String? {
        guard let host = Self.host(host) else { return nil }
        lock.lock()
        defer { lock.unlock() }
        guard Self.isSafeCookiePart(name) else { return nil }
        return buckets[host]?[name]
    }

    private static func host(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return value.isEmpty ? nil : value
    }

    private static func isSafeCookiePart(_ value: String) -> Bool {
        guard !value.isEmpty else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            scalar.value >= 0x21 && scalar.value <= 0x7E &&
                ![0x22, 0x2C, 0x3B, 0x5C].contains(scalar.value)
        }
    }

    /// Splits a combined header without splitting the comma inside Expires dates.
    private static func splitCombinedHeader(_ header: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: #",\s*(?=[^;,\s]+=)"#) else { return [header] }
        let ns = header as NSString
        let matches = regex.matches(in: header, range: NSRange(location: 0, length: ns.length))
        var result: [String] = []
        var start = 0
        for match in matches {
            result.append(ns.substring(with: NSRange(location: start, length: match.range.location - start)))
            start = NSMaxRange(match.range)
        }
        result.append(ns.substring(from: start))
        return result
    }
}
