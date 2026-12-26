import XCTest
@testable import WanzaiCore

final class HzcuCasFormTests: XCTestCase {
    private let sampleHTML = #"""
    <html><body>
      <form id="fm1" action="/cas/login;flow=opaque?service=portal&amp;mode=web">
        <input type="hidden" name="lt" value="lt-value">
        <input name='execution' value='exec-value'>
        <input name="_eventId" value="submit">
        <input name="authType" value="password">
        <input name="username" value="server-default">
        <input name="password" value="">
        <input name="custom" value="alpha&amp;beta">
        <input name="custom" value="duplicate">
        <input name="empty">
      </form>
    </body></html>
    """#

    func testParsesRequiredAndExtraFieldsAndDecodesAmpersand() throws {
        let form = try HzcuCasForm.parse(html: sampleHTML)
        XCTAssertEqual(form.actionPath, "/cas/login;flow=opaque?service=portal&mode=web")
        XCTAssertTrue(form.has("username"))
        XCTAssertEqual(form.value(of: "execution"), "exec-value")
        XCTAssertEqual(form.value(of: "custom"), "alpha&beta")
        XCTAssertEqual(form.value(of: "empty"), "")
        XCTAssertEqual(form.pageFields.filter { $0.0 == "custom" }.count, 1)
        XCTAssertFalse(form.description.contains("lt-value"))
        XCTAssertTrue(form.description.contains("custom"))
    }

    func testResolvesRelativeActionAndAllowsAbsoluteAction() throws {
        let form = try HzcuCasForm.parse(html: sampleHTML)
        XCTAssertEqual(try form.submitURL(from: "https://cas.example.edu.cn/cas/login"),
                       "https://cas.example.edu.cn/cas/login;flow=opaque?service=portal&mode=web")

        let absolute = try HzcuCasForm.parse(html: sampleHTML.replacingOccurrences(
            of: "/cas/login;flow=opaque?service=portal&amp;mode=web",
            with: "https://auth.example.edu.cn/submit"))
        XCTAssertEqual(try absolute.submitURL(from: "https://cas.example.edu.cn/login"), "https://auth.example.edu.cn/submit")
    }

    func testFieldsOverrideCredentialFieldsAndRetainPageFields() throws {
        let form = try HzcuCasForm.parse(html: sampleHTML)
        let fields = try form.fields(account: "demo", encryptedPassword: "YWJjZA==")
        XCTAssertEqual(fields["username"], "demo")
        XCTAssertEqual(fields["password"], "YWJjZA==")
        XCTAssertEqual(fields["lt"], "lt-value")
        XCTAssertEqual(fields["custom"], "alpha&beta")
    }

    func testFieldsRejectPlainTextAndInvalidBase64Shape() throws {
        let form = try HzcuCasForm.parse(html: sampleHTML)
        for invalid in ["plain-text", "abc", "YWJjZA", "YWJj$A=="] {
            XCTAssertThrowsError(try form.fields(account: "demo", encryptedPassword: invalid))
        }
    }

    func testMissingFormOrRequiredFieldThrowsParseError() {
        XCTAssertThrowsError(try HzcuCasForm.parse(html: "<html></html>"))
        let missingPassword = sampleHTML.replacingOccurrences(of: #"<input name="password" value="">"#, with: "")
        XCTAssertThrowsError(try HzcuCasForm.parse(html: missingPassword))
    }
}
