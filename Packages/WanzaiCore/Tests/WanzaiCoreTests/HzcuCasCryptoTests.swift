import XCTest
@testable import WanzaiCore

final class HzcuCasCryptoTests: XCTestCase {
    func testKnownAnswerVectorMatchesAndroidAndCryptoJS() throws {
        let encrypted = try HzcuCasCrypto.encryptPassword(HzcuCasCrypto.knownAnswerPlain)
        XCTAssertEqual(encrypted, HzcuCasCrypto.knownAnswerCipher)
    }

    func testEmptyPasswordThrowsError() {
        XCTAssertThrowsError(try HzcuCasCrypto.encryptPassword("")) { error in
            XCTAssertEqual(error as? CasCryptoError, .emptyPassword)
        }
    }

    func testUTF8LengthAndPKCS7ExtraBlockForAlignedInput() throws {
        let sixteenBytes = try HzcuCasCrypto.encryptPassword("1234567890abcdef")
        let decoded = try XCTUnwrap(Data(base64Encoded: sixteenBytes))
        XCTAssertEqual(decoded.count, 32)
        XCTAssertEqual(HzcuCasCrypto.utf8Length("你好"), 6)
        XCTAssertNotEqual(try HzcuCasCrypto.encryptPassword("你好"), try HzcuCasCrypto.encryptPassword("世界"))
    }
}
