import SwiftUI
import WanzaiCore

struct TimetableSectionView: View {
    @Environment(AppGraph.self) private var graph
    @State private var displayMode = 0
    @State private var selectedDay = 1
    @State private var didInitializeDay = false
    @State private var selectedCourse: CampusCourse?

    private let dayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]

    var body: some View {
        @Bindable var graph = graph
        let weekInfo = graph.effectiveTeachingWeek

        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("课表").font(.largeTitle.bold())
                            Text("\(DemoCampusData.demoTermLabel) · 第 \(weekInfo.week) 周\(weekInfo.isManual ? "（手动）" : "（自动）")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "搜索课表") {
                            graph.searchPresented = true
                        }
                    }

                    Picker("视图模式", selection: $displayMode) {
                        Text("按天").tag(0)
                        Text("整周").tag(1)
                    }
                    .pickerStyle(.segmented)

                    weekSelectorBar

                    if displayMode == 0 {
                        daySelectorBar(week: weekInfo.week)
                        dayListView(
                            slots: graph.slots(forDay: selectedDay, inWeek: weekInfo.week),
                            emptyLabel: "第 \(weekInfo.week) 周\(dayNames[max(0, min(6, selectedDay - 1))])无排课"
                        )
                    } else {
                        weekOverviewView(week: weekInfo.week)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if !didInitializeDay {
                selectedDay = graph.currentISOWeekday()
                didInitializeDay = true
            }
        }
        .sheet(item: $selectedCourse) { course in
            NavigationStack {
                List {
                    Section("课程信息") {
                        LabeledContent("课程代码", value: course.courseCode)
                        LabeledContent("教学班", value: course.teachingClass)
                        LabeledContent("开课学院", value: course.department)
                        LabeledContent("学分", value: course.credit)
                        LabeledContent("教师", value: course.teachers)
                        LabeledContent("学期", value: course.semesterName)
                    }
                }
                .navigationTitle(course.name)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { selectedCourse = nil }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var weekSelectorBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    graph.theme.manualTeachingWeek = nil
                } label: {
                    WanzaiStatusBadge(
                        text: "自动（第\(DemoCampusData.demoCurrentWeek)周）",
                        tint: graph.theme.manualTeachingWeek == nil ? WanzaiBrand.qingdaiTeal : .secondary
                    )
                }
                .buttonStyle(.plain)

                ForEach(1...25, id: \.self) { week in
                    Button {
                        WanzaiHaptics.select()
                        graph.theme.manualTeachingWeek = week
                    } label: {
                        Text("\(week)")
                            .font(.caption.weight(.semibold))
                            .frame(width: 30, height: 30)
                            .background(
                                graph.effectiveTeachingWeek.week == week ? WanzaiBrand.qingdaiTeal.opacity(0.2) : .clear,
                                in: Circle()
                            )
                            .foregroundStyle(graph.effectiveTeachingWeek.week == week ? WanzaiBrand.qingdaiTeal : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func daySelectorBar(week: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { day in
                let hasClasses = !graph.slots(forDay: day, inWeek: week).isEmpty
                let isSelected = selectedDay == day
                Button {
                    WanzaiHaptics.select()
                    selectedDay = day
                } label: {
                    VStack(spacing: 4) {
                        Text(dayNames[day - 1])
                            .font(.caption.weight(isSelected ? .semibold : .regular))
                        Circle()
                            .fill(hasClasses ? WanzaiBrand.qingdaiTeal : .clear)
                            .frame(width: 4, height: 4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        isSelected ? WanzaiBrand.qingdaiTeal.opacity(0.18) : .clear,
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .foregroundStyle(isSelected ? WanzaiBrand.qingdaiTeal : .secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func dayListView(slots: [ScheduleSlot], emptyLabel: String) -> some View {
        VStack(spacing: 12) {
            if slots.isEmpty {
                ContentUnavailableView(emptyLabel, systemImage: "calendar", description: Text("切换上方周次或星期可浏览其他课程安排。"))
                    .padding(.vertical, 36)
            } else {
                ForEach(slots) { slot in
                    slotCard(slot)
                }
            }
        }
    }

    private func weekOverviewView(week: Int) -> some View {
        let activeDays = (1...7).filter { !graph.slots(forDay: $0, inWeek: week).isEmpty }
        return VStack(alignment: .leading, spacing: 14) {
            if activeDays.isEmpty {
                ContentUnavailableView("第 \(week) 周暂无排课", systemImage: "calendar", description: Text("可切换上方教学周查看其他周次。"))
                    .padding(.vertical, 36)
            } else {
                ForEach(activeDays, id: \.self) { day in
                    let slots = graph.slots(forDay: day, inWeek: week)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(dayNames[day - 1])
                            .font(.headline)
                            .foregroundStyle(WanzaiBrand.qingdaiTeal)
                        ForEach(slots) { slot in
                            slotCard(slot)
                        }
                    }
                }
            }
            if let p1 = SchoolPeriods.period(number: 1), let p11 = SchoolPeriods.period(number: 11) {
                Text("作息参考：第1节 \(p1.start ?? "—") 起 · 第11节 \(p11.end ?? "—") 止")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
    }

    private func slotCard(_ slot: ScheduleSlot) -> some View {
        Button {
            selectedCourse = graph.courses.first(where: { $0.id == slot.courseID })
        } label: {
            WanzaiGlassCard(cornerRadius: 20, padding: 14, interactive: true) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(slot.courseName).font(.headline).foregroundStyle(.primary)
                        Spacer()
                        Text(slot.timeLabel).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        Label(slot.room, systemImage: "mappin.and.ellipse")
                        Label(slot.teacher, systemImage: "person")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    Text("\(slot.sectionLabel) · \(slot.weekStart)–\(slot.weekEnd)周 · \(slot.sourceLabel)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(WanzaiPressScaleButtonStyle())
    }
}
