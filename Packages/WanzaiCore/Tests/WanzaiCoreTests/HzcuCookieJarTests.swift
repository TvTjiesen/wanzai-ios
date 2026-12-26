import XCTest
@testable import WanzaiCore

final class HzcuCookieJarTests: XCTestCase {
    func testCookiesAreScopedToExactNormalizedHostAndSorted() {
        let jar = HzcuCookieJar()
        jar.saveFromResponse(url: URL(string: "https://ca.hzcu.edu.cn/login")!,
                             setCookieHeaders: ["zeta=last; Path=/", "alpha=first; HttpOnly"])

        XCTAssertEqual(jar.cookieHeader(for: URL(string: "https://ca.hzcu.edu.cn/next")!), "alpha=first; zeta=last")
        XCTAssertNil(jar.cookieHeader(for: URL(string: "https://iappdd.hzcu.edu.cn/next")!))
        XCTAssertNil(jar.cookieHeader(for: URL(string: "https://sub.ca.hzcu.edu.cn/next")!))
        XCTAssertEqual(jar.hostNames, ["ca.hzcu.edu.cn"])
    }

    func testCombinedSetCookiePreservesExpiresCommaAndDeletesMaxAgeZero() {
        let jar = HzcuCookieJar()
        let url = URL(string: "https://portal.example.edu.cn/")!
        jar.saveFromResponse(url: url, setCookieHeaders: [
            "session=opaque; Expires=Wed, 21 Oct 2030 07:28:00 GMT, theme=light; Path=/"
        ])
        XCTAssertEqual(jar.names(for: "portal.example.edu.cn"), ["session", "theme"])
        jar.saveFromResponse(url: url, setCookieHeaders: ["session=gone; Max-Age=0"])
        XCTAssertFalse(jar.hasCookie(host: "portal.example.edu.cn", name: "session"))
        XCTAssertEqual(jar.cookieHeader(for: url), "theme=light")
        jar.saveFromResponse(url: url, setCookieHeaders: ["theme="])
        XCTAssertNil(jar.cookieHeader(for: url))
    }

    func testJSONRoundTripFiltersInvalidEntriesAndMalformedJSONClears() {
        let jar = HzcuCookieJar()
        jar.loadFrom(json: #"{"PORTAL.EXAMPLE.EDU.CN":{"session":"opaque","bad;name":"ignored"},"bad host":{"x":"ignored"}}"#)
        XCTAssertEqual(jar.value(of: "session", for: "portal.example.edu.cn"), "opaque")
        XCTAssertEqual(jar.names(for: "portal.example.edu.cn"), ["session"])
        XCTAssertFalse(jar.description.contains("opaque"))
        XCTAssertFalse(jar.debugDescription.contains("opaque"))

        jar.loadFrom(json: "not-json")
        XCTAssertTrue(jar.isEmpty)
    }

    func testChangingBoundEpochAndResetClearCookies() {
        let jar = HzcuCookieJar()
        let url = URL(string: "https://portal.example.edu.cn/")!
        let first = AccountEpoch()
        jar.bindEpoch(first)
        jar.saveFromResponse(url: url, setCookieHeaders: ["session=opaque"])
        jar.bindEpoch(AccountEpoch())
        XCTAssertTrue(jar.isEmpty)
        jar.saveFromResponse(url: url, setCookieHeaders: ["session=opaque"])
        let second = AccountEpoch()
        jar.bindEpoch(second)
        jar.saveFromResponse(url: url, setCookieHeaders: ["session=opaque"])
        second.invalidateCurrent()
        XCTAssertTrue(jar.isEmpty)
    }
}
