import Foundation

public struct HzcuCasField: Sendable, CustomStringConvertible {
    public let name: String
    public let value: String
    public init(name: String, value: String) { self.name = name; self.value = value }
    public var description: String { "HzcuCasField(name: \(name), length: \(value.count))" }
}

public struct HzcuCasForm: Sendable, CustomStringConvertible {
    public let actionPath: String
    public let pageFields: [(String, String)]

    public var description: String {
        let names = pageFields.map(\.0).joined(separator: ",")
        let action = actionPath.split(separator: ";", maxSplits: 1).first.map(String.init) ?? actionPath
        return "HzcuCasForm(action: \(action), fields: [\(names)])"
    }

    public static func parse(html: String) throws -> HzcuCasForm {
        guard let formMatch = firstMatch(#"(?is)<form\b[^>]*\bid\s*=\s*(["'])fm1\1[^>]*>(.*?)</form\s*>"#, in: html),
              formMatch.count > 2 else {
            throw HzcuError.parse(message: "CAS 表单缺失")
        }
        let formTagEnd = formMatch[0].firstIndex(of: ">") ?? formMatch[0].endIndex
        let openTag = String(formMatch[0][...formTagEnd])
        let body = formMatch[2]
        guard let actionMatch = firstMatch(#"(?is)\baction\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))"#, in: openTag),
              actionMatch.count > 1 else {
            throw HzcuError.parse(message: "CAS 表单地址缺失")
        }
        let action = (actionMatch.dropFirst().first { !$0.isEmpty } ?? "").replacingOccurrences(of: "&amp;", with: "&")

        var fields: [(String, String)] = []
        var seen = Set<String>()
        let inputRegex = try NSRegularExpression(pattern: #"(?is)<input\b[^>]*>"#)
        let inputMatches = inputRegex.matches(in: body, range: NSRange(body.startIndex..., in: body))
        for match in inputMatches {
            guard let range = Range(match.range, in: body) else { continue }
            let tag = String(body[range])
            guard let nameMatch = firstMatch(#"(?is)\bname\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s/>]+))"#, in: tag) else { continue }
            let name = (nameMatch.dropFirst().first { !$0.isEmpty } ?? "").replacingOccurrences(of: "&amp;", with: "&")
            guard !name.isEmpty, !seen.contains(name) else { continue }
            seen.insert(name)
            let valueMatch = firstMatch(#"(?is)\bvalue\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s/>]+))"#, in: tag)
            let value = (valueMatch?.dropFirst().first { !$0.isEmpty } ?? "").replacingOccurrences(of: "&amp;", with: "&")
            fields.append((name, value))
        }

        let required = ["username", "password", "lt", "execution", "_eventId", "authType"]
        let missing = required.filter { !seen.contains($0) }
        guard missing.isEmpty else {
            throw HzcuError.parse(message: "CAS 表单缺少必需字段：\(missing.joined(separator: ","))")
        }
        return HzcuCasForm(actionPath: action, pageFields: fields)
    }

    private init(actionPath: String, pageFields: [(String, String)]) {
        self.actionPath = actionPath
        self.pageFields = pageFields
    }

    public func has(_ name: String) -> Bool { pageFields.contains { $0.0 == name } }
    public func value(of name: String) -> String? { pageFields.first { $0.0 == name }?.1 }

    public func submitURL(from pageURL: String) throws -> String {
        let trimmed = actionPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw HzcuError.parse(message: "CAS 表单没有 action") }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") { return trimmed }
        guard let page = URL(string: pageURL),
              let resolved = URL(string: trimmed, relativeTo: page)?.absoluteURL else {
            throw HzcuError.parse(message: "CAS 提交地址无效")
        }
        return resolved.absoluteString
    }

    public func fields(account: String, encryptedPassword: String) throws -> [String: String] {
        guard encryptedPassword.range(of: #"^[A-Za-z0-9+/]+={0,2}$"#, options: .regularExpression) != nil,
              encryptedPassword.utf8.count % 4 == 0 else {
            throw HzcuError.parse(message: "password 字段不是 Base64 密文形态，拒绝提交明文密码")
        }
        var result: [String: String] = [:]
        for (name, value) in pageFields { result[name] = value }
        result["username"] = account
        result["password"] = encryptedPassword
        return result
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else {
            return nil
        }
        return (0..<match.numberOfRanges).map { index in
            guard let range = Range(match.range(at: index), in: text) else { return "" }
            return String(text[range])
        }
    }
}
