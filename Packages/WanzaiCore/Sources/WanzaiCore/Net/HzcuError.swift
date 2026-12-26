import Foundation

public enum HzcuError: Error, Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible {
    case loginExpired(message: String, details: String? = nil)
    case api(code: Int, message: String, details: String? = nil)
    case httpStatus(statusCode: Int, sanitizedURI: String, summary: String)
    case transport(message: String = "网络请求失败", details: String? = nil)
    case requestTimeout(message: String = "请求超时", details: String? = nil)
    case parse(message: String, details: String? = nil)
    case authenticationRejected(message: String, details: String? = nil)
    case tokenSourceUnverified(chain: [String])
    case storage(op: String, code: String)

    /// Use for HTTP failures so diagnostics never retain response or query values.
    public static func httpFailure(statusCode: Int, requestURL: String, body: String) -> HzcuError {
        .httpStatus(
            statusCode: statusCode,
            sanitizedURI: Redaction.sanitizedRequestURI(requestURL),
            summary: Redaction.responseSummary(body)
        )
    }

    public var isAuthFailure: Bool {
        if case .loginExpired = self { return true }
        return false
    }

    public var isRetryable: Bool {
        switch self {
        case .transport, .requestTimeout:
            return true
        case let .httpStatus(statusCode, _, _):
            return statusCode >= 500 || statusCode == 429
        default:
            return false
        }
    }

    public var isCredentialRejected: Bool {
        switch self {
        case .loginExpired, .authenticationRejected:
            return true
        default:
            return false
        }
    }

    /// A bounded, privacy-safe message intended for user-facing presentation.
    public var userText: String {
        let candidate: String
        switch self {
        case let .loginExpired(message, _), let .api(_, message, _),
             let .transport(message, _), let .requestTimeout(message, _),
             let .parse(message, _), let .authenticationRejected(message, _):
            candidate = message
        case let .httpStatus(statusCode, sanitizedURI, _):
            candidate = "HTTP \(statusCode) \(Redaction.sanitizedRequestURI(sanitizedURI))"
        case .tokenSourceUnverified:
            candidate = "登录来源尚未验证"
        case let .storage(op, _):
            candidate = "存储操作失败：\(op)"
        }
        return String(Redaction.redact(candidate).prefix(400))
    }

    public var description: String { userText }
    public var debugDescription: String { userText }
}
