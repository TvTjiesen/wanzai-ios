import Foundation

/// Strict FIFO serial rate limiter for campus services (global >= 1000ms, per-path >= 2000ms).
/// Uses an explicit async continuation queue because Swift actors are reentrant across `await`.
public actor HzcuRateLimiter {
    public typealias Clock = @Sendable () -> Int64
    public typealias Sleeper = @Sendable (Int64) async -> Void

    public static let defaultMinIntervalMs: Int64 = 1_000
    public static let defaultPerPathMinIntervalMs: Int64 = 2_000
    public static let shared = HzcuRateLimiter()

    public let minIntervalMs: Int64
    public let perPathMinIntervalMs: Int64

    private let clock: Clock
    private let sleeper: Sleeper
    private var locked = false
    private var lockWaiters: [CheckedContinuation<Void, Never>] = []
    private var lastGlobalMs: Int64?
    private var lastPathMs: [String: Int64] = [:]

    public init(
        minIntervalMs: Int64 = HzcuRateLimiter.defaultMinIntervalMs,
        perPathMinIntervalMs: Int64 = HzcuRateLimiter.defaultPerPathMinIntervalMs
    ) {
        self.minIntervalMs = max(0, minIntervalMs)
        self.perPathMinIntervalMs = max(0, perPathMinIntervalMs)
        self.clock = { Int64(DispatchTime.now().uptimeNanoseconds / 1_000_000) }
        self.sleeper = { milliseconds in
            guard milliseconds > 0 else { return }
            try? await Task.sleep(for: .milliseconds(milliseconds))
        }
    }

    public init(
        forTesting clock: @escaping Clock,
        sleeper: @escaping Sleeper,
        minIntervalMs: Int64 = HzcuRateLimiter.defaultMinIntervalMs,
        perPathMinIntervalMs: Int64 = HzcuRateLimiter.defaultPerPathMinIntervalMs
    ) {
        self.minIntervalMs = max(0, minIntervalMs)
        self.perPathMinIntervalMs = max(0, perPathMinIntervalMs)
        self.clock = clock
        self.sleeper = sleeper
    }

    public var currentPendingCount: Int { lockWaiters.count }

    public func reset() {
        lastGlobalMs = nil
        lastPathMs.removeAll(keepingCapacity: false)
    }

    /// Executes `action` strictly serially INSIDE the FIFO lock after satisfying spacing rules.
    public func gate<T: Sendable>(
        path: String,
        action: @Sendable () async throws -> T
    ) async rethrows -> T {
        await acquire()
        defer { release() }
        await waitSpacingLocked(forPath: path)
        return try await action()
    }

    /// Waits until global and path-specific minimum intervals have elapsed.
    public func awaitSpacing(forPath path: String) async {
        await acquire()
        defer { release() }
        await waitSpacingLocked(forPath: path)
    }

    private func waitSpacingLocked(forPath path: String) async {
        for _ in 0..<8 {
            let now = clock()
            let globalRemaining = lastGlobalMs.map { max(0, minIntervalMs - (now - $0)) } ?? 0
            let pathRemaining = lastPathMs[path].map { max(0, perPathMinIntervalMs - (now - $0)) } ?? 0
            let remaining = max(globalRemaining, pathRemaining)
            if remaining <= 0 {
                let timestamp = clock()
                lastGlobalMs = timestamp
                lastPathMs[path] = timestamp
                return
            }
            await sleeper(remaining)
        }
        let timestamp = clock()
        lastGlobalMs = timestamp
        lastPathMs[path] = timestamp
    }

    private func acquire() async {
        if !locked {
            locked = true
            return
        }
        await withCheckedContinuation { continuation in
            lockWaiters.append(continuation)
        }
    }

    private func release() {
        if lockWaiters.isEmpty {
            locked = false
        } else {
            lockWaiters.removeFirst().resume()
        }
    }
}
