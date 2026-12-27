import SwiftUI
import WanzaiCore

struct HomeSectionView: View {
    @Environment(AppGraph.self) private var graph
    let zoomNamespace: Namespace.ID
    @State private var parallaxOffset: CGSize = .zero

    var body: some View {
        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headerBar
                    nowFocusCard
                    quickActionsGrid
                    summaryCardsRow
                    todayTimelineCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .refreshable {
                await graph.refreshIfLive()
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("你好，\(graph.isDemo ? DemoCampusData.studentName : "同学")")
                    .font(.largeTitle.bold())
                HStack(spacing: 8) {
                    let weekInfo = graph.effectiveTeachingWeek
                    WanzaiStatusBadge(
                        text: "第 \(weekInfo.week) 周\(weekInfo.isManual ? " · 手动" : "")",
                        tint: WanzaiBrand.qingdaiTeal
                    )
                    if graph.isDemo {
                        WanzaiStatusBadge(text: "演示", tint: .secondary)
                    } else if graph.lastErrorMessage != nil {
                        WanzaiStatusBadge(text: "缓存回退", tint: Color(hex: 0xD8AE68))
                    } else {
                        WanzaiStatusBadge(text: "已连接", tint: WanzaiBrand.qingdaiTeal)
                    }
                }
            }
            Spacer()
            WanzaiGlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "搜索") {
                        graph.searchPresented = true
                    }
                    WanzaiFloatingActionCircle(systemImage: "gearshape", accessibilityLabel: "设置") {
                        graph.settingsPresented = true
                    }
                }
            }
        }
    }

    private var nowFocusCard: some View {
        WanzaiGlassCard(cornerRadius: 28, padding: 18) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("此刻", systemImage: "sparkles")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WanzaiBrand.qingdaiTeal)
                    if let nextClass = graph.todaySlots().first {
                        Text(nextClass.courseName)
                            .font(.title3.weight(.semibold))
                        Text("\(nextClass.timeLabel) · \(nextClass.room)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("今天没有排课")
                            .font(.title3.weight(.semibold))
                        Text("保持节奏，处理待办与复习。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text(graph.ballStatusSummary)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .offset(parallaxOffset)
                Spacer(minLength: 4)
                AiBallView(
                    observation: graph.ballObservation,
                    diameter: 56,
                    statusSummary: graph.ballStatusSummary,
                    onParallaxOffset: { offset in
                        parallaxOffset = offset
                    }
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var quickActionsGrid: some View {
        let actions = Array(graph.theme.homeQuickActions.prefix(4))
        return WanzaiGlassGroup(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(actions, id: \.self) { id in
                    if let spec = HomeQuickActionCatalog.all.first(where: { $0.id == id }) {
                        Button {
                            WanzaiHaptics.tap()
                            graph.openQuickAction(id: spec.id)
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: spec.symbolName)
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(WanzaiBrand.qingdaiTeal)
                                Text(spec.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 74)
                            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                        .buttonStyle(WanzaiPressScaleButtonStyle())
                    }
                }
            }
        }
    }

    private var summaryCardsRow: some View {
        HStack(spacing: 12) {
            Button {
                WanzaiHaptics.tap()
                graph.path.append(.todoBoard)
            } label: {
                WanzaiGlassCard(cornerRadius: 24, padding: 16, interactive: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("待办", systemImage: "checklist")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("\(graph.pendingTodoCount)")
                            .font(.title.bold())
                            .foregroundStyle(.primary)
                        Text("跨源任务看板")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(WanzaiPressScaleButtonStyle())
            .accessibilityIdentifier("card-todos")
            .matchedTransitionSource(id: "card-todos", in: zoomNamespace)

            Button {
                WanzaiHaptics.tap()
                graph.path.append(.rollcall)
            } label: {
                WanzaiGlassCard(cornerRadius: 24, padding: 16, interactive: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("签到", systemImage: "person.badge.clock")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("\(graph.activeRollcallCount)")
                            .font(.title.bold())
                            .foregroundStyle(graph.activeRollcallCount > 0 ? WanzaiBrand.qingdaiTeal : .primary)
                        Text(graph.activeRollcallCount > 0 ? "进行中可签到" : "暂无进行中签到")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(WanzaiPressScaleButtonStyle())
            .accessibilityIdentifier("card-rollcall")
            .matchedTransitionSource(id: "card-rollcall", in: zoomNamespace)
        }
    }

    private var todayTimelineCard: some View {
        let slots = graph.todaySlots()
        return WanzaiGlassCard(cornerRadius: 24, padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("今日日程")
                        .font(.headline)
                    Spacer()
                    Button("全部课表") {
                        graph.selectedTab = .timetable
                    }
                    .font(.caption.weight(.medium))
                }
                if slots.isEmpty {
                    Text("今日无课程安排")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(slots) { slot in
                        Button {
                            graph.path.append(.courseDetail(slot.courseID))
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(slot.sectionLabel)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(WanzaiBrand.qingdaiTeal)
                                    Text(slot.timeLabel)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(width: 82, alignment: .trailing)
                                Rectangle()
                                    .fill(WanzaiBrand.qingdaiTeal.opacity(0.35))
                                    .frame(width: 2, height: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(slot.courseName)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text("\(slot.room) · \(slot.teacher)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
