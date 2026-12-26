import Foundation

public final class Cjh52Client: @unchecked Sendable {
    public static let codeOK = 200
    public static let codeUnauthorized = 401
    public static let defaultAppCode = "6"

    private let transport: HzcuClient
    private let tokenProvider: @Sendable () -> String?
    private let appCode: String
    private let onUnauthorized: @Sendable () -> Void
    private let attachSignature: Bool

    public init(transport: HzcuClient, tokenProvider: @escaping @Sendable () -> String?, appCode: String = Cjh52Client.defaultAppCode, onUnauthorized: @escaping @Sendable () -> Void = {}, attachSignature: Bool = true) {
        self.transport = transport; self.tokenProvider = tokenProvider; self.appCode = appCode; self.onUnauthorized = onUnauthorized; self.attachSignature = attachSignature
    }

    public func post(path: String, body: JSONValue = .object([:])) async throws -> [String: JSONValue] {
        guard let token = tokenProvider(), !token.isEmpty else { throw HzcuError.loginExpired(message: "城院身份已失效") }
        var headers = ["Authorization": "Bearer \(token)", "App-Code": appCode, "platform": "H5", "lang": "zh-CN"]
        if attachSignature {
            headers.merge(Cjh52Signature.sign(path: path, bodyJSON: body.toJSONString(), appCode: appCode, timestampMillis: Int64(Date().timeIntervalSince1970 * 1_000), nonce: Cjh52Signature.randomNonce()).asDictionary) { _, new in new }
        }
        let url = path.hasPrefix("http") ? path : HzcuEndpoints.cjh52BaseURL + (path.hasPrefix("/") ? path : "/" + path)
        let raw = try await transport.send(.url(url, method: "POST", jsonBody: body, headers: headers), maxAttempts: 1)
        if raw.statusCode == Self.codeUnauthorized { onUnauthorized(); throw HzcuError.loginExpired(message: "城院身份已失效") }
        guard let envelope = try? JSONValue.parse(jsonString: raw.body).objectValue else { throw HzcuError.parse(message: "CJH52 响应无效") }
        let code = envelope["code"]?.intValue ?? raw.statusCode
        let message = envelope["msg"]?.stringValue ?? ""
        if code == Self.codeUnauthorized { onUnauthorized(); throw HzcuError.loginExpired(message: message.isEmpty ? "城院身份已失效" : message) }
        guard code == Self.codeOK else { throw HzcuError.api(code: code, message: message.isEmpty ? "CJH52 接口失败" : message) }
        return envelope
    }

    public func postForObject(path: String, body: JSONValue = .object([:])) async throws -> [String: JSONValue] {
        let result = try await post(path: path, body: body)
        return result["data"]?.objectValue ?? result
    }

    public func postForArray(path: String, body: JSONValue = .object([:])) async throws -> [[String: JSONValue]] {
        let result = try await post(path: path, body: body)
        guard let data = result["data"] else { return [] }
        if case .null = data { return [] }
        return data.arrayValue?.compactMap(\.objectValue) ?? []
    }
}
