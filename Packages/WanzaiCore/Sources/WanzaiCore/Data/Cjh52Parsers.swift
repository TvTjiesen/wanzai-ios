import Foundation

public struct Cjh52Entry: Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let timeLabel: String
    public let category: String
    public init(id: String, title: String, subtitle: String, timeLabel: String, category: String) {
        self.id = id; self.title = title; self.subtitle = subtitle; self.timeLabel = timeLabel; self.category = category
    }
}

public enum Cjh52Parsers: Sendable {
    private static func value(_ object: [String: JSONValue], _ keys: [String]) -> String? {
        for key in keys {
            guard let item = object[key] else { continue }
            let text: String?
            switch item { case .string(let s): text = s; case .int(let n): text = String(n); default: text = nil }
            if let text { let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines); if !trimmed.isEmpty { return trimmed } }
        }
        return nil
    }
    public static func parseEntries(_ items: [JSONValue], category: String) -> [Cjh52Entry] {
        items.enumerated().compactMap { index, item in
            let object = item.objectValue ?? [:]
            guard let title = value(object, ["title", "name", "activityName", "noticeTitle"]) else { return nil }
            return Cjh52Entry(id: value(object, ["id"]) ?? String(index) + ":" + title, title: title, subtitle: value(object, ["subtitle", "address", "department", "content"]) ?? "", timeLabel: value(object, ["timeLabel", "startTime", "createTime", "publishTime"]) ?? "", category: category)
        }
    }
}
