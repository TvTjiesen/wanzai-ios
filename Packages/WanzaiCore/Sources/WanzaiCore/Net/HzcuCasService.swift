import Foundation

public struct HzcuHopDiagnosis: Sendable, CustomStringConvertible {
    public let step: Int
    public let method: String
    public let host: String
    public let path: String
    public let queryKeys: [String]
    public let statusCode: Int
    public let contentType: String?
    public let bodyLength: Int
    public let locationKeys: [String]

    public var description: String {
        "Hop(step: \(step), method: \(method), host: \(host), path: \(path), queryKeys: \(queryKeys), status: \(statusCode), contentType: \(contentType ?? ""), bodyLength: \(bodyLength), locationKeys: \(locationKeys))"
    }

    public init(step: Int, method: String, host: String, path: String, queryKeys: [String], statusCode: Int, contentType: String?, bodyLength: Int, locationKeys: [String]) {
        self.step = step; self.method = method; self.host = host; self.path = path
        self.queryKeys = queryKeys; self.statusCode = statusCode; self.contentType = contentType
        self.bodyLength = bodyLength; self.locationKeys = locationKeys
    }
}

public struct HzcuCasLoginResult: Sendable, CustomStringConvertible {
    public let accessToken: String
    public let userCode: String?
    public let probeName: String
    public let chain: [HzcuHopDiagnosis]

    public var description: String {
        "HzcuCasLoginResult(tokenLength: \(accessToken.count), probe: \(probeName), hops: \(chain.count))"
    }

    public init(accessToken: String, userCode: String?, probeName: String, chain: [HzcuHopDiagnosis]) {
        self.accessToken = accessToken; self.userCode = userCode; self.probeName = probeName; self.chain = chain
    }
}

public struct HzcuTronclassTokens: Sendable, CustomStringConvertible {
    public let accessToken: String
    public let refreshToken: String?
    public let chain: [HzcuHopDiagnosis]

    public var description: String {
        "HzcuTronclassTokens(accessLength: \(accessToken.count), refreshLength: \(refreshToken?.count ?? 0), hops: \(chain.count))"
    }

    public init(accessToken: String, refreshToken: String?, chain: [HzcuHopDiagnosis]) {
        self.accessToken = accessToken; self.refreshToken = refreshToken; self.chain = chain
    }
}

public struct HzcuProbeInput: Sendable {
    public let host: String
    public let query: [String: String]
    public let body: String
    public let statusCode: Int
    public let isPortalHost: Bool

    public init(host: String, query: [String: String], body: String, statusCode: Int, isPortalHost: Bool) {
        self.host = host; self.query = query; self.body = body; self.statusCode = statusCode; self.isPortalHost = isPortalHost
    }
}

public enum HzcuTokenProbes: Sendable {
    public static func looksLikeToken(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(of: #"^[A-Za-z0-9_-]{16,64}$"#, options: .regularExpression) != nil
    }

    public static func tokenInQuery(_ input: HzcuProbeInput) -> String? {
        guard input.isPortalHost else { return nil }
        return input.query.first {
            let key = $0.key.lowercased()
            return (key == "token" || key == "access_token" || key == "accesstoken") && looksLikeToken($0.value)
        }?.value
    }

    public static func tokenInJSONEnvelope(_ input: HzcuProbeInput) -> String? {
        guard input.isPortalHost else { return nil }
        let trimmed = input.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("{"),
              let json = try? JSONValue.parse(jsonString: trimmed),
              let object = json.objectValue else { return nil }
        if object["success"]?.boolValue == false { return nil }
        if let code = object["code"]?.intValue, code != HzcuEndpoints.codeOK { return nil }
        if let direct = object["data"]?.stringValue, looksLikeToken(direct) { return direct }
        if let data = object["data"]?.objectValue {
            for key in ["ACCESS_TOKEN", "access_token", "accessToken", "token"] {
                if let value = data[key]?.stringValue, looksLikeToken(value) { return value }
            }
        }
        return nil
    }

    public static func tokenInEmbeddedLoginUser(_ input: HzcuProbeInput) -> String? {
        guard input.isPortalHost else { return nil }
        guard let regex = try? NSRegularExpression(
            pattern: #"["']?(ACCESS_TOKEN|access_token|accessToken)["']?\s*[=:]\s*["']([A-Za-z0-9_-]{16,64})["']"#,
            options: []
        ),
        let match = regex.firstMatch(in: input.body, range: NSRange(input.body.startIndex..., in: input.body)),
        match.numberOfRanges > 2,
        let range = Range(match.range(at: 2), in: input.body) else {
            return nil
        }
        let value = String(input.body[range])
        return looksLikeToken(value) ? value : nil
    }

    public static let defaultProbes: [(name: String, probe: @Sendable (HzcuProbeInput) -> String?)] = [
        ("probeTokenInQuery", tokenInQuery),
        ("probeTokenInJsonEnvelope", tokenInJSONEnvelope),
        ("probeTokenInEmbeddedLoginUser", tokenInEmbeddedLoginUser)
    ]
}

public final class HzcuCasService: @unchecked Sendable {
    private let client: HzcuClient
    private let pageURLBuilder: @Sendable (String) -> String
    private let tronclassAuthURLBuilder: @Sendable (String) -> String
    private let tronclassTokenURL: String
    private let maxHops: Int

    public init(
        client: HzcuClient,
        pageURLBuilder: @escaping @Sendable (String) -> String = { HzcuEndpoints.casLogin(service: $0) },
        tronclassAuthURLBuilder: @escaping @Sendable (String) -> String = { HzcuEndpoints.tronclassMobileAuthURL(state: $0) },
        tronclassTokenURL: String = HzcuEndpoints.tronclassOidcTokenURL,
        maxHops: Int = 5
    ) {
        self.client = client
        self.pageURLBuilder = pageURLBuilder
        self.tronclassAuthURLBuilder = tronclassAuthURLBuilder
        self.tronclassTokenURL = tronclassTokenURL
        self.maxHops = max(1, maxHops)
    }

    private static let strongFailureMarkers = [
        "密码不正确", "密码错误", "用户名或密码", "账号或密码",
        "cannot be determined to be authentic", "invalid credentials", "account is locked"
    ]

    public func login(account: String, password: String) async throws -> HzcuCasLoginResult {
        client.cookieJar.clear()
        let service = HzcuEndpoints.portal(HzcuEndpoints.portalEntryPath)
        var currentURL = pageURLBuilder(service)
        var chain: [HzcuHopDiagnosis] = []

        let formResponse = try await client.send(.url(currentURL), maxAttempts: 1)
        chain.append(diagnosis(step: 0, method: "GET", url: currentURL, response: formResponse))
        let form = try HzcuCasForm.parse(html: formResponse.body)
        let submitURL = try form.submitURL(from: currentURL)
        let encrypted = try HzcuCasCrypto.encryptPassword(password)
        let fields = try form.fields(account: account, encryptedPassword: encrypted)

        var response = try await client.send(.url(submitURL, method: "POST", fields: fields), maxAttempts: 1)
        var method = "POST"
        currentURL = submitURL

        let lowerBody = response.body.lowercased()
        if Self.strongFailureMarkers.contains(where: { lowerBody.contains($0.lowercased()) }) {
            throw HzcuError.authenticationRejected(message: "账号或密码不正确")
        }

        for hop in 1...maxHops {
            let probeTarget = response.isRedirect
                ? (response.location.flatMap { URL(string: $0, relativeTo: URL(string: currentURL))?.absoluteURL.absoluteString } ?? currentURL)
                : currentURL
            chain.append(diagnosis(step: hop, method: method, url: probeTarget, response: response))
            let input = makeProbeInput(url: probeTarget, response: response)
            for (name, probe) in HzcuTokenProbes.defaultProbes {
                if let token = probe(input) {
                    let userCode = input.query["userCode"] ?? account
                    try client.credentials.savePortalSession(
                        accessToken: token,
                        userCode: userCode,
                        portalCookiesJSON: client.cookieJar.toJSON()
                    )
                    return HzcuCasLoginResult(accessToken: token, userCode: userCode, probeName: name, chain: chain)
                }
            }
            guard response.isRedirect, hop < maxHops else { break }
            currentURL = probeTarget
            method = "GET"
            response = try await client.send(.url(currentURL), maxAttempts: 1)
        }
        throw HzcuError.tokenSourceUnverified(chain: chain.map(\.description))
    }

    public func renewWithExistingSession() async throws -> Bool {
        let service = HzcuEndpoints.portal(HzcuEndpoints.portalEntryPath)
        var currentURL = pageURLBuilder(service)
        var response = try await client.send(.url(currentURL), maxAttempts: 1)
        for _ in 0..<maxHops {
            guard response.isRedirect,
                  let location = response.location,
                  let target = URL(string: location, relativeTo: URL(string: currentURL))?.absoluteURL else {
                break
            }
            let input = makeProbeInput(url: target.absoluteString, response: response)
            for (_, probe) in HzcuTokenProbes.defaultProbes {
                if let token = probe(input) {
                    try client.credentials.savePortalSession(
                        accessToken: token,
                        userCode: input.query["userCode"] ?? client.credentials.userCode(),
                        portalCookiesJSON: client.cookieJar.toJSON()
                    )
                    return true
                }
            }
            currentURL = target.absoluteString
            response = try await client.send(.url(currentURL), maxAttempts: 1)
        }
        let finalInput = makeProbeInput(url: currentURL, response: response)
        for (_, probe) in HzcuTokenProbes.defaultProbes {
            if let token = probe(finalInput) {
                try client.credentials.savePortalSession(
                    accessToken: token,
                    userCode: finalInput.query["userCode"] ?? client.credentials.userCode(),
                    portalCookiesJSON: client.cookieJar.toJSON()
                )
                return true
            }
        }
        return false
    }

    private func makeProbeInput(url: String, response: HzcuRawResponse) -> HzcuProbeInput {
        let components = URLComponents(string: url)
        let host = components?.host?.lowercased() ?? ""
        let query = Dictionary(
            (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") },
            uniquingKeysWith: { first, _ in first }
        )
        let isPortal = host == HzcuEndpoints.portalHost || host == HzcuEndpoints.hostOf(client.portalBaseURL)
        return HzcuProbeInput(host: host, query: query, body: response.body, statusCode: response.statusCode, isPortalHost: isPortal)
    }

    private func diagnosis(step: Int, method: String, url: String, response: HzcuRawResponse) -> HzcuHopDiagnosis {
        let c = URLComponents(string: url)
        let path = (c?.percentEncodedPath ?? "/").replacingOccurrences(
            of: #";jsessionid=[^/?#]*"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        let keys = (c?.queryItems ?? []).map(\.name).sorted()
        let locationKeys = (URLComponents(string: response.location ?? "")?.queryItems ?? []).map(\.name).sorted()
        return HzcuHopDiagnosis(
            step: step,
            method: method,
            host: c?.host?.lowercased() ?? "",
            path: path,
            queryKeys: keys,
            statusCode: response.statusCode,
            contentType: response.contentType,
            bodyLength: response.body.utf8.count,
            locationKeys: locationKeys
        )
    }
}
