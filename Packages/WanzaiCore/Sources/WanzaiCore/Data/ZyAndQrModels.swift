import Foundation

public enum ZyFirstLoginSync: Sendable {
    public static let baseURL = "https://livemobileapp.hzcu.edu.cn"
    public static let tenantCode = "21"
    public static let loginURL = "https://livemobileapp.hzcu.edu.cn/#/pages/liveCourse/index?tenant_code=21"

    public static func shouldPromptAfterLogin(demoMode: Bool, skipped: Bool, alreadyPrompted: Bool) -> Bool {
        !demoMode && !skipped && !alreadyPrompted
    }
}

public enum ZyReplayURLs: Sendable {
    /// Builds `https://livemobileapp.hzcu.edu.cn/#/pages/detail/detail2?course_id=...&sub_id=...&tenant_code=21`.
    public static func detail(courseID: String, subID: String) -> String {
        let encodedCourse = encodeQuery(courseID)
        let encodedSub = encodeQuery(subID)
        return "\(ZyFirstLoginSync.baseURL)/#/pages/detail/detail2?course_id=\(encodedCourse)&sub_id=\(encodedSub)&tenant_code=\(ZyFirstLoginSync.tenantCode)"
    }

    private static func encodeQuery(_ value: String) -> String {
        value.addingPercentEncoding(
            withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        ) ?? ""
    }
}

public enum QrPayloadParser: Sendable {
    public static func extract(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let json = try? JSONValue.parse(jsonString: trimmed), case let .object(object) = json {
            guard let result = object["scan_code"]?.objectValue?["scan_result"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !result.isEmpty else {
                return nil
            }
            return result
        }
        return trimmed
    }

    /// True for JSON containing `scan_code.scan_result` or non-JSON raw strings; false for unrelated valid JSON.
    public static func looksLikeRollcallCode(_ raw: String?) -> Bool {
        guard let raw else { return false }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if let json = try? JSONValue.parse(jsonString: trimmed), case let .object(object) = json {
            guard let result = object["scan_code"]?.objectValue?["scan_result"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                return false
            }
            return !result.isEmpty
        }
        return true
    }
}
