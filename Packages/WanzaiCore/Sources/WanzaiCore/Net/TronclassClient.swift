import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct TronHTTPResult: Sendable {
    public let response: HzcuRawResponse
    public let headers: [String: String]
    public init(response: HzcuRawResponse, headers: [String: String]) { self.response = response; self.headers = headers }
}

public protocol TronHTTPTransport: Sendable {
    func execute(_ request: HzcuRequest) async throws -> TronHTTPResult
}

private final class TronNoRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

public final class URLSessionTronHTTPTransport: TronHTTPTransport, Sendable {
    private let session: URLSession
    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        session = URLSession(configuration: configuration, delegate: TronNoRedirectDelegate(), delegateQueue: nil)
    }
    public func execute(_ request: HzcuRequest) async throws -> TronHTTPResult {
        guard let url = URL(string: request.url) else { throw HzcuError.parse(message: "请求地址无效") }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method
        for (key, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: key) }
        if let body = request.jsonBody {
            urlRequest.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            urlRequest.httpBody = Data(body.toJSONString().utf8)
        }
        do {
            let (data, raw) = try await session.data(for: urlRequest)
            guard let http = raw as? HTTPURLResponse else { throw HzcuError.transport() }
            let headers = Dictionary(uniqueKeysWithValues: http.allHeaderFields.map { (String(describing: $0.key).lowercased(), String(describing: $0.value)) })
            let response = HzcuRawResponse(statusCode: http.statusCode, body: String(data: data, encoding: .utf8) ?? "", requestURL: request.url, location: http.value(forHTTPHeaderField: "Location"), contentType: http.value(forHTTPHeaderField: "Content-Type"))
            return TronHTTPResult(response: response, headers: headers)
        } catch let error as URLError {
            throw error.code == .timedOut ? HzcuError.requestTimeout() : HzcuError.transport()
        }
    }
}

public final class TronclassClient: @unchecked Sendable {
    public static let baseURL = "https://courses.hzcu.edu.cn"
    public static let defaultPageSize = 100

    private let transport: any TronHTTPTransport
    private let rateLimiter: HzcuRateLimiter
    private let accountProvider: @Sendable () -> String?
    private let accessTokenProvider: @Sendable () -> String?
    private let cachedSessionIDProvider: @Sendable () -> String?
    private let onSessionID: @Sendable (String) -> Void
    private let lock = NSLock()
    private var sessionID: String?

    public init(transport: any TronHTTPTransport = URLSessionTronHTTPTransport(), rateLimiter: HzcuRateLimiter = .shared, accountProvider: @escaping @Sendable () -> String?, accessTokenProvider: @escaping @Sendable () -> String?, cachedSessionIDProvider: @escaping @Sendable () -> String? = { nil }, onSessionID: @escaping @Sendable (String) -> Void = { _ in }) {
        self.transport = transport; self.rateLimiter = rateLimiter; self.accountProvider = accountProvider; self.accessTokenProvider = accessTokenProvider; self.cachedSessionIDProvider = cachedSessionIDProvider; self.onSessionID = onSessionID
    }

    private func currentSessionID() -> String? {
        lock.lock(); defer { lock.unlock() }
        return sessionID ?? cachedSessionIDProvider()
    }

    private func setSessionID(_ value: String?) {
        lock.lock(); sessionID = value; lock.unlock()
    }

    public func exchangeSessionID(forceRefresh: Bool = false) async throws -> String {
        if !forceRefresh {
            if let existing = currentSessionID(), !existing.isEmpty { return existing }
        }
        guard let account = accountProvider(), !account.isEmpty, let token = accessTokenProvider(), !token.isEmpty else { throw HzcuError.loginExpired(message: "智云课堂登录状态缺失") }
        let url = Self.baseURL + "/api/login?login=access_token"
        let req = HzcuRequest(url: url, method: "POST", jsonBody: .object(["user_name": .string(account), "access_token": .string(token)]))
        let result = try await rateLimiter.gate(path: req.rateLimitKey) { [transport] in try await transport.execute(req) }
        guard let value = result.headers["x-session-id"], !value.isEmpty else { throw HzcuError.parse(message: "智云课堂会话响应缺少标识") }
        setSessionID(value); onSessionID(value)
        return value
    }

    public func getJSON(path: String) async throws -> JSONValue {
        for attempt in 0..<2 {
            let id = try await exchangeSessionID(forceRefresh: attempt > 0)
            let url = path.hasPrefix("http") ? path : Self.baseURL + (path.hasPrefix("/") ? path : "/" + path)
            let request = HzcuRequest(url: url, method: "GET", headers: ["X-SESSION-ID": id, "X-Requested-With": "XMLHttpRequest", "Accept": "application/json, text/plain, */*"])
            let result = try await rateLimiter.gate(path: request.rateLimitKey) { [transport] in try await transport.execute(request) }
            if result.response.statusCode == 401 && attempt == 0 { setSessionID(nil); continue }
            if result.response.statusCode == 401 { throw HzcuError.loginExpired(message: "智云课堂登录状态已失效") }
            guard (200..<300).contains(result.response.statusCode), let json = try? JSONValue.parse(jsonString: result.response.body) else { throw HzcuError.parse(message: "智云课堂响应无效") }
            return json
        }
        throw HzcuError.loginExpired(message: "智云课堂登录状态已失效")
    }

    public func todos() async throws -> JSONValue { try await getJSON(path: "/api/todos") }
    public func myCourses(pageSize: Int = TronclassClient.defaultPageSize) async throws -> JSONValue { try await getJSON(path: "/api/my-courses?page_size=\(pageSize)") }
    public func courseDetail(courseID: Int) async throws -> JSONValue { try await getJSON(path: "/api/courses/\(courseID)") }
    public func rollcalls() async throws -> JSONValue { try await getJSON(path: "/api/rollcalls") }
}
