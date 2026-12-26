import Foundation
import XCTest
@testable import WanzaiCore

final class ZyAndQrParserTests: XCTestCase {
    func testFirstLoginPromptRequiresAllConditions() {
        XCTAssertTrue(ZyFirstLoginSync.shouldPromptAfterLogin(demoMode: false, skipped: false, alreadyPrompted: false))
        XCTAssertFalse(ZyFirstLoginSync.shouldPromptAfterLogin(demoMode: true, skipped: false, alreadyPrompted: false))
        XCTAssertFalse(ZyFirstLoginSync.shouldPromptAfterLogin(demoMode: false, skipped: true, alreadyPrompted: false))
        XCTAssertFalse(ZyFirstLoginSync.shouldPromptAfterLogin(demoMode: false, skipped: false, alreadyPrompted: true))
    }

    func testDetailURLContainsExpectedQuery() {
        XCTAssertTrue(ZyReplayURLs.detail(courseID: "123", subID: "456").contains("/#/pages/detail/detail2?course_id=123&sub_id=456&tenant_code=21"))
    }

    func testQRExtractAndRollcallRecognition() {
        let json = #"{"scan_code":{"scan_result":"  rollcall-demo  "}}"#
        XCTAssertEqual(QrPayloadParser.extract(json), "rollcall-demo")
        XCTAssertNil(QrPayloadParser.extract(#"{"other":"value"}"#))
        XCTAssertEqual(QrPayloadParser.extract("  raw-demo-code  "), "raw-demo-code")
        XCTAssertTrue(QrPayloadParser.looksLikeRollcallCode(json))
        XCTAssertTrue(QrPayloadParser.looksLikeRollcallCode("raw-demo-code"))
        XCTAssertFalse(QrPayloadParser.looksLikeRollcallCode(#"{"other":"value"}"#))
        XCTAssertFalse(QrPayloadParser.looksLikeRollcallCode("  \n"))
    }
}
