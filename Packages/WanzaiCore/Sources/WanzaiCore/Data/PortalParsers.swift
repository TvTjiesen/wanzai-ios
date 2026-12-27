import Foundation

/// Pure parsers for portal response payloads.
public enum PortalParsers: Sendable {
    private static func text(_ value: JSONValue?) -> String? {
        guard let value, let raw = value.stringValue else { return nil }
        let result = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }
    private static func integer(_ value: JSONValue?) -> Int? {
        if let value { if let number = value.intValue { return number }; if let string = value.stringValue { return Int(string) } }
        return nil
    }
    private static func fields(_ row: JSONValue) -> [String: JSONValue] { row.objectValue ?? [:] }
    private static func app(_ row: JSONValue, category: String) -> PortalAppEntry? {
        let f = fields(row)
        guard let id = integer(f["id"]), let name = text(f["app_name"]), text(f["app_url"]) != nil else { return nil }
        let symbol: String
        if name.contains("课表") { symbol = "calendar" }
        else if name.contains("教务") { symbol = "graduationcap" }
        else if name.contains("图书") || name.contains("课程") { symbol = "books.vertical" }
        else if name.contains("邮件") || name.contains("消息") { symbol = "envelope" }
        else { symbol = "globe" }
        return PortalAppEntry(id: id, name: name, category: category, symbolName: symbol, subtitle: text(f["app_introduction"]) ?? "", isNative: false, routeKey: nil)
    }

    public static func parseCatalog(_ response: HzcuResponse) -> [PortalAppGroup] {
        (response.data?.arrayValue ?? []).map { row in
            let f = fields(row)
            let groupName = text(f["groupname"]) ?? ""
            let apps = (f["appinfolist"]?.arrayValue ?? []).compactMap { app($0, category: groupName) }
            return PortalAppGroup(id: integer(f["id"]).map(String.init) ?? "-1", title: groupName, apps: apps)
        }
    }
    public static func parseFrequentApps(_ response: HzcuResponse) -> [PortalAppEntry] {
        (response.data?.arrayValue ?? []).compactMap { app($0, category: "常用应用") }
    }
    public static func parseSearchRows(_ response: HzcuResponse) -> [PortalAppEntry] {
        (response.rows ?? []).compactMap { app($0, category: "搜索结果") }
    }
    public static func parseUnreadCount(_ response: HzcuResponse) -> Int? {
        if let value = response.data, let n = integer(value), n >= 0 { return n }
        let keys = ["noread", "noRead", "count", "total", "messagecount"]
        for object in [response.data?.objectValue, response.raw] {
            guard let object else { continue }
            for key in keys { if let n = integer(object[key]), n >= 0 { return n } }
        }
        return nil
    }
    public static func parseTodoCounts(_ response: HzcuResponse) -> (pending: Int?, applied: Int?, finished: Int?) {
        let f = response.data?.objectValue ?? [:]
        return (integer(f["countmyprehandle"]), integer(f["countmyrequestbill"]), integer(f["countmyhandled"]))
    }
    public static func parseNewsGroups(_ response: HzcuResponse) -> [(id: String, name: String, dataID: Int?)] {
        (response.data?.arrayValue ?? []).compactMap { row in
            let f = fields(row); guard let name = text(f["newsgroup"]) else { return nil }
            let id = text(f["id"]) ?? integer(f["id"]).map(String.init) ?? name
            return (id, name, integer(f["dataid"]))
        }
    }
    public static func parseNewsList(_ response: HzcuResponse, category: String = "校园资讯") -> [PortalNewsItem] {
        (response.data?.arrayValue ?? []).compactMap { row in
            let f = fields(row); guard let title = text(f["title"]) else { return nil }
            return PortalNewsItem(id: text(f["id"]) ?? integer(f["id"]).map(String.init) ?? title, title: title, summary: text(f["linktitle"]) ?? text(f["blink"]) ?? "", source: "校园门户", timeLabel: text(f["createdate"]) ?? "", isUnread: false, category: category)
        }
    }
    public static func parseMessageGroups(_ response: HzcuResponse) -> [(name: String, unread: Int, isRead: Bool?)] {
        (response.data?.arrayValue ?? []).compactMap { row in
            let f = fields(row); guard let name = text(f["messagegroup"]) else { return nil }
            return (name, max(0, integer(f["noread"]) ?? 0), f["isread"]?.boolValue)
        }
    }
    public static func parseMessageRows(_ response: HzcuResponse) -> [PortalMessageItem] {
        (response.rows ?? []).compactMap { row in
            let f = fields(row); guard let title = text(f["title"]), let id = text(f["id"]) ?? integer(f["id"]).map(String.init) else { return nil }
            return PortalMessageItem(id: id, title: title, summary: text(f["message"]) ?? "", source: "门户消息", timeLabel: text(f["createdate"]) ?? "", isUnread: !(f["isread"]?.boolValue ?? true), category: text(f["messagegroup"]) ?? "")
        }
    }
    public static func parseBroadcasts(_ response: HzcuResponse) -> [PortalBroadcastItem] {
        (response.rows ?? response.data?.arrayValue ?? []).compactMap { row in
            let f = fields(row); guard let title = text(f["title"]), let id = text(f["id"]) ?? integer(f["id"]).map(String.init) else { return nil }
            return PortalBroadcastItem(id: id, title: title, summary: text(f["content"]) ?? text(f["summary"]) ?? text(f["message"]) ?? "", source: text(f["deptname"]) ?? text(f["source"]) ?? "校内广播", timeLabel: text(f["publishtime"]) ?? text(f["createdate"]) ?? "", isUnread: !(f["isread"]?.boolValue ?? true), category: text(f["typename"]) ?? text(f["category"]) ?? "公告")
        }
    }
    public static func parseHexColor(_ raw: String?) -> UInt32? {
        guard let raw else { return nil }; let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard value.count == 6 || value.count == 8, let parsed = UInt32(value, radix: 16) else { return nil }
        return value.count == 6 ? (0xFF000000 | parsed) : parsed
    }
    public static func hasMoreByReturnedCount(returned: Int, pageSize: Int) -> Bool { returned >= pageSize }
}
