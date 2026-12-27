import SwiftUI
import WanzaiCore

struct NotifySectionView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedSegment = 0
    @State private var detailItem: NoticeDetailPayload?
    @State private var showUnreadOnly = false

    private struct NoticeDetailPayload: Identifiable {
        let id: String
        let title: String
        let summary: String
        let source: String
        let timeLabel: String
        let category: String
    }

    var body: some View {
        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        AiBallView(observation: graph.ballObservation, diameter: 34, statusSummary: graph.ballStatusSummary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("消息").font(.largeTitle.bold())
                            HStack(spacing: 8) {
                                if graph.isDemo {
                                    WanzaiStatusBadge(text: "演示", tint: .secondary)
                                } else if graph.lastErrorMessage != nil {
                                    WanzaiStatusBadge(text: "缓存回退", tint: Color(hex: 0xD8AE68))
                                } else {
                                    WanzaiStatusBadge(text: "已连接", tint: WanzaiBrand.qingdaiTeal)
                                }
                                Text(unreadSummaryText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "搜索通知") {
                            graph.searchPresented = true
                        }
                    }

                    HStack(spacing: 8) {
                        Button { graph.path.append(.todoBoard) } label: {
                            Label("待办", systemImage: "checklist").font(.caption.weight(.semibold))
                                .padding(.horizontal, 10).padding(.vertical, 6).background(.thinMaterial, in: Capsule())
                        }.buttonStyle(.plain)
                        Button { graph.path.append(.rollcall) } label: {
                            Label("签到", systemImage: "person.badge.clock").font(.caption.weight(.semibold))
                                .padding(.horizontal, 10).padding(.vertical, 6).background(.thinMaterial, in: Capsule())
                        }.buttonStyle(.plain)
                        Spacer()
                        Button {
                            showUnreadOnly.toggle()
                        } label: {
                            Label(showUnreadOnly ? "全部" : "只看未读", systemImage: showUnreadOnly ? "tray.full" : "envelope.badge")
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        .tint(WanzaiBrand.qingdaiTeal)
                        .accessibilityLabel(showUnreadOnly ? "显示全部通知" : "只显示未读通知")
                    }

                    Picker("通知分类", selection: $selectedSegment) {
                        Text("广播").tag(0)
                        Text("消息").tag(1)
                        Text("新闻").tag(2)
                    }
                    .pickerStyle(.segmented)

                    LazyVStack(spacing: 0) {
                        let visible = currentItems.filter { !showUnreadOnly || graph.isUnread(id: $0.id, original: originalUnread(id: $0.id)) }
                        if visible.isEmpty {
                            ContentUnavailableView(
                                showUnreadOnly ? "当前没有未读消息" : "暂无消息",
                                systemImage: showUnreadOnly ? "checkmark.circle" : "tray",
                                description: Text(showUnreadOnly ? "关闭“只看未读”即可查看全部记录。" : "下拉刷新可重新获取最新内容。")
                            )
                            .padding(.vertical, 28)
                        } else {
                            ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
                                let unread = graph.isUnread(id: item.id, original: originalUnread(id: item.id))
                                Button {
                                    detailItem = item
                                } label: {
                                    VStack(alignment: .leading, spacing: 9) {
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack(alignment: .center, spacing: 8) {
                                                if unread {
                                                    Circle()
                                                        .fill(WanzaiBrand.qingdaiTeal)
                                                        .frame(width: 8, height: 8)
                                                }
                                                Text(item.title)
                                                    .font(.headline)
                                                    .foregroundStyle(.primary)
                                                    .multilineTextAlignment(.leading)
                                                Spacer()
                                                WanzaiStatusBadge(text: item.category, tint: WanzaiBrand.qingdaiTeal)
                                            }
                                            Text(item.summary)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                            HStack {
                                                Text(item.source)
                                                Spacer()
                                                Text(item.timeLabel)
                                            }
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 14)
                                        if index < visible.count - 1 {
                                            Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 0.5).padding(.leading, 14)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(WanzaiPressScaleButtonStyle())
                            }
                        }
                    }
                    .background(WanzaiBackgroundPalette.palette(for: graph.theme.backgroundPresetID).cardSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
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
        .sheet(item: $detailItem) { item in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            WanzaiStatusBadge(text: item.category, tint: WanzaiBrand.qingdaiTeal)
                            Spacer()
                            Text(item.timeLabel).font(.caption).foregroundStyle(.secondary)
                        }
                        Text(item.title).font(.title2.bold())
                        Text("来源：\(item.source)").font(.subheadline).foregroundStyle(.secondary)
                        Divider()
                        Text(item.summary).font(.body)
                        Button {
                            graph.markNoticeRead(id: item.id)
                        } label: {
                            Label(graph.isUnread(id: item.id, original: originalUnread(id: item.id)) ? "标为已读" : "已读", systemImage: "checkmark.circle")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(WanzaiBrand.qingdaiTeal)
                        .disabled(!graph.isUnread(id: item.id, original: originalUnread(id: item.id)))
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .navigationTitle("详情")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { detailItem = nil }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var currentItems: [NoticeDetailPayload] {
        switch selectedSegment {
        case 0:
            return graph.broadcasts.map { NoticeDetailPayload(id: $0.id, title: $0.title, summary: $0.summary, source: $0.source, timeLabel: $0.timeLabel, category: $0.category) }
        case 1:
            return graph.messages.map { NoticeDetailPayload(id: $0.id, title: $0.title, summary: $0.summary, source: $0.source, timeLabel: $0.timeLabel, category: $0.category) }
        default:
            return graph.news.map { NoticeDetailPayload(id: $0.id, title: $0.title, summary: $0.summary, source: $0.source, timeLabel: $0.timeLabel, category: $0.category) }
        }
    }

    private var unreadSummaryText: String {
        if !graph.isDemo {
            return graph.liveUnreadCount.map { "未读 \($0) 条" } ?? "未读 未知 / —"
        }
        return "未读 \(graph.unreadCount) 条"
    }

    private func originalUnread(id: String) -> Bool {
        if let b = graph.broadcasts.first(where: { $0.id == id }) { return b.isUnread }
        if let m = graph.messages.first(where: { $0.id == id }) { return m.isUnread }
        if let n = graph.news.first(where: { $0.id == id }) { return n.isUnread }
        return false
    }
}
