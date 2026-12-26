import Foundation
import XCTest
@testable import WanzaiCore

final class ResponseCacheTests: XCTestCase {
    private var temporaryDirectory: URL!
    private var cache: ResponseCache!

    override func setUpWithError() throws {
        try super.setUpWithError()
        temporaryDirectory = FileManager.default.temporaryDirectory.appendingPathComponent("ResponseCacheTests-\(UUID().uuidString)", isDirectory: true)
        cache = ResponseCache(directoryURL: temporaryDirectory)
    }

    override func tearDownWithError() throws {
        cache.clearAll()
        try? FileManager.default.removeItem(at: temporaryDirectory)
        cache = nil
        temporaryDirectory = nil
        try super.tearDownWithError()
    }

    func testWriteReadRemoveSizeAndClearAll() {
        cache.write(key: "sample-key", value: "synthetic cached payload")
        XCTAssertEqual(cache.read(key: "sample-key"), "synthetic cached payload")
        XCTAssertGreaterThan(cache.totalBytes(), 0)
        cache.remove(key: "sample-key")
        XCTAssertNil(cache.read(key: "sample-key"))
        cache.write(key: "another-key", value: "payload")
        cache.clearAll()
        XCTAssertEqual(cache.totalBytes(), 0)
    }

    func testEpochInvalidationClearsCache() {
        let epoch = AccountEpoch()
        cache.bindEpoch(epoch)
        cache.write(key: "invalidate-key", value: "payload")
        XCTAssertNotNil(cache.read(key: "invalidate-key"))
        epoch.invalidateCurrent()
        XCTAssertNil(cache.read(key: "invalidate-key"))
    }

    func testEpochSuspensionClearsCache() {
        let epoch = AccountEpoch()
        cache.bindEpoch(epoch)
        cache.write(key: "suspend-key", value: "payload")
        XCTAssertNotNil(cache.read(key: "suspend-key"))
        epoch.suspendOwner()
        XCTAssertNil(cache.read(key: "suspend-key"))
    }
}
