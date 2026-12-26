import XCTest
@testable import WanzaiCore

final class HomeBallFactsTests: XCTestCase {
    func testObservationProducesSnapshotForUnavailableData() {
        let observation = HomeBallObservation.unavailable
        let snapshot = observation.snapshot

        XCTAssertEqual(snapshot.phase, .unknown)
        XCTAssertNil(snapshot.summary)
        XCTAssertFalse(snapshot.hasFreshData)
    }

    func testObservationSnapshotRetainsAvailableDomainFacts() {
        let observation = HomeBallObservation(
            phase: .ready,
            summary: "今日有 2 门课程",
            hasFreshData: true
        )
        let snapshot = observation.snapshot

        XCTAssertEqual(snapshot.phase, .ready)
        XCTAssertEqual(snapshot.summary, "今日有 2 门课程")
        XCTAssertTrue(snapshot.hasFreshData)
    }
}
