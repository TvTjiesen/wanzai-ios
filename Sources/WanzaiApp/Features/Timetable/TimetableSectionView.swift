import SwiftUI
import WanzaiCore

struct TimetableSectionView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(WanzaiPrefsKeys.showWeekend) private var showWeekend = false
    @State private var displayMode = 0
    @State private var selectedDay = 1
    @State private var didInitializeDay = false
    @State private var selectedSlot: ScheduleSlot?
    @State private var weekPickerPresented = false

    private let dayNames = ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
    private let periodTimes = ["08:00", "08:50", "09:50", "10:40", "11:30", "13:30", "14:20", "15:20", "16:10", "18:30", "19:20", "20:10"]

    var body: some View {
        @Bindable var graph = graph
        let weekInfo = graph.effectiveTeachingWeek
        let today = graph.currentISOWeekday()
        let activeSlots = (1...7).flatMap { graph.slots(forDay: $0, inWeek: weekInfo.week) }
        let days = showWeekend || activeSlots.contains(where: { $0.dayOfWeek >= 6 }) ? Array(1...7) : Array(1...5)
        let maxPeriod = min(12, max(1, max(10, activeSlots.map(\.periodEnd).max() ?? 10)))

        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        AiBallView(observation: graph.ballObservation, diameter: 34, statusSummary: graph.ballStatusSummary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("课表").font(.largeTitle.bold())
                            Text("\(DemoCampusData.demoTermLabel) · 第 \(weekInfo.week) 周\(weekInfo.isManual ? "（手动）" : "（自动）")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "搜索课表") { graph.searchPresented = true }
                    }
                    WanzaiGlassCard(cornerRadius: 20, padding: 10) {
                        VStack(spacing: 10) {
                            HStack(spacing: 8) {
                                Button { graph.theme.manualTeachingWeek = max(1, weekInfo.week - 1) } label: { Image(systemName: "chevron.left").frame(width: 28, height: 30) }
                                    .accessibilityLabel("上一周")
                                Button { weekPickerPresented = true } label: {
                                    Text("第 \(weekInfo.week) 周").font(.subheadline.weight(.semibold)).frame(minWidth: 68)
                                }.buttonStyle(.plain).accessibilityLabel("选择教学周")
                                Button { graph.theme.manualTeachingWeek = min(25, weekInfo.week + 1) } label: { Image(systemName: "chevron.right").frame(width: 28, height: 30) }
                                    .accessibilityLabel("下一周")
                                Spacer(minLength: 4)
                                Button { showWeekend.toggle() } label: {
                                    Text("周末").font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 6)
                                        .background(showWeekend ? AnyShapeStyle(WanzaiBrand.qingdaiTeal.opacity(0.18)) : AnyShapeStyle(.thinMaterial), in: Capsule())
                                }.buttonStyle(.plain).accessibilityLabel("显示周末")
                                Button("今天") { graph.theme.manualTeachingWeek = nil; selectedDay = today }
                                    .font(.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(weekInfo.week == DemoCampusData.demoCurrentWeek && selectedDay == today ? WanzaiBrand.qingdaiTeal.opacity(0.18) : Color.clear, in: Capsule())
                            }
                            Picker("视图模式", selection: $displayMode) {
                                Text("整周").tag(0)
                                Text("按天").tag(1)
                            }.pickerStyle(.segmented)
                        }
                    }
                    if displayMode == 0 {
                        matrixView(week: weekInfo.week, days: days, maxPeriod: maxPeriod, today: today)
                    } else {
                        daySelectorBar(week: weekInfo.week, today: today)
                        dayListView(slots: graph.slots(forDay: selectedDay, inWeek: weekInfo.week), emptyLabel: "第 \(weekInfo.week) 周\(dayNames[max(0, min(6, selectedDay - 1))])无排课")
                    }
                }
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 28)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if !didInitializeDay { selectedDay = graph.currentISOWeekday(); didInitializeDay = true } }
        .sheet(isPresented: $weekPickerPresented) {
            NavigationStack {
                VStack(spacing: 20) {
                    Button("自动（第\(DemoCampusData.demoCurrentWeek)周）") { graph.theme.manualTeachingWeek = nil; weekPickerPresented = false }
                        .buttonStyle(.borderedProminent)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                        ForEach(1...25, id: \.self) { week in
                            Button("第\(week)周") { graph.theme.manualTeachingWeek = week; weekPickerPresented = false }
                                .buttonStyle(.bordered).tint(week == weekInfo.week ? WanzaiBrand.qingdaiTeal : .secondary)
                        }
                    }
                    Spacer()
                }.padding().navigationTitle("选择教学周").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { weekPickerPresented = false } } }
            }.presentationDetents([.medium, .large])
        }
        .sheet(item: $selectedSlot) { slot in slotDetailSheet(slot) }
    }

    private func matrixView(week: Int, days: [Int], maxPeriod: Int, today: Int) -> some View {
        let slots = days.flatMap { graph.slots(forDay: $0, inWeek: week) }
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: 36)
                ForEach(days, id: \.self) { day in
                    let isToday = week == DemoCampusData.demoCurrentWeek && day == today
                    Button {
                        selectedDay = day
                        withAnimation(WanzaiMotion.springSettle) { displayMode = 1 }
                    } label: {
                        VStack(spacing: 2) {
                            Text(dayNames[day - 1]).font(.caption.weight(isToday ? .bold : .medium))
                            Text(dateNumber(for: week, day: day)).font(.caption2.monospacedDigit())
                            Capsule().fill(isToday ? WanzaiBrand.qingdaiTeal : .clear).frame(width: 20, height: 2)
                        }.frame(maxWidth: .infinity).foregroundStyle(isToday ? WanzaiBrand.qingdaiTeal : .secondary)
                    }.buttonStyle(.plain).accessibilityLabel(dayNames[day - 1])
                }
            }.padding(.bottom, 7)
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(1...maxPeriod, id: \.self) { period in
                        VStack(spacing: 1) {
                            Text(timeForPeriod(period, slots: slots)).font(.system(size: 9)).foregroundStyle(.secondary)
                            Text("\(period)").font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit()).foregroundStyle(.secondary)
                        }.frame(width: 36, height: 48)
                    }
                }
                ForEach(days, id: \.self) { day in
                    let daySlots = graph.slots(forDay: day, inWeek: week)
                    GeometryReader { proxy in
                        ZStack(alignment: .topLeading) {
                            VStack(spacing: 0) {
                                ForEach(1...maxPeriod, id: \.self) { _ in
                                    Rectangle()
                                        .fill(Color.primary.opacity(0.06))
                                        .frame(height: 0.5)
                                        .frame(maxWidth: .infinity, maxHeight: 48, alignment: .top)
                                }
                            }
                            ForEach(daySlots) { slot in
                                let start = max(1, slot.periodStart)
                                let end = min(maxPeriod, max(start, slot.periodEnd))
                                let rows = end - start + 1
                                courseBlock(slot, rows: rows)
                                    .frame(width: max(0, proxy.size.width - 2), height: CGFloat(rows) * 48 - 2)
                                    .offset(x: 1, y: CGFloat(start - 1) * 48 + 1)
                            }
                        }.frame(height: CGFloat(maxPeriod) * 48, alignment: .top)
                    }.frame(height: CGFloat(maxPeriod) * 48).frame(maxWidth: .infinity)
                }
            }
            .background(
                WanzaiBackgroundPalette.palette(for: graph.theme.backgroundPresetID).cardSurface(for: colorScheme).opacity(0.92),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.06), lineWidth: 0.7)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            HStack {
                Text("本周共 \(slots.count) 节课 · 点击色块查看详情").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("学在城院") { graph.path.append(.tronHome) }.font(.caption.weight(.medium))
            }.padding(.top, 10)
        }
    }

    private func courseBlock(_ slot: ScheduleSlot, rows: Int) -> some View {
        let style = WanzaiCoursePalette.style(for: slot.courseID, isDark: colorScheme == .dark)
        return Button { selectedSlot = slot } label: {
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 2).fill(style.spine).frame(width: 3)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(slot.courseName).font(.system(size: rows > 1 ? 11 : 10.5, weight: .semibold)).foregroundStyle(style.ink).lineLimit(rows > 1 ? 2 : 1).multilineTextAlignment(.leading)
                        if rows > 1 && proxy.size.height > 38 { Text("@\(slot.room)").font(.system(size: 9.5)).foregroundStyle(style.ink.opacity(0.78)).lineLimit(2) }
                    }.padding(.leading, 4).padding(.trailing, 2).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }.background(style.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous)).clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }.buttonStyle(WanzaiPressScaleButtonStyle()).accessibilityLabel("\(slot.courseName)，\(slot.room)，\(slot.timeLabel)")
    }

    private func daySelectorBar(week: Int, today: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { day in
                let hasClasses = !graph.slots(forDay: day, inWeek: week).isEmpty
                let selected = selectedDay == day
                Button { WanzaiHaptics.select(); selectedDay = day } label: {
                    VStack(spacing: 3) {
                        Text(dayNames[day - 1]).font(.caption.weight(selected ? .semibold : .regular))
                        Text(dateNumber(for: week, day: day)).font(.caption2.monospacedDigit())
                        Circle().fill(hasClasses ? WanzaiBrand.qingdaiTeal : .clear).frame(width: 4, height: 4)
                    }.frame(maxWidth: .infinity).padding(.vertical, 7)
                        .background(selected ? WanzaiBrand.qingdaiTeal.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(selected || (week == DemoCampusData.demoCurrentWeek && day == today) ? WanzaiBrand.qingdaiTeal : .secondary)
                }.buttonStyle(.plain).accessibilityLabel(dayNames[day - 1])
            }
        }
    }

    private func dayListView(slots: [ScheduleSlot], emptyLabel: String) -> some View {
        VStack(spacing: 12) {
            if slots.isEmpty {
                ContentUnavailableView(emptyLabel, systemImage: "calendar", description: Text("切换上方周次或星期可浏览其他课程安排。")).padding(.vertical, 36)
            } else {
                ForEach(slots) { slot in
                    Button { selectedSlot = slot } label: {
                        let style = WanzaiCoursePalette.style(for: slot.courseID, isDark: colorScheme == .dark)
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 2).fill(style.spine).frame(width: 4)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("第\(slot.periodStart)–\(slot.periodEnd)节 · \(slot.timeLabel)").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                Text(slot.courseName).font(.headline).foregroundStyle(style.ink)
                                Label(slot.room, systemImage: "mappin.and.ellipse").font(.caption).foregroundStyle(.secondary)
                                Label(slot.teacher, systemImage: "person").font(.caption).foregroundStyle(.secondary)
                            }.padding(.vertical, 10)
                            Spacer()
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12)
                            .background(style.background, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }.buttonStyle(WanzaiPressScaleButtonStyle())
                }
            }
        }
    }

    private func dateNumber(for week: Int, day: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        guard let monday = calendar.date(from: components),
              let date = calendar.date(byAdding: .day, value: (week - DemoCampusData.demoCurrentWeek) * 7 + day - 1, to: monday) else { return "—" }
        return "\(calendar.component(.day, from: date))"
    }

    private func timeForPeriod(_ period: Int, slots: [ScheduleSlot]) -> String {
        if let slot = slots.first(where: { $0.periodStart == period }) {
            let first = slot.timeLabel.split(whereSeparator: { $0 == "-" || $0 == "–" }).first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
            if !first.isEmpty { return first }
        }
        return periodTimes.indices.contains(period - 1) ? periodTimes[period - 1] : ""
    }

    private func slotDetailSheet(_ slot: ScheduleSlot) -> some View {
        let course = graph.courses.first(where: { $0.id == slot.courseID })
        return NavigationStack {
            List {
                Section("本次安排") {
                    LabeledContent("时间", value: slot.timeLabel)
                    LabeledContent("节次", value: slot.sectionLabel)
                    LabeledContent("教室", value: slot.room)
                    LabeledContent("教师", value: slot.teacher)
                    LabeledContent("周次", value: "第\(slot.weekStart)–\(slot.weekEnd)周")
                    LabeledContent("来源", value: slot.sourceLabel)
                }
                if let course {
                    Section("课程信息") {
                        LabeledContent("课程代码", value: course.courseCode)
                        LabeledContent("教学班", value: course.teachingClass)
                        LabeledContent("开课学院", value: course.department)
                        LabeledContent("学分", value: course.credit)
                        LabeledContent("学期", value: course.semesterName)
                    }
                    Section {
                        Button("打开课程详情") {
                            graph.path.append(.courseDetail(course.id))
                            selectedSlot = nil
                        }
                    }
                }
            }
            .navigationTitle(slot.courseName)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { selectedSlot = nil }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
