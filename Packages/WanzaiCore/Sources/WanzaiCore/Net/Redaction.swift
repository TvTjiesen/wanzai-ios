import Foundation

/// Single redaction entry point for logs, errors, and diagnostic summaries.
public enum Redaction: Sendable {
    public static let hidden = "<已隐藏>"
    public static let hiddenURL = "<已隐藏 URL>"
    public static let unknownURI = "<未知 URI>"

    private static let commonKeys = [
        "code", "status", "success", "message", "msg", "data", "result", "items", "rows"
    ]

    /// Keeps only `scheme://host[:port]/path`, stripping `;jsessionid=...`, query, fragment, and userinfo.
    public static func sanitizedRequestURI(_ uri: String?) -> String {
        guard let uri, !uri.isEmpty else { return unknownURI }
        let stripped = uri.replacingOccurrences(
            of: #";jsessionid=[^/?#]*"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        if var components = URLComponents(string: stripped),
           let scheme = components.scheme,
           let host = components.host {
            components.query = nil
            components.fragment = nil
            components.user = nil
            components.password = nil
            return "\(scheme)://\(host)\(components.port.map { ":\($0)" } ?? "")\(components.percentEncodedPath)"
        }
        return tolerantSanitize(uri)
    }

    private static func tolerantSanitize(_ uri: String) -> String {
        guard let schemeRange = uri.range(of: "://"), schemeRange.lowerBound > uri.startIndex else {
            return hiddenURL
        }
        let scheme = String(uri[..<schemeRange.lowerBound])
        let rest = String(uri[schemeRange.upperBound...])
        let authorityEnd = rest.firstIndex { $0 == "/" || $0 == "?" || $0 == "#" } ?? rest.endIndex
        var authority = String(rest[..<authorityEnd])
        if let atIndex = authority.lastIndex(of: "@") {
            authority = String(authority[rest.index(after: atIndex)...])
        }
        guard !authority.isEmpty else { return hiddenURL }

        var path = String(rest[authorityEnd...])
        if let cut = path.firstIndex(where: { $0 == "?" || $0 == "#" }) {
            path = String(path[..<cut])
        }
        path = path.replacingOccurrences(
            of: #";jsessionid=[^/?#]*"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        return "\(scheme)://\(authority)\(path)"
    }

    /// URL sanitization MUST happen first, then header values, then credential fields (stopping at `&`).
    public static func redact(_ value: String) -> String {
        var result = replaceMatches(in: value, pattern: #"https?://[^\s]+"#, options: [.caseInsensitive]) { match in
            sanitizedRequestURI(match)
        }
        result = replaceMatches(
            in: result,
            pattern: #"(?i)(authorization|proxy-authorization|cookie|set-cookie)\s*[:=]\s*[^\r\n]+"#,
            options: []
        ) { match in
            let key = match.split(whereSeparator: { $0 == ":" || $0 == "=" }).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? "header"
            return "\(key)=\(hidden)"
        }
        result = replaceMatches(
            in: result,
            pattern: #"(?i)(password|passwd|token|ticket|synjones-auth|iplanetdirectorypro|jsessionid)\s*[:=]\s*[^;,\s&]+"#,
            options: []
        ) { match in
            let key = match.split(whereSeparator: { $0 == ":" || $0 == "=" }).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? "field"
            return "\(key)=\(hidden)"
        }
        return result
    }

    private static func replaceMatches(
        in text: String,
        pattern: String,
        options: NSRegularExpression.Options,
        transform: (String) -> String
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return text }
        let nsText = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsText.length))
        guard !matches.isEmpty else { return text }
        let mutable = NSMutableString(string: text)
        for match in matches.reversed() {
            let matchedString = nsText.substring(with: match.range)
            mutable.replaceCharacters(in: match.range, with: transform(matchedString))
        }
        return mutable as String
    }

    public static func looksLikeHTML(_ body: String) -> Bool {
        let normalized = body.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.hasPrefix("<!doctype html") ||
            normalized.hasPrefix("<html") ||
            normalized.contains("<body") ||
            normalized.contains("<form")
    }

    public static func responseSummary(_ body: String) -> String {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "<空响应>" }
        // HTML MUST be checked before JSON parsing.
        if looksLikeHTML(trimmed) { return "<HTML响应；长度=\(trimmed.count)>" }
        guard let data = trimmed.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return "<文本响应；长度=\(trimmed.count)>"
        }
        if let dict = object as? [String: Any] {
            let found = commonKeys.filter { dict[$0] != nil }
            let fieldsText = found.isEmpty ? "无" : found.joined(separator: ",")
            return "<JSON对象；字段数=\(dict.count)；常见字段=\(fieldsText)>"
        }
        if let array = object as? [Any] {
            return "<JSON数组；条目数=\(array.count)>"
        }
        if let str = object as? String {
            return "<JSON字符串；长度=\(str.count)>"
        }
        return "<JSON标量>"
    }

    public static func bodyIndicatesAuthenticationFailure(_ body: String) -> Bool {
        let lower = body.lowercased()
        return ["authserver", "统一身份认证", "cas/login", "410 gone", "synjones-auth", "登录超时"]
            .contains { lower.contains($0.lowercased()) }
    }

    public static func locationIndicatesAuthenticationFailure(_ location: String?) -> Bool {
        guard let location else { return false }
        let lower = location.lowercased()
        return ["ca.hzcu.edu.cn/cas/login", "authserver", "/cas/login", "login?service="].contains { lower.contains($0) }
    }
}
