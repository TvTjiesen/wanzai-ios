import SwiftUI
import WanzaiCore

struct NotifySectionView: View {
    @Environment(AppGraph.self) private var graph
    @State private var selectedSegment = 0
    @State private var detailItem: NoticeDetailPayload?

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
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("通知").font(.largeTitle.bold())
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

                    Picker("通知分类", selection: $selectedSegment) {
                        Text("广播").tag(0)
                        Text("消息").tag(1)
                        Text("新闻").tag(2)
                    }
                    .pickerStyle(.segmented)

                    LazyVStack(spacing: 10) {
                        ForEach(currentItems) { item in
                            let unread = !graph.readMessageIDs.contains(item.id) && originalUnread(id: item.id)
                            Button {
                                graph.markNoticeRead(id: item.id)
                                detailItem = item
                            } label: {
                                WanzaiGlassCard(cornerRadius: 20, padding: 14, interactive: true) {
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
                                }
                            }
                            .buttonStyle(WanzaiPressScaleButtonStyle())
                        }
                    }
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
