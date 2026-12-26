import Foundation

public struct JwTimetableResult: Sendable, Equatable {
    public let slots: [ScheduleSlot]
    public let unparsed: [String]
    public let strategy: String
    public let rawLength: Int
    public let termLabel: String
    public var nothingAtAll: Bool { slots.isEmpty && unparsed.isEmpty }
    public init(slots: [ScheduleSlot], unparsed: [String], strategy: String, rawLength: Int, termLabel: String) { self.slots=slots; self.unparsed=unparsed; self.strategy=strategy; self.rawLength=rawLength; self.termLabel=termLabel }
}

public enum JwTimetableParser: Sendable {
    public static func dayPeriod(_ text: String?) -> (day: Int, start: Int, end: Int)? {
        guard let text else { return nil }
        let weekdayPattern="(?:星期|周)([一二三四五六日天1-7])"
        guard let weekday=match(weekdayPattern,in:text), let day=dayNumber(weekday) else { return nil }
        let tail=String(text[matchRange(weekdayPattern,in:text)!.upperBound...])
        guard let period=periodOnly(tail) else { return nil }
        return (day,period.start,period.end)
    }
    public static func periodOnly(_ text: String?) -> (start: Int, end: Int)? {
        guard let raw=text else { return nil }; let trimmed=raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard trimmed.count <= 6 else { return nil }
        let pattern="(?:第\\s*)?(\\d{1,2})(?:\\s*[-~至到]\\s*(\\d{1,2}))?(?:\\s*节)?"
        guard let re=try? NSRegularExpression(pattern:pattern), let m=re.firstMatch(in:trimmed,range:NSRange(trimmed.startIndex...,in:trimmed)), let a=Range(m.range(at:1),in:trimmed), let start=Int(trimmed[a]) else { return nil }
        let end: Int; if m.range(at:2).location != NSNotFound, let b=Range(m.range(at:2),in:trimmed), let n=Int(trimmed[b]) { end=n } else { end=start }
        guard (1...14).contains(start),(1...14).contains(end),start<=end else { return nil }; return (start,end)
    }
    public static func weekRange(_ text: String?) -> ClosedRange<Int>? {
        guard let text, let re=try? NSRegularExpression(pattern:"(\\d{1,2})\\s*[-~至到]\\s*(\\d{1,2})\\s*周?|第\\s*(\\d{1,2})\\s*周"), let m=re.firstMatch(in:text,range:NSRange(text.startIndex...,in:text)) else { return nil }
        let aRange=m.range(at:1).location == NSNotFound ? m.range(at:3) : m.range(at:1)
        guard let a=Range(aRange,in:text), let start=Int(text[a]) else { return nil }
        let end: Int; if m.range(at:2).location != NSNotFound, let b=Range(m.range(at:2),in:text), let n=Int(text[b]) { end=n } else { end=start }
        guard start>0,start<=end else { return nil }; return start...end
    }
    public static func parseItem(_ object: [String: JSONValue]) -> ScheduleSlot? {
        func s(_ keys:String...) -> String? { for key in keys { if let v=object[key]?.stringValue?.trimmingCharacters(in:.whitespacesAndNewlines), !v.isEmpty { return v }; if let n=object[key]?.intValue { return String(n) } }; return nil }
        let label=s("kcmc","courseName","name","课程名称")
        let combined=s("time","section","jc","classTime") ?? ""
        let dp=dayPeriod(combined) ?? dayPeriod(s("xqj","weekday","day") ?? "")
        let periods=periodOnly(s("jc","period","section") ?? "")
        guard let label, let day=dp?.day ?? s("xqj","weekday","day").flatMap(Int.init), let p=periods ?? dp.map({($0.start,$0.end)}) else { return nil }
        let weeks=weekRange(s("zcd","weeks","week") ?? "") ?? 1...20
        let id=s("id","kch","courseId") ?? "\(label)-\(day)-\(p.start)"
        return ScheduleSlot(id:id,courseID:Int(s("courseId","kch") ?? "") ?? 0,courseName:label,dayOfWeek:day,periodStart:p.start,periodEnd:p.end,weekStart:weeks.lowerBound,weekEnd:weeks.upperBound,timeLabel:combined,teacher:s("xm","teacher") ?? "",room:s("cdmc","room","address") ?? "",sourceLabel:"教务",sectionLabel:s("jc","section") ?? "")
    }
    public static func parseJSON(_ root: JSONValue?) -> JwTimetableResult {
        let object=root?.objectValue
        let data=object?["data"]?.objectValue
        let rows=object?["kbList"]?.arrayValue ?? data?["kbList"]?.arrayValue ?? root?.arrayValue ?? []
        var slots:[ScheduleSlot]=[], unparsed:[String]=[]
        for value in rows { if let o=value.objectValue, let slot=parseItem(o) { slots.append(slot) } else { unparsed.append(value.toJSONString()) } }
        return JwTimetableResult(slots:slots,unparsed:unparsed,strategy:"json",rawLength:root?.toJSONString().count ?? 0,termLabel:object?["termLabel"]?.stringValue ?? data?["termLabel"]?.stringValue ?? "")
    }
    private static func match(_ pattern:String,in text:String)->String? { guard let range=matchRange(pattern,in:text) else{return nil};return String(text[range]) }
    private static func matchRange(_ pattern:String,in text:String)->Range<String.Index>? { guard let re=try? NSRegularExpression(pattern:pattern),let m=re.firstMatch(in:text,range:NSRange(text.startIndex...,in:text)),let r=Range(m.range(at:1),in:text) else{return nil};return r }
    private static func dayNumber(_ text:String)->Int? { switch text {case "一","1":1;case "二","2":2;case "三","3":3;case "四","4":4;case "五","5":5;case "六","6":6;case "日","天","7":7;default:nil} }
}

public struct JwScore: Sendable, Equatable, Identifiable {
    public let id: String; public let courseName: String; public let credit: Double?; public let rawScore: String?; public let score: Double?; public let gradePoint: Double?; public let termLabel: String
    public init(id:String,courseName:String,credit:Double?,rawScore:String?,score:Double?,gradePoint:Double?,termLabel:String) { self.id=id;self.courseName=courseName;self.credit=credit;self.rawScore=rawScore;self.score=score;self.gradePoint=gradePoint;self.termLabel=termLabel }
}
public struct JwScoreSummary: Sendable, Equatable { public let credits:Double?;public let creditCount:Int;public let weightedScore:Double?;public let weightedGradePoint:Double?;public let excludedFromAverage:Int;public let isEmpty:Bool;public init(credits:Double?,creditCount:Int,weightedScore:Double?,weightedGradePoint:Double?,excludedFromAverage:Int,isEmpty:Bool){self.credits=credits;self.creditCount=creditCount;self.weightedScore=weightedScore;self.weightedGradePoint=weightedGradePoint;self.excludedFromAverage=excludedFromAverage;self.isEmpty=isEmpty} }
public enum JwScoreSummarizer: Sendable {
    public static func summarize(_ items: [JwScore]) -> JwScoreSummary {
        var creditSum = 0.0
        var creditCount = 0
        var scoreTimesCredit = 0.0
        var scoreCreditSum = 0.0
        var gpTimesCredit = 0.0
        var gpCreditSum = 0.0
        var excluded = 0

        for item in items {
            guard let credit = item.credit, credit.isFinite, (0...100).contains(credit) else {
                excluded += 1
                continue
            }
            creditSum += credit
            creditCount += 1

            let rawNumeric = item.rawScore.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { Double($0) }
            if let score = rawNumeric ?? item.score, score.isFinite, (0...100).contains(score) {
                scoreTimesCredit += score * credit
                scoreCreditSum += credit
            } else {
                excluded += 1
            }

            if let gp = item.gradePoint, gp.isFinite, (0...100).contains(gp) {
                gpTimesCredit += gp * credit
                gpCreditSum += credit
            }
        }

        let weightedScore = scoreCreditSum > 0 ? scoreTimesCredit / scoreCreditSum : nil
        let weightedGP = gpCreditSum > 0 ? gpTimesCredit / gpCreditSum : nil
        let empty = creditCount == 0 && weightedScore == nil && weightedGP == nil
        return JwScoreSummary(
            credits: creditCount > 0 ? creditSum : nil,
            creditCount: creditCount,
            weightedScore: weightedScore,
            weightedGradePoint: weightedGP,
            excludedFromAverage: excluded,
            isEmpty: empty
        )
    }
}
