import SwiftUI
import WidgetKit
import WanzaiCore

struct TodayCourseEntry: TimelineEntry {
    let date: Date
    let snapshot: TodayScheduleSnapshot
}

struct TodayCourseProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayCourseEntry {
        TodayCourseEntry(date: Date(), snapshot: Self.demoSnapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayCourseEntry) -> Void) {
        completion(TodayCourseEntry(date: Date(), snapshot: Self.demoSnapshot()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayCourseEntry>) -> Void) {
        let now = Date()
        let entry = TodayCourseEntry(date: now, snapshot: Self.demoSnapshot(now: now))
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private static func demoSnapshot(now: Date = Date()) -> TodayScheduleSnapshot {
        let pending = DemoCampusData.todos.groups.flatMap(\.items).filter { !$0.isCompleted }.count
        let rollcalls = DemoCampusData.rollcalls.filter { !$0.expired }.count
        return TodayScheduleSnapshot.from(
            slots: DemoCampusData.schedule,
            week: DemoCampusData.demoCurrentWeek,
            termLabel: DemoCampusData.demoTermLabel,
            isDemo: true,
            pendingTodoCount: pending,
            activeRollcallCount: rollcalls,
            now: now
        )
    }
}

struct TodayCourseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayCourseEntry

    private let teal = Color(red: 0x2E / 255.0, green: 0x6B / 255.0, blue: 0x64 / 255.0)

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                if let first = entry.snapshot.items.first {
                    Text(first.courseName).font(.headline).lineLimit(1)
                    Text("\(first.timeLabel) · \(first.room)").font(.caption2).lineLimit(1)
                } else {
                    Text("今日无排课").font(.headline)
                    Text("待办 \(entry.snapshot.pendingTodoCount) 项").font(.caption2)
                }
            }
            .containerBackground(.clear, for: .widget)
        case .systemSmall:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("第 \(entry.snapshot.week) 周")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(teal)
                    Spacer()
                    if entry.snapshot.isDemo {
                        Text("演示").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                if let first = entry.snapshot.items.first {
                    Text(first.courseName)
                        .font(.headline)
                        .lineLimit(2)
                    Text(first.timeLabel)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(first.room)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text("今天没有排课").font(.headline)
                }
                Spacer(minLength: 0)
                Text("待办 \(entry.snapshot.pendingTodoCount) · 签到 \(entry.snapshot.activeRollcallCount)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(.fill.tertiary, for: .widget)
        default:
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("今日课表", systemImage: "calendar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(teal)
                    Spacer()
                    Text("第 \(entry.snapshot.week) 周\(entry.snapshot.isDemo ? " · 演示" : "")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if entry.snapshot.items.isEmpty {
                    Text("今天没有排课，保持节奏。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(entry.snapshot.items.prefix(3)) { item in
                        HStack(spacing: 8) {
                            Text(item.timeLabel)
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(teal)
                                .frame(width: 78, alignment: .leading)
                            Text(item.courseName)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            Text(item.room)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .containerBackground(.fill.tertiary, for: .widget)
        }
    }
}

struct TodayCourseWidget: Widget {
    let kind = "io.github.tvtjiesen.wanzai.today-courses"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayCourseProvider()) { entry in
            TodayCourseWidgetView(entry: entry)
        }
        .configurationDisplayName("今日课表")
        .description("快速查看本周课程安排与待办计数（当前为纯本地演示快照，未启用需付费证书的 App Group）。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
