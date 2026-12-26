import Foundation

public enum JSONValue: Sendable, Equatable, Codable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null; return }
        if let value = try? container.decode(Bool.self) { self = .bool(value); return }
        if let value = try? container.decode(Int64.self) { self = .int(value); return }
        if let value = try? container.decode(Double.self) { self = .double(value); return }
        if let value = try? container.decode(String.self) { self = .string(value); return }
        if let value = try? container.decode([JSONValue].self) { self = .array(value); return }
        if let value = try? container.decode([String: JSONValue].self) { self = .object(value); return }
        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case let .bool(value): try container.encode(value)
        case let .int(value): try container.encode(value)
        case let .double(value): try container.encode(value)
        case let .string(value): try container.encode(value)
        case let .array(value): try container.encode(value)
        case let .object(value): try container.encode(value)
        }
    }

    public var stringValue: String? { if case let .string(v) = self { v } else { nil } }
    public var int64Value: Int64? { if case let .int(v) = self { v } else { nil } }
    public var intValue: Int? { int64Value.flatMap(Int.init(exactly:)) }
    public var boolValue: Bool? { if case let .bool(v) = self { v } else { nil } }
    public var doubleValue: Double? {
        switch self { case let .double(v): v; case let .int(v): Double(v); default: nil }
    }
    public var arrayValue: [JSONValue]? { if case let .array(v) = self { v } else { nil } }
    public var objectValue: [String: JSONValue]? { if case let .object(v) = self { v } else { nil } }
    public subscript(key: String) -> JSONValue? { objectValue?[key] }

    public static func parse(data: Data) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: data)
    }

    public static func parse(jsonString: String) throws -> JSONValue {
        guard let data = jsonString.data(using: .utf8) else {
            throw DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "Invalid UTF-8 JSON"))
        }
        return try parse(data: data)
    }

    public func toJSONString() -> String {
        guard let data = try? JSONEncoder().encode(self), let text = String(data: data, encoding: .utf8) else { return "null" }
        return text
    }
}

public struct RequestIdentity: Sendable, Equatable, Hashable {
    public let ownerDigest: String
    public let generation: Int64
    public init(ownerDigest: String, generation: Int64) { self.ownerDigest = ownerDigest; self.generation = generation }
}

public struct HzcuRequest: Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public var url: String
    public var method: String
    public var fields: [String: String]?
    public var jsonBody: JSONValue?
    public var headers: [String: String]

    public init(url: String, method: String, fields: [String: String]? = nil, jsonBody: JSONValue? = nil, headers: [String: String] = [:]) {
        self.url = url; self.method = method; self.fields = fields; self.jsonBody = jsonBody; self.headers = headers
    }

    public var rateLimitKey: String {
        let sanitized = Redaction.sanitizedRequestURI(url)
        guard let components = URLComponents(string: sanitized) else { return Redaction.unknownURI }
        return components.percentEncodedPath.isEmpty ? "/" : components.percentEncodedPath
    }
    public var logShape: String { "\(method) \(Redaction.sanitizedRequestURI(url))" }
    public var description: String { logShape }
    public var debugDescription: String { logShape }

    public static func portalForm(base: String, path: String, fields: [String: String], headers: [String: String] = [:]) -> HzcuRequest {
        make(base: base, path: path, method: "POST", fields: fields, jsonBody: nil, headers: headers)
    }
    public static func portalJson(base: String, path: String, body: JSONValue, headers: [String: String] = [:]) -> HzcuRequest {
        make(base: base, path: path, method: "POST", fields: nil, jsonBody: body, headers: headers)
    }
    public static func url(_ url: String, method: String = "GET", fields: [String: String]? = nil, jsonBody: JSONValue? = nil, headers: [String: String] = [:]) -> HzcuRequest {
        HzcuRequest(url: url, method: method, fields: fields, jsonBody: jsonBody, headers: headers)
    }
    private static func make(base: String, path: String, method: String, fields: [String: String]?, jsonBody: JSONValue?, headers: [String: String]) -> HzcuRequest {
        let url = base.hasSuffix("/") ? String(base.dropLast()) + (path.hasPrefix("/") ? path : "/" + path) : base + (path.hasPrefix("/") ? path : "/" + path)
        return HzcuRequest(url: url, method: method, fields: fields, jsonBody: jsonBody, headers: headers)
    }
}

public struct HzcuRawResponse: Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let statusCode: Int
    public let body: String
    public let requestURL: String
    public let location: String?
    public let contentType: String?

    public init(statusCode: Int, body: String, requestURL: String, location: String? = nil, contentType: String? = nil) {
        self.statusCode = statusCode; self.body = body; self.requestURL = requestURL; self.location = location; self.contentType = contentType
    }
    public var isRedirect: Bool { [301, 302, 303, 307, 308].contains(statusCode) }
    public var logShape: String { "HTTP \(statusCode) \(Redaction.sanitizedRequestURI(requestURL))" }
    public var description: String { logShape }
    public var debugDescription: String { logShape }
}

public struct HzcuResponse: Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let code: Int
    public let success: Bool
    public let message: String
    public let data: JSONValue?
    public let raw: [String: JSONValue]

    public init(code: Int, success: Bool, message: String, data: JSONValue? = nil, raw: [String: JSONValue] = [:]) {
        self.code = code; self.success = success; self.message = message; self.data = data; self.raw = raw
    }
    public var asArray: [JSONValue]? { data?.arrayValue }
    public var asObject: [String: JSONValue]? { data?.objectValue }
    public var rows: [JSONValue]? { raw["rows"]?.arrayValue ?? asObject?["rows"]?.arrayValue }
    public var listPayload: [JSONValue]? { rows ?? asArray }
    public var total: Int? { asObject?["total"]?.intValue ?? raw["total"]?.intValue }
    public var description: String { "HzcuResponse code=\(code) success=\(success) messageLength=\(message.count) dataPresent=\(data == nil ? 0 : 1) rawKeyCount=\(raw.count)" }
    public var debugDescription: String { description }
}
