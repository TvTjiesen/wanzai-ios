import XCTest
@testable import WanzaiCore

final class Cjh52SignatureTests: XCTestCase {
    func testRandomNonceIsSixteenASCIILetters() {
        let nonce = Cjh52Signature.randomNonce()
        XCTAssertEqual(nonce.utf8.count, 16)
        XCTAssertTrue(nonce.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) })
    }

    func testMD5HexUsesLowercaseDigest() {
        XCTAssertEqual(Cjh52Signature.md5Hex("abc"), "900150983cd24fb0d6963f7d28e17f72")
    }

    func testSignMatchesDeterministicVectorAndNilBodyDefaultsToEmptyObject() {
        let nonce = "AbCdEfGhIjKlMnOp"
        let ts: Int64 = 1_700_000_000_000
        let path = "/dapi/v2/test"
        let hNil = Cjh52Signature.sign(path: path, bodyJSON: nil, appCode: "6", timestampMillis: ts, nonce: nonce)
        let hEmpty = Cjh52Signature.sign(path: path, bodyJSON: "{}", appCode: "6", timestampMillis: ts, nonce: nonce)

        XCTAssertEqual(hNil, hEmpty)
        XCTAssertEqual(hNil.xBd, nonce)
        XCTAssertEqual(hNil.xXw, String(ts))
        let expectedQw = Cjh52Signature.md5Hex("$4holys**t6" + Cjh52Signature.md5Hex("{}") + "dEfGhIjK" + String(ts) + path)
        XCTAssertEqual(hNil.xQw, expectedQw)
        XCTAssertEqual(Set(hNil.asDictionary.keys), Set(["X-BD", "X-XW", "X-QW"]))
    }
}
