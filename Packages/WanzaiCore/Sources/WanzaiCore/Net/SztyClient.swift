import Foundation

public final class SztyClient: Sendable {
    public static let baseURL = "https://ty.hzcu.edu.cn/app"
    public static let userAgent = "Mozilla/5.0 (Linux; Android 14; M2012K11AC Build/UKQ1; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/89.0.4389.90 Mobile Safari/537.36 uni-app"
    public static let minIntervalMs: Int64 = 1_800
    public static let codeOK = 1
    public static let codeTokenExpired = -3
    public static let codeKicked = -4

    private let transport: any HTTPTransport
    public let rateLimiter: HzcuRateLimiter

    public init(transport: any HTTPTransport = URLSessionHTTPTransport()) {
        self.transport = transport
        self.rateLimiter = HzcuRateLimiter(minIntervalMs: Self.minIntervalMs, perPathMinIntervalMs: Self.minIntervalMs)
    }

    public func fitness(token: String, userID: Int) async throws -> JSONValue? {
        try await request("/tyapi/mobile/health/getMyGrade", token: token, body: ["userId": .int(Int64(userID))], context: "体测")
    }

    public func runSummary(token: String) async throws -> JSONValue? {
        try await request("/tyapi/mobile/exerciseRecord/getSemesterExerciseList", token: token, body: [:], context: "跑步")
    }

    public func currentTermID(token: String, userID: Int) async throws -> JSONValue? {
        try await request("/tyapi/mobile/exerciseRecord/getAssessmentYears", token: token, body: ["userId": .int(Int64(userID))], context: "学期")
    }

    public func peClass(token: String, userID: Int, termID: Int) async throws -> JSONValue? {
        try await request("/tyapi/mobile/teaching/semesterStuEduClass", token: token, body: ["termId": .int(Int64(termID)), "userId": .int(Int64(userID))], context: "体育课")
    }

    public func attendance(token: String, userID: Int, eduClassID: Int) async throws -> JSONValue? {
        try await request("/tyapi/mobile/sign/stuAttendanceList", token: token, body: ["userId": .int(Int64(userID)), "eduClassId": .int(Int64(eduClassID))], context: "考勤")
    }

    public func attendanceSummary(token: String, userID: Int, eduClassID: Int) async throws -> JSONValue? {
        try await request("/tyapi/mobile/sign/getSignClassHistory", token: token, body: ["userId": .int(Int64(userID)), "eduClassId": .int(Int64(eduClassID))], context: "考勤汇总")
    }

    private func request(_ path: String, token: String, body: [String: JSONValue], context: String) async throws -> JSONValue? {
        let url = Self.baseURL + path
        let request = HzcuRequest(url: url, method: "POST", jsonBody: .object(body), headers: ["Accept": "application/json", "Encrypt": "FALSE", "token": token])
        let result = try await rateLimiter.gate(path: path) { [transport] in
            try await transport.execute(request, cookieHeader: nil, userAgent: Self.userAgent).response
        }
        if result.statusCode == 500 {
            throw HzcuError.httpStatus(statusCode: 500, sanitizedURI: Redaction.sanitizedRequestURI(url), summary: "\(context) 参数缺失（请确认数字 userId）")
        }
        if result.statusCode >= 400 {
            throw HzcuError.httpFailure(statusCode: result.statusCode, requestURL: url, body: result.body)
        }
        guard let object = try? JSONValue.parse(jsonString: result.body).objectValue else {
            throw HzcuError.parse(message: "响应不是有效 JSON")
        }
        let statusCode = object["statusCode"]?.intValue ?? object["code"]?.intValue
        if statusCode == Self.codeTokenExpired || statusCode == Self.codeKicked {
            throw HzcuError.loginExpired(message: "登录状态已失效，请重新登录")
        }
        guard statusCode == Self.codeOK else {
            throw HzcuError.api(code: statusCode ?? 0, message: "\(context)接口返回失败")
        }
        guard let value = object["obj"], value != .null else { return nil }
        return value
    }
}
