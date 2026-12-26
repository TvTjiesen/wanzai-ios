import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol HTTPTransport: Sendable {
    func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String])
}

private final class NoRedirectDelegate: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

public final class URLSessionHTTPTransport: HTTPTransport, Sendable {
    private let session: URLSession

    public init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        session = URLSession(configuration: configuration, delegate: NoRedirectDelegate(), delegateQueue: nil)
    }

    public func execute(_ request: HzcuRequest, cookieHeader: String?, userAgent: String) async throws -> (response: HzcuRawResponse, setCookieHeaders: [String]) {
        guard let url = URL(string: request.url) else { throw HzcuError.parse(message: "请求地址无效") }
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method
        urlRequest.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let cookieHeader { urlRequest.setValue(cookieHeader, forHTTPHeaderField: "Cookie") }
        request.headers.forEach { urlRequest.setValue($0.value, forHTTPHeaderField: $0.key) }
        if let json = request.jsonBody {
            urlRequest.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            urlRequest.httpBody = Data(json.toJSONString().utf8)
        } else if let fields = request.fields {
            urlRequest.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            let encoded = fields.keys.sorted().map { "\(Self.encode($0))=\(Self.encode(fields[$0] ?? ""))" }.joined(separator: "&")
            urlRequest.httpBody = Data(encoded.utf8)
        } else if request.method.uppercased() == "POST" {
            urlRequest.httpBody = Data()
        }
        do {
            let (data, rawResponse) = try await session.data(for: urlRequest)
            guard let http = rawResponse as? HTTPURLResponse else { throw HzcuError.transport() }
            let body = String(data: data, encoding: .utf8) ?? ""
            var cookies: [String] = []
            for (key, value) in http.allHeaderFields {
                guard String(describing: key).caseInsensitiveCompare("Set-Cookie") == .orderedSame else { continue }
                if let list = value as? [String] {
                    cookies.append(contentsOf: list)
                } else if let single = value as? String {
                    cookies.append(single)
                }
            }
            return (
                HzcuRawResponse(
                    statusCode: http.statusCode,
                    body: body,
                    requestURL: request.url,
                    location: http.value(forHTTPHeaderField: "Location"),
                    contentType: http.value(forHTTPHeaderField: "Content-Type")
                ),
                cookies
            )
        } catch let error as URLError {
            if error.code == .timedOut { throw HzcuError.requestTimeout() }
            throw HzcuError.transport(details: "URLError(\(error.errorCode))")
        }
    }

    private static func encode(_ value: String) -> String {
        value.addingPercentEncoding(
            withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        ) ?? ""
    }
}

public final class HzcuClient: @unchecked Sendable {
    public static let userAgent = "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36"
    public static let defaultMaxAttempts = 3
    public static let defaultBackoffBaseMs: Int64 = 1_000

    public let cookieJar: HzcuCookieJar
    public let rateLimiter: HzcuRateLimiter
    public let credentials: any PortalCredentials
    public let portalBaseURL: String
    public let transport: any HTTPTransport
    public let epoch: AccountEpoch?

    private let lock = NSLock()
    private var renewHandler: (@Sendable (Int64?) async -> Bool)?

    public init(
        cookieJar: HzcuCookieJar = HzcuCookieJar(),
        rateLimiter: HzcuRateLimiter = .shared,
        credentials: any PortalCredentials,
        portalBaseURL: String = HzcuEndpoints.portalBaseURL,
        transport: any HTTPTransport = URLSessionHTTPTransport(),
        epoch: AccountEpoch? = nil,
        renewSession: (@Sendable (Int64?) async -> Bool)? = nil
    ) {
        self.cookieJar = cookieJar
        self.rateLimiter = rateLimiter
        self.credentials = credentials
        self.portalBaseURL = portalBaseURL
        self.transport = transport
        self.epoch = epoch
        self.renewHandler = renewSession
        cookieJar.bindEpoch(epoch)
    }

    public func setRenewSession(_ handler: (@Sendable (Int64?) async -> Bool)?) {
        lock.lock(); renewHandler = handler; lock.unlock()
    }

    private func renewal() -> (@Sendable (Int64?) async -> Bool)? {
        lock.lock(); defer { lock.unlock() }; return renewHandler
    }

    public func restoreCookieJar() {
        cookieJar.loadFrom(json: credentials.portalCookiesJSON())
    }

    public func persistCookieJar() {
        let json = cookieJar.toJSON()
        guard !json.isEmpty, json != "{}" else { return }
        try? credentials.savePortalCookies(json)
    }

    public func portalGetText(path: String, maxAttempts: Int? = nil) async throws -> HzcuRawResponse {
        let url = path.hasPrefix("http") ? path : joining(portalBaseURL, path)
        var headers: [String: String] = [:]
        if let token = credentials.accessToken(), !token.isEmpty { headers["token"] = token }
        return try await send(.url(url, headers: headers), maxAttempts: maxAttempts, retryRead: true)
    }

    public func portalPost(
        path: String,
        fields: [String: String]? = nil,
        jsonBody: JSONValue? = nil,
        attachToken: Bool = true,
        maxAttempts: Int? = nil
    ) async throws -> HzcuResponse {
        guard fields == nil || jsonBody == nil else { throw HzcuError.parse(message: "请求格式冲突") }
        let ownerToken = epoch?.token()
        let readOnly = isPortalRead(path)

        for attempt in 0..<2 {
            let request = try buildPortalRequest(path: path, fields: fields, jsonBody: jsonBody, attachToken: attachToken)
            let raw = try await send(request, maxAttempts: maxAttempts, ownerToken: ownerToken, retryRead: readOnly)
            do {
                return try decodePortalResponse(raw, path: path)
            } catch let error as HzcuError where error.isAuthFailure && readOnly && attachToken && attempt == 0 {
                guard let renew = renewal(), await renew(ownerToken) else { throw error }
            }
        }
        throw HzcuError.loginExpired(message: "登录状态已失效，请重新登录")
    }

    private func buildPortalRequest(
        path: String,
        fields: [String: String]?,
        jsonBody: JSONValue?,
        attachToken: Bool
    ) throws -> HzcuRequest {
        let token = attachToken ? credentials.accessToken() : nil
        if attachToken && (token == nil || token?.isEmpty == true) {
            throw HzcuError.loginExpired(message: "还没登录城院门户", details: "缺少 ACCESS_TOKEN，未发出请求")
        }
        var headers: [String: String] = [:]
        var form = fields
        var json = jsonBody
        if let token, !token.isEmpty {
            headers["token"] = token
            if let existingJSON = json {
                var object = existingJSON.objectValue ?? [:]
                object["token"] = .string(token)
                json = .object(object)
            } else {
                var updated = form ?? [:]
                updated["token"] = token
                form = updated
            }
        }
        return HzcuRequest(url: joining(portalBaseURL, path), method: "POST", fields: form, jsonBody: json, headers: headers)
    }

    private func decodePortalResponse(_ raw: HzcuRawResponse, path: String) throws -> HzcuResponse {
        if raw.isRedirect {
            if Redaction.locationIndicatesAuthenticationFailure(raw.location) {
                throw HzcuError.loginExpired(message: "登录状态已失效，请重新登录", details: "接口：\(path)")
            }
            throw HzcuError.parse(message: "接口被重定向（HTTP \(raw.statusCode)）", details: "接口：\(path)")
        }
        if raw.statusCode == HzcuEndpoints.codeUnauthorized {
            throw HzcuError.loginExpired(message: "登录状态已失效，请重新登录", details: "HTTP 401")
        }
        guard let parsed = try? JSONValue.parse(jsonString: raw.body), let object = parsed.objectValue else {
            if Redaction.looksLikeHTML(raw.body) && Redaction.bodyIndicatesAuthenticationFailure(raw.body) {
                throw HzcuError.loginExpired(message: "登录状态已失效，请重新登录", details: Redaction.responseSummary(raw.body))
            }
            throw HzcuError.parse(message: "响应不是 JSON（HTTP \(raw.statusCode)）", details: Redaction.responseSummary(raw.body))
        }
        let code = object["code"]?.intValue ?? raw.statusCode
        let success = object["success"]?.boolValue ?? (code == HzcuEndpoints.codeOK)
        let message = object["message"]?.stringValue ?? object["msg"]?.stringValue ?? ""
        if object["kickout"]?.intValue == 1 || code == HzcuEndpoints.codeUnauthorized {
            throw HzcuError.loginExpired(message: message.isEmpty ? "登录状态已失效，请重新登录" : message, details: "code=\(code)")
        }
        if !success {
            throw HzcuError.api(code: code, message: message.isEmpty ? "接口返回失败（code=\(code)）" : message, details: "接口：\(path)")
        }
        return HzcuResponse(code: code, success: true, message: message, data: object["data"], raw: object)
    }

    /// Raw transport send — strictly rate-limited and NEVER throws `loginExpired` on CAS HTML/302.
    public func send(
        _ request: HzcuRequest,
        maxAttempts: Int? = nil,
        ownerToken: Int64? = nil,
        retryRead: Bool = false
    ) async throws -> HzcuRawResponse {
        let isRead = request.method.uppercased() == "GET" || request.method.uppercased() == "HEAD" || retryRead
        let attempts = isRead ? max(1, min(maxAttempts ?? Self.defaultMaxAttempts, Self.defaultMaxAttempts)) : 1
        for attempt in 1...attempts {
            try Task.checkCancellation()
            if let ownerToken, let epoch, !epoch.isCurrent(ownerToken) { throw CancellationError() }
            do {
                let tuple = try await rateLimiter.gate(path: request.rateLimitKey) { [transport, cookieJar] in
                    let cookie = URL(string: request.url).flatMap { cookieJar.cookieHeader(for: $0) }
                    return try await transport.execute(request, cookieHeader: cookie, userAgent: Self.userAgent)
                }
                if let url = URL(string: request.url), !tuple.setCookieHeaders.isEmpty {
                    cookieJar.saveFromResponse(url: url, setCookieHeaders: tuple.setCookieHeaders)
                }
                let response = tuple.response
                if response.statusCode >= 400 && response.statusCode != HzcuEndpoints.codeUnauthorized {
                    throw HzcuError.httpFailure(statusCode: response.statusCode, requestURL: request.url, body: response.body)
                }
                return response
            } catch {
                if error is CancellationError { throw error }
                if let ownerToken, let epoch, !epoch.isCurrent(ownerToken) { throw CancellationError() }
                guard isRead, attempt < attempts, (error as? HzcuError)?.isRetryable == true else { throw error }
                let shift = min(attempt - 1, 4)
                try await Task.sleep(for: .milliseconds(Self.defaultBackoffBaseMs * (1 << shift)))
            }
        }
        throw HzcuError.transport()
    }

    private func isPortalRead(_ path: String) -> Bool {
        if path.hasPrefix(HzcuEndpoints.portalBroadcastDetailBasePath + "/") { return true }
        let base = path.split(separator: "?", maxSplits: 1).first.map(String.init) ?? path
        return Self.readAllowlist.contains(base)
    }

    private static let readAllowlist: Set<String> = [
        HzcuEndpoints.portalAppGroupPath,
        HzcuEndpoints.portalUnreadCountPath,
        HzcuEndpoints.portalFrequentAppsPath,
        HzcuEndpoints.portalBulletinPath,
        HzcuEndpoints.portalNewsGroupPath,
        HzcuEndpoints.portalNewsListPath,
        HzcuEndpoints.portalAppSearchPath,
        HzcuEndpoints.portalMessageGroupPath,
        HzcuEndpoints.portalMessageListPath,
        HzcuEndpoints.portalBroadcastListPath,
        HzcuEndpoints.portalTodoCountPath
    ]

    private func joining(_ base: String, _ path: String) -> String {
        let trimmedBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        return trimmedBase + (path.hasPrefix("/") ? path : "/" + path)
    }
}
