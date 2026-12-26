import XCTest
@testable import WanzaiCore

final class HzcuRateLimiterTests: XCTestCase {
    func testDefaultIntervalsMatchStrictContract() {
        XCTAssertEqual(HzcuRateLimiter.defaultMinIntervalMs, 1_000)
        XCTAssertEqual(HzcuRateLimiter.defaultPerPathMinIntervalMs, 2_000)
    }

    func testGateEnforcesGlobalAndPerPathSpacingAndSerialExecution() async {
        let clock = MockClock()
        let limiter = HzcuRateLimiter(
            forTesting: { clock.now() },
            sleeper: { ms in clock.advance(by: ms) },
            minIntervalMs: 1_000,
            perPathMinIntervalMs: 2_000
        )
        let state = ExecutionState()

        await limiter.gate(path: "/api/a") {
            await state.recordStart(at: clock.now())
            await state.recordEnd()
        }
        await limiter.gate(path: "/api/b") {
            await state.recordStart(at: clock.now())
            await state.recordEnd()
        }
        await limiter.gate(path: "/api/b") {
            await state.recordStart(at: clock.now())
            await state.recordEnd()
        }

        let starts = await state.starts
        XCTAssertEqual(starts.count, 3)
        XCTAssertGreaterThanOrEqual(starts[1] - starts[0], 1_000)
        XCTAssertGreaterThanOrEqual(starts[2] - starts[1], 2_000)
        let maxConcurrent = await state.maximumConcurrent
        XCTAssertEqual(maxConcurrent, 1)
    }
}

private final class MockClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Int64 = 0

    func now() -> Int64 {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(by ms: Int64) {
        lock.lock()
        current += max(0, ms)
        lock.unlock()
    }
}

private actor ExecutionState {
    private(set) var active = 0
    private(set) var maximumConcurrent = 0
    private(set) var starts: [Int64] = []

    func recordStart(at ms: Int64) {
        starts.append(ms)
        active += 1
        maximumConcurrent = max(maximumConcurrent, active)
    }

    func recordEnd() {
        active -= 1
    }
}
