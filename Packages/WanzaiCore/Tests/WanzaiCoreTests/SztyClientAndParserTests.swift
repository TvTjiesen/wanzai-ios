import Foundation
import XCTest
@testable import WanzaiCore

private final class SztyTestTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    private var response: HzcuRawResponse
    private var recorded: [HzcuRequest] = []

    init(statusCode: Int = 200, body: String) {
        response = HzcuRawResponse(statusCode: statusCode, body: body, requestURL: "https://ty.test/synthetic")
    }

    var requests: [HzcuRequest] { lock.lock(); defer { lock.unlock() }; return recorded }

    private func recordAndRead(_ request: HzcuRequest) -> HzcuRawResponse {
        lock.lock(); defer { lock.unlock() }
        recorded.append(request)
        return response
    }

    func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
        return (recordAndRead(request), [])
    }
}

final class SztyClientAndParserTests: XCTestCase {
    private let token = "SPORT_API_demo_token_abc123"

    func testParsePasteExtractsTokenAndExplicitUserIDOnly() {
        let pasted = parseSztyPaste("token=\(token); userId: 80001")
        XCTAssertEqual(pasted.token, token)
        XCTAssertEqual(pasted.userID, 80001)
        XCTAssertEqual(parseSztyPaste("{\"userId\":80001}").userID, 80001)
        XCTAssertNil(parseSztyPaste("SPORT_API_").token)
        XCTAssertNil(parseSztyPaste("80001000").userID)
    }

    func testFitnessRunAndPEClassParsing() throws {
        let emptyData = try JSONValue.parse(jsonString: #"[{"seasonName":"demo","data":"","grade":"缺项","allScore":0}]"#)
        let year = try XCTUnwrap(SztyParsers.fitnessYears(emptyData).first)
        XCTAssertNil(year.grade)
        XCTAssertNil(SztyParsers.flexibleDouble(.string("")))
        XCTAssertNil(SztyParsers.nonEmptyString(.string("")))

        XCTAssertNil(SztyParsers.run(.array([])))
        let run = try JSONValue.parse(jsonString: #"[{"info":{"eventName":"跑步"},"data":12},{"info":{"eventName":"总目标"},"data":30}]"#)
        let parsedRun = try XCTUnwrap(SztyParsers.run(run))
        XCTAssertEqual(parsedRun.eventName, "跑步")
        XCTAssertEqual(parsedRun.totalGoal, 30)

        let pe = try JSONValue.parse(jsonString: #"[{"classId":7,"name":"demo class"}]"#)
        XCTAssertEqual(SztyParsers.peClass(pe)?.classId, 7)
        XCTAssertEqual(SztyParsers.peClass(pe)?.name, "demo class")
    }

    func testFitnessAndRunSummaryRequestHeadersAndNullObject() async throws {
        for (invoke, path) in [
            ({ (client: SztyClient) async throws -> JSONValue? in try await client.fitness(token: "SPORT_API_demo_token_abc123", userID: 80001) }, "/getMyGrade"),
            ({ (client: SztyClient) async throws -> JSONValue? in try await client.runSummary(token: "SPORT_API_demo_token_abc123") }, "/getSemesterExerciseList")
        ] {
            let transport = SztyTestTransport(body: #"{"statusCode":1,"obj":null}"#)
            let result = try await invoke(SztyClient(transport: transport))
            XCTAssertNil(result)
            XCTAssertTrue(transport.requests[0].url.contains(path))
            XCTAssertEqual(transport.requests[0].headers["Encrypt"], "FALSE")
            XCTAssertEqual(transport.requests[0].headers["token"], token)
        }
    }

    func testClientMapsExpiredAndHTTP500() async {
        let expired = SztyClient(transport: SztyTestTransport(body: #"{"statusCode":-3}"#))
        do { _ = try await expired.runSummary(token: token); XCTFail("Expected login expiration") }
        catch let error as HzcuError { XCTAssertTrue(error.isAuthFailure) }
        catch { XCTFail("Unexpected error: \(error)") }

        let failed = SztyClient(transport: SztyTestTransport(statusCode: 500, body: "{}"))
        do { _ = try await failed.fitness(token: token, userID: 80001); XCTFail("Expected HTTP status error") }
        catch let error as HzcuError {
            if case let .httpStatus(statusCode, _, _) = error { XCTAssertEqual(statusCode, 500) }
            else { XCTFail("Unexpected error: \(error)") }
        } catch { XCTFail("Unexpected error: \(error)") }
    }
}
