import Foundation

public let sportTokenPrefix = "SPORT_API_"

public struct SztyPasted: Sendable, Equatable {
    public let token: String?
    public let userID: Int?
    public var isEmpty: Bool { token == nil && userID == nil }
    public init(token: String?, userID: Int?) { self.token = token; self.userID = userID }
}

public func parseSztyPaste(_ clip: String?) -> SztyPasted {
    guard let clip else { return SztyPasted(token: nil, userID: nil) }
    let tokenRegex = try? NSRegularExpression(pattern: "SPORT_API_[A-Za-z0-9_+/=-]+")
    let range = NSRange(clip.startIndex..<clip.endIndex, in: clip)
    let token = tokenRegex?.firstMatch(in: clip, range: range).flatMap { match -> String? in
        guard let r = Range(match.range, in: clip) else { return nil }
        let value = String(clip[r])
        return value.count > sportTokenPrefix.count ? value : nil
    }
    let userRegex = try? NSRegularExpression(pattern: "userId\"?\\s*[:=]\\s*(\\d{1,9})", options: [.caseInsensitive])
    let userID = userRegex?.firstMatch(in: clip, range: range).flatMap { match -> Int? in
        guard let r = Range(match.range(at: 1), in: clip), let value = Int(clip[r]), value > 0 else { return nil }
        return value
    }
    return SztyPasted(token: token, userID: userID)
}

public struct SztyFitnessItem: Sendable, Equatable { public let name: String; public let data: String?; public let score: Double?; public init(name: String, data: String?, score: Double?) { self.name=name; self.data=data; self.score=score } }
public struct SztyFitnessYear: Sendable, Equatable { public let seasonName: String; public let grade: Double?; public let allScore: Double?; public let level: String?; public let scoreData: [SztyFitnessItem]; public init(seasonName: String, grade: Double?, allScore: Double?, level: String?, scoreData: [SztyFitnessItem]) { self.seasonName=seasonName; self.grade=grade; self.allScore=allScore; self.level=level; self.scoreData=scoreData } }
public struct SztyRun: Sendable, Equatable { public let eventName: String?; public let totalGoal: Double?; public let values: [String: JSONValue]; public init(eventName: String?, totalGoal: Double?, values: [String: JSONValue]) { self.eventName=eventName; self.totalGoal=totalGoal; self.values=values } }
public struct SztyPeClass: Sendable, Equatable { public let classId: Int?; public let name: String?; public let week: String?; public let jc: String?; public let address: String?; public init(classId: Int?, name: String?, week: String?, jc: String?, address: String?) { self.classId=classId; self.name=name; self.week=week; self.jc=jc; self.address=address } }
public struct SztyAttendance: Sendable, Equatable { public let name: String?; public let signInType: String?; public init(name: String?, signInType: String?) { self.name=name; self.signInType=signInType } }
public struct SztyAttendanceSummary: Sendable, Equatable { public let normal: Int?; public let late: Int?; public let leave: Int?; public let absenteeism: Int?; public let headStatistics: [String: JSONValue]?; public init(normal: Int?, late: Int?, leave: Int?, absenteeism: Int?, headStatistics: [String: JSONValue]?) { self.normal=normal; self.late=late; self.leave=leave; self.absenteeism=absenteeism; self.headStatistics=headStatistics } }
public struct SztySnapshot: Sendable, Equatable { public let fitness: [SztyFitnessYear]; public let run: SztyRun?; public let peClass: SztyPeClass?; public let attendance: [SztyAttendance]; public let attendanceSummary: SztyAttendanceSummary?; public init(fitness: [SztyFitnessYear] = [], run: SztyRun? = nil, peClass: SztyPeClass? = nil, attendance: [SztyAttendance] = [], attendanceSummary: SztyAttendanceSummary? = nil) { self.fitness=fitness; self.run=run; self.peClass=peClass; self.attendance=attendance; self.attendanceSummary=attendanceSummary } }

public enum SztyParsers: Sendable {
    public static func nonEmptyString(_ value: JSONValue?) -> String? { guard let raw=value?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }; return raw }
    public static func flexibleDouble(_ value: JSONValue?) -> Double? {
        guard let value else { return nil }
        switch value { case let .double(v): return v.isFinite ? v : nil; case let .int(v): return Double(v); case let .string(s): let t=s.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, t != "缺项" else { return nil }; return Double(t); default: return nil }
    }
    public static func flexibleInt(_ value: JSONValue?) -> Int? { guard let v=flexibleDouble(value), v.isFinite, v.rounded() == v else { return nil }; return Int(exactly: v) }
    private static func object(_ root: JSONValue?) -> [String: JSONValue]? { root?.objectValue ?? root?.objectValue?["obj"]?.objectValue ?? root?.objectValue?["data"]?.objectValue }
    public static func fitnessYears(_ root: JSONValue?) -> [SztyFitnessYear] {
        let values = root?.arrayValue ?? object(root)?["obj"]?.arrayValue ?? object(root)?["data"]?.arrayValue ?? []
        return values.compactMap { item in
            guard let o=item.objectValue else { return nil }
            let details=(o["scoreData"]?.arrayValue ?? []).compactMap { d -> SztyFitnessItem? in guard let x=d.objectValue, let name=nonEmptyString(x["name"]) else { return nil }; return SztyFitnessItem(name:name,data:nonEmptyString(x["data"]),score:flexibleDouble(x["score"])) }
            return SztyFitnessYear(seasonName: nonEmptyString(o["seasonName"]) ?? nonEmptyString(o["year"]) ?? nonEmptyString(o["title"]) ?? "", grade:flexibleDouble(o["grade"]), allScore:flexibleDouble(o["allScore"]), level:nonEmptyString(o["level"]), scoreData:details)
        }
    }
    public static func run(_ root: JSONValue?) -> SztyRun? {
        let values=root?.arrayValue ?? object(root)?["obj"]?.arrayValue ?? []
        let run=values.first { $0.objectValue?["info"]?.objectValue?["eventName"]?.stringValue == "跑步" }?.objectValue
        let goal=values.first { $0.objectValue?["info"]?.objectValue?["eventName"]?.stringValue == "总目标" }?.objectValue
        guard run != nil || goal != nil else { return nil }
        return SztyRun(eventName:run?["info"]?.objectValue?["eventName"]?.stringValue,totalGoal:flexibleDouble(goal?["data"] ?? goal?["value"]),values:run ?? goal ?? [:])
    }
    public static func peClass(_ root: JSONValue?) -> SztyPeClass? {
        let obj = root?.arrayValue?.first?.objectValue
            ?? object(root)?["obj"]?.arrayValue?.first?.objectValue
            ?? object(root)?["obj"]?.objectValue
            ?? object(root)
        guard let o = obj else { return nil }
        return SztyPeClass(classId: flexibleInt(o["classId"]), name: nonEmptyString(o["name"]), week: nonEmptyString(o["week"]), jc: nonEmptyString(o["jc"]), address: nonEmptyString(o["address"]))
    }
    public static func attendance(_ root: JSONValue?) -> [SztyAttendance] { (root?.arrayValue ?? object(root)?["obj"]?.arrayValue ?? []).compactMap { item in guard let o=item.objectValue else { return nil }; return SztyAttendance(name:nonEmptyString(o["name"]),signInType:nonEmptyString(o["signInType"])) } }
    public static func attendanceSummary(_ root: JSONValue?) -> SztyAttendanceSummary? { guard let o=object(root)?["obj"]?.objectValue ?? object(root) else { return nil }; return SztyAttendanceSummary(normal:flexibleInt(o["normal"]),late:flexibleInt(o["late"]),leave:flexibleInt(o["leave"]),absenteeism:flexibleInt(o["absenteeism"]),headStatistics:o["headStatistics"]?.objectValue) }
}
