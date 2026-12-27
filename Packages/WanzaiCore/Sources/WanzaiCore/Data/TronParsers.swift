import Foundation

/// Pure parsers for learning-platform payloads.
public enum TronParsers: Sendable {
    private static func string(_ value: JSONValue?) -> String? {
        guard let value else { return nil }
        let result: String?
        switch value { case .string(let s): result = s; case .int(let n): result = String(n); case .double(let n): result = String(n); default: result = nil }
        guard let result else { return nil }; let trimmed = result.trimmingCharacters(in: .whitespacesAndNewlines); return trimmed.isEmpty ? nil : trimmed
    }
    private static func integer(_ value: JSONValue?) -> Int? {
        guard let value else { return nil }; if let n = value.intValue { return n }; if let s = value.stringValue { return Int(s) }; return nil
    }
    private static func named(_ value: JSONValue?) -> String? { string(value) ?? string(value?["name"]) }
    private static func list(_ root: JSONValue, keys: [String]) -> [JSONValue] {
        for key in keys { if let values = root[key]?.arrayValue { return values } }; return root.arrayValue ?? []
    }
    public static func parseCourses(_ root: JSONValue) -> [CampusCourse] {
        list(root, keys: ["courses", "data"]).compactMap { row in
            guard let id = integer(row["id"]), let name = string(row["name"]) else { return nil }
            let instructors = row["instructors"]?.arrayValue?.compactMap { named($0["name"]) }.joined(separator: "、") ?? ""
            return CampusCourse(id: id, name: name, courseCode: string(row["course_code"]) ?? "", teachingClass: string(row["display_name"]) ?? string(row["teachingClass"]) ?? "", department: named(row["department"]) ?? "", credit: string(row["credit"]) ?? row["credit"]?.doubleValue.map { String($0) } ?? "", teachers: instructors, semesterName: named(row["academic_year"]) ?? named(row["semester"]) ?? "")
        }
    }
    public static func parseTodos(_ root: JSONValue) -> [TodoItem] {
        var seen = Set<String>()
        return list(root, keys: ["todo_list", "todos"]).compactMap { row in
            guard let id = string(row["id"]), let title = string(row["title"]), seen.insert(id).inserted else { return nil }
            return TodoItem(id: id, source: .tronclass, title: title, subtitle: string(row["course_name"]) ?? "", deadlineLabel: string(row["end_time"]) ?? "未知截止时间", isCompleted: row["is_locked"]?.boolValue ?? false, isUrgent: false, courseID: integer(row["course_id"]))
        }
    }
    public static func parseRollcalls(_ root: JSONValue) -> [RollcallItem] {
        list(root, keys: ["rollcalls"]).compactMap { row in
            guard let id = integer(row["rollcall_id"]) ?? integer(row["id"]), let title = string(row["title"]) ?? string(row["course_title"]) else { return nil }
            return RollcallItem(id: id, courseID: integer(row["course_id"]) ?? 0, title: title, source: string(row["source"]) ?? "学在城院", status: string(row["status"]) ?? "未知", expired: row["expired"]?.boolValue ?? false, rollcallTime: string(row["rollcall_time"]) ?? "", endTime: string(row["end_time"]) ?? "", myStatus: string(row["my_status"]) ?? "未签到")
        }
    }
}
