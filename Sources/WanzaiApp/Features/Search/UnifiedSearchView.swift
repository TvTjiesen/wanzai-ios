import SwiftUI
import WanzaiCore

struct UnifiedSearchView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var isSearchFocused: Bool

    private let engine = UnifiedSearchEngine()
    private let quickSuggestions = ["sjjg", "kb", "xyk", "签到"]

    private var hits: [UnifiedSearchHit] {
        engine.search(query: query, in: graph.searchCorpus(), limit: 30)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("搜索课表、课程、待办、应用或拼音首字母…", text: $query)
                            .focused($isSearchFocused)
                            .submitLabel(.search)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !query.isEmpty {
                            Button {
                                query = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section("快速尝试") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickSuggestions, id: \.self) { chip in
                                    Button {
                                        WanzaiHaptics.tap()
                                        query = chip
                                    } label: {
                                        WanzaiStatusBadge(text: chip, tint: WanzaiBrand.qingdaiTeal)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    Section("搜索能力") {
                        Label("0ms 本地多源索引（课程 / 待办 / 应用 / 通知）", systemImage: "bolt")
                        Label("支持空格多词 AND 与拼音首字母（如 sjjg / kb / xyk）", systemImage: "character.textbox")
                    }
                } else if hits.isEmpty {
                    ContentUnavailableView.search(text: query)
                } else {
                    let groups = groupedHits
                    ForEach(groups, id: \.title) { group in
                        Section(group.title) {
                            ForEach(group.items) { hit in
                                Button {
                                    WanzaiHaptics.tap()
                                    let action = hit.action
                                    dismiss()
                                    graph.handleSearchAction(action)
                                } label: {
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(hit.title)
                                                .font(.body.weight(.medium))
                                                .foregroundStyle(.primary)
                                            if !hit.subtitle.isEmpty {
                                                Text(hit.subtitle)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        if !hit.badge.isEmpty {
                                            WanzaiStatusBadge(text: hit.badge, tint: WanzaiBrand.qingdaiTeal)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaPadding(.bottom, 20)
            .navigationTitle("全站搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                isSearchFocused = true
            }
        }
    }

    private var groupedHits: [(title: String, items: [UnifiedSearchHit])] {
        let order: [SearchCategory] = [.feature, .course, .todo, .app, .notice]
        return order.compactMap { category in
            let items = hits.filter { $0.category == category }
            guard !items.isEmpty else { return nil }
            return (title: categoryLabel(category), items: items)
        }
    }

    private func categoryLabel(_ category: SearchCategory) -> String {
        switch category {
        case .feature: "功能直达"
        case .course: "课程与课表"
        case .todo: "待办事项"
        case .app: "校园应用"
        case .notice: "通知与动态"
        }
    }
}
