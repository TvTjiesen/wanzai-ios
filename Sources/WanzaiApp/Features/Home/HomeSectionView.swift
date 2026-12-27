import SwiftUI
import WanzaiCore

struct HomeSectionView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(WanzaiPrefsKeys.skyPreset) private var skyPresetRaw: String = SkyPresetID.auto.rawValue
    let zoomNamespace: Namespace.ID
    @State private var parallaxOffset: CGSize = .zero

    private var activeSkyPreset: SkyPresetID { SkyPresetID(rawValue: skyPresetRaw) ?? .auto }
    private var skyLook: SkyLook { SkyLook.of(activeSkyPreset) }
    private var skyInk: Color { skyLook.ink }
    private var weekInfo: (week: Int, isManual: Bool) { graph.effectiveTeachingWeek }
    private var todaySlots: [ScheduleSlot] { graph.todaySlots() }

    var body: some View {
        ZStack(alignment: .top) {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)
            HomeSkyView(
                preset: activeSkyPreset,
                height: 280,
                pullExtra: 0,
                pageBackground: WanzaiBackgroundPalette.palette(for: graph.theme.backgroundPresetID).paper(for: colorScheme)
            )
                .frame(maxWidth: .infinity, alignment: .top)
                .ignoresSafeArea(edges: .top)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    headerBar
                    heroAssembly
                    quickActionsGrid
                    activeRollcallBanner
                    summaryCardsRow
                    todayTimelineCard
                    campusRunCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .refreshable { await graph.refreshIfLive() }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            Text("柒合院")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(skyInk.opacity(0.92))
            Text(graph.isDemo ? "演示" : (graph.lastErrorMessage != nil ? "缓存回退" : "已连接"))
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(.regularMaterial, in: Capsule())
            Spacer()
            WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "搜索") {
                graph.searchPresented = true
            }
        }
    }

    private var heroAssembly: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom) {
                Text(Date.now, format: .dateTime.month().day())
                    .font(.system(size: 36, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(skyInk)
                Spacer()
                Text("第\(weekInfo.week)周\(weekInfo.isManual ? " · 手动" : "")")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(skyInk.opacity(0.85))
            }
            .offset(x: parallaxOffset.width * 0.4, y: parallaxOffset.height * 0.4)

            ZStack(alignment: .topLeading) {
                FocusGlassCardContainer(
                    cornerRadius: 38,
                    isFetching: graph.inFlightCount > 0,
                    isError: graph.lastErrorMessage != nil,
                    backingColor: WanzaiBackgroundPalette.palette(for: graph.theme.backgroundPresetID).cardSurface(for: colorScheme)
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        shoulderStatus
                        focusRow
                        heroButtons
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
                .padding(.top, 48)
                .offset(x: parallaxOffset.width * 0.25, y: parallaxOffset.height * 0.25)

                AiBallView(observation: graph.ballObservation, diameter: 96, statusSummary: graph.ballStatusSummary, onParallaxOffset: { offset in parallaxOffset = offset })
                    .padding(.leading, 14)
            }
        }
    }

    private var shoulderStatus: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                Text("此刻").font(.system(size: 12, weight: .semibold)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                Text(statusTag).font(.caption2.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(WanzaiBrand.qingdaiTeal.opacity(0.12), in: Capsule())
            }
            Text(graph.ballStatusSummary).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
        }
        .padding(.leading, 114)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .topLeading)
    }

    private struct FocusState {
        let slot: ScheduleSlot?
        let isOngoing: Bool
        let minutesRemaining: Int?
        let fraction: Double
        let allEndedToday: Bool
    }

    private var currentFocus: FocusState {
        let now = Date()
        let cal = Calendar.current
        func parseTime(_ text: Substring?) -> Date? {
            guard let text else { return nil }
            let comps = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
            guard comps.count >= 2, let h = Int(comps[0]), let m = Int(comps[1]) else { return nil }
            return cal.date(bySettingHour: h, minute: m, second: 0, of: now)
        }
        var upcoming: (ScheduleSlot, Date)?
        for slot in todaySlots {
            let parts = slot.timeLabel.split(whereSeparator: { $0 == "-" || $0 == "–" })
            guard let start = parseTime(parts.first) else { continue }
            let end = parts.count >= 2 ? parseTime(parts[1]) : start.addingTimeInterval(90 * 60)
            if let end, now >= start && now < end {
                let total = max(60, end.timeIntervalSince(start))
                let rem = max(0, Int(ceil(end.timeIntervalSince(now) / 60)))
                let frac = min(1, max(0, now.timeIntervalSince(start) / total))
                return FocusState(slot: slot, isOngoing: true, minutesRemaining: rem, fraction: frac, allEndedToday: false)
            }
            if now < start {
                if upcoming == nil || start < upcoming!.1 {
                    upcoming = (slot, start)
                }
            }
        }
        if let (slot, start) = upcoming {
            let mins = max(1, Int(ceil(start.timeIntervalSince(now) / 60)))
            let frac = mins <= 60 ? Double(60 - mins) / 60.0 : -1
            return FocusState(slot: slot, isOngoing: false, minutesRemaining: mins, fraction: frac, allEndedToday: false)
        }
        return FocusState(slot: nil, isOngoing: false, minutesRemaining: nil, fraction: -1, allEndedToday: !todaySlots.isEmpty)
    }

    private var statusTag: String {
        if graph.inFlightCount > 0 { return "读取中" }
        if graph.lastErrorMessage != nil { return "异常" }
        let focus = currentFocus
        if focus.isOngoing { return "上课中" }
        if focus.slot != nil { return "下一节" }
        if focus.allEndedToday { return "已下课" }
        return "今日无课"
    }

    private var focusRow: some View {
        let focus = currentFocus
        let slot = focus.slot
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(slot?.courseName ?? (focus.allEndedToday ? "今日课程已结束" : "今天没有排课"))
                    .font(.system(size: 20, weight: .semibold)).lineLimit(2)
                if let slot {
                    Text("\(slot.sectionLabel) · \(slot.room) · \(slot.timeLabel) · \(slot.teacher)")
                        .font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(2)
                } else {
                    Text(focus.allEndedToday ? "好好休息，或看看明天的课程与待办。" : "保持节奏，处理待办与复习。")
                        .font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(2)
                }
                if let rollcall = graph.rollcalls.first(where: { !$0.expired }), !rollcall.endTime.isEmpty {
                    Text("签到进行中 · 截止 \(rollcall.endTime)").font(.caption2.weight(.medium)).foregroundStyle(WanzaiBrand.qingdaiTeal).lineLimit(1)
                } else if graph.rollcalls.first(where: { !$0.expired }) != nil {
                    Text("签到进行中").font(.caption2.weight(.medium)).foregroundStyle(WanzaiBrand.qingdaiTeal).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if let minutes = focus.minutesRemaining {
                CountdownRingView(minutes: minutes, fraction: focus.fraction, trackColor: WanzaiBrand.qingdaiTeal.opacity(0.16), accentColor: WanzaiBrand.qingdaiTeal)
            }
        }
    }

    private var heroButtons: some View {
        HStack(spacing: 10) {
            Button { graph.selectedTab = .timetable } label: {
                Text("看课表").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(WanzaiBrand.qingdaiTeal, in: Capsule()).foregroundStyle(.white)
            }
            Button { graph.path.append(.rollcall) } label: {
                Text("签到").font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(graph.activeRollcallCount > 0 ? Color(hex: 0xD97862) : WanzaiBrand.qingdaiTeal, in: Capsule()).foregroundStyle(.white)
            }
        }.buttonStyle(.plain)
    }

    private var quickActionsGrid: some View {
        let actions = Array(graph.theme.homeQuickActions.prefix(4))
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
            ForEach(actions, id: \.self) { id in
                if let spec = HomeQuickActionCatalog.all.first(where: { $0.id == id }) {
                    Button { WanzaiHaptics.tap(); graph.openQuickAction(id: spec.id) } label: {
                        VStack(spacing: 7) {
                            Image(systemName: spec.symbolName).font(.system(size: 19, weight: .medium)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                                .frame(width: 38, height: 38).background(WanzaiBrand.qingdaiTeal.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            Text(spec.title).font(.caption.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 82)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.22)))
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder private var activeRollcallBanner: some View {
        if graph.activeRollcallCount > 0 {
            Button { graph.path.append(.rollcall) } label: {
                Label("有 \(graph.activeRollcallCount) 项签到进行中，立即查看", systemImage: "person.badge.clock")
                    .font(.subheadline.weight(.medium)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                    .background(WanzaiBrand.qingdaiTeal.opacity(0.10), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }.buttonStyle(.plain)
        }
    }

    private var summaryCardsRow: some View {
        HStack(spacing: 12) {
            Button { WanzaiHaptics.tap(); graph.path.append(.todoBoard) } label: {
                WanzaiGlassCard(cornerRadius: 24, padding: 16, interactive: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("待办", systemImage: "checklist").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text("\(graph.pendingTodoCount)").font(.title.bold()).foregroundStyle(.primary)
                        Text("跨源任务看板").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }.buttonStyle(WanzaiPressScaleButtonStyle()).accessibilityIdentifier("card-todos").matchedTransitionSource(id: "card-todos", in: zoomNamespace)
            Button { WanzaiHaptics.tap(); graph.path.append(.rollcall) } label: {
                WanzaiGlassCard(cornerRadius: 24, padding: 16, interactive: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("签到", systemImage: "person.badge.clock").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        Text("\(graph.activeRollcallCount)").font(.title.bold()).foregroundStyle(graph.activeRollcallCount > 0 ? WanzaiBrand.qingdaiTeal : .primary)
                        Text(graph.activeRollcallCount > 0 ? "进行中可签到" : "暂无进行中签到").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }.buttonStyle(WanzaiPressScaleButtonStyle()).accessibilityIdentifier("card-rollcall").matchedTransitionSource(id: "card-rollcall", in: zoomNamespace)
        }
    }

    private var todayTimelineCard: some View {
        WanzaiGlassCard(cornerRadius: 24, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("今日日程").font(.headline)
                    Spacer()
                    Button("看整周") { graph.selectedTab = .timetable }.font(.caption.weight(.medium))
                }
                if todaySlots.isEmpty {
                    Text("今日无剩余课程").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ForEach(todaySlots) { slot in
                        Button { graph.path.append(.courseDetail(slot.courseID)) } label: {
                            let style = WanzaiCoursePalette.style(for: slot.courseID, isDark: colorScheme == .dark)
                            HStack(spacing: 12) {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(slot.sectionLabel).font(.caption2.weight(.semibold)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                                    Text(slot.timeLabel).font(.caption2).foregroundStyle(.secondary)
                                }.frame(width: 82, alignment: .trailing)
                                RoundedRectangle(cornerRadius: 1.5).fill(style.spine).frame(width: 3, height: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(slot.courseName).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                    Text("\(slot.room) · \(slot.teacher)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                            }.padding(.vertical, 4)
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var campusRunCard: some View {
        Button { graph.path.append(.szty) } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.run").font(.system(size: 18, weight: .semibold)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                    .frame(width: 42, height: 42).background(WanzaiBrand.qingdaiTeal.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text("校园跑 / 数智体育").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(graph.isDemo ? "演示数据" : "点击查看校园跑与体测记录").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }.padding(14).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }.buttonStyle(.plain)
    }
}
