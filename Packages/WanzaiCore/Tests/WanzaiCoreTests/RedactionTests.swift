import XCTest
@testable import WanzaiCore

final class RedactionTests: XCTestCase {
    func testSanitizedRequestURIStripsJSessionIdAndQuery() {
        let result = Redaction.sanitizedRequestURI(
            "https://portal.example.edu.cn/login;jsessionid=SESSION123?username=alice&password=secret&ticket=abc"
        )
        XCTAssertEqual(result, "https://portal.example.edu.cn/login")
    }

    func testRedactStripsURLQueryHeadersAndFormSecretsWithoutSwallowingNextField() {
        let result = Redaction.redact(
            "GET https://portal.example.edu.cn/path?token=URLSECRET Authorization: Bearer HEADERSECRET password=FORMSECRET&username=demo cookie: SESSIONSECRET"
        )
        for secret in ["URLSECRET", "HEADERSECRET", "FORMSECRET", "SESSIONSECRET"] {
            XCTAssertFalse(result.contains(secret), "Leaked: \(secret)")
        }
        XCTAssertTrue(result.contains("https://portal.example.edu.cn/path"))
        XCTAssertTrue(result.contains(Redaction.hidden))
    }

    func testHTMLCheckedBeforeJSONInResponseSummary() {
        XCTAssertTrue(Redaction.looksLikeHTML("<!DOCTYPE html><html><body>login</body></html>"))
        XCTAssertTrue(Redaction.responseSummary("<html><body>form</body></html>").contains("HTML响应"))
        XCTAssertTrue(Redaction.responseSummary("{\"code\":200,\"data\":[]}").contains("常见字段=code,data"))
        XCTAssertTrue(Redaction.bodyIndicatesAuthenticationFailure("统一身份认证登录超时"))
    }
}
