import SwiftUI
import WanzaiCore

struct AppsSectionView: View {
    @Environment(AppGraph.self) private var graph
    @State private var selectedApp: PortalAppEntry?

    private let nativeServices: [(title: String, subtitle: String, icon: String, route: AppRoute)] = [
        ("教务系统", "课表、考试与成绩", "graduationcap", .jw),
        ("学在城院", "课程、作业与动态", "books.vertical", .tronHome),
        ("课堂签到", "进行中与扫码签到", "person.badge.clock", .rollcall),
        ("待办看板", "跨源作业与审批", "checklist", .todoBoard),
        ("智云课堂", "回放与同步引导", "play.rectangle", .zy),
        ("数智体育", "体测与校园跑", "figure.run", .szty),
        ("CJH52 服务", "讲座与班级成长", "building.columns", .cjhHome),
        ("智慧公寓", "宿舍服务入口", "house.and.flag", .zhgy)
    ]

    private let nativeDuplicateNames: Set<String> = [
        "教务系统", "学在城院", "课堂签到", "待办看板", "智云课堂", "数智体育", "CJH52 服务", "智慧公寓"
    ]

    var body: some View {
        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Text("应用").font(.largeTitle.bold())
                        Spacer()
                        WanzaiFloatingActionCircle(systemImage: "magnifyingglass", accessibilityLabel: "全局搜索") {
                            graph.searchPresented = true
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("原生服务").font(.title3.bold())
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                            ForEach(nativeServices, id: \.title) { service in
                                Button {
                                    WanzaiHaptics.tap()
                                    graph.path.append(service.route)
                                } label: {
                                    WanzaiGlassCard(cornerRadius: 20, padding: 14, interactive: true) {
                                        VStack(alignment: .leading, spacing: 8) {
                                            Image(systemName: service.icon)
                                                .font(.title2)
                                                .foregroundStyle(WanzaiBrand.qingdaiTeal)
                                            Text(service.title)
                                                .font(.headline)
                                                .foregroundStyle(.primary)
                                            Text(service.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
                                    }
                                }
                                .buttonStyle(WanzaiPressScaleButtonStyle())
                            }
                        }
                    }

                    ForEach(graph.appGroups) { group in
                        let filteredApps = group.apps.filter { !nativeDuplicateNames.contains($0.name) }
                        if !filteredApps.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(group.title).font(.title3.bold())
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                                    ForEach(filteredApps) { app in
                                        Button {
                                            WanzaiHaptics.tap()
                                            if let key = app.routeKey, !key.isEmpty, ["jw", "tronclass", "timetable", "messages", "appearance"].contains(key) {
                                                graph.openRouteKey(key)
                                            } else {
                                                selectedApp = app
                                            }
                                        } label: {
                                            WanzaiGlassCard(cornerRadius: 20, padding: 14, interactive: true) {
                                                VStack(alignment: .leading, spacing: 8) {
                                                    Image(systemName: app.symbolName)
                                                        .font(.title2)
                                                        .foregroundStyle(WanzaiBrand.qingdaiTeal)
                                                    Text(app.name)
                                                        .font(.headline)
                                                        .foregroundStyle(.primary)
                                                    Text(app.subtitle)
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(2)
                                                }
                                                .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
                                            }
                                        }
                                        .buttonStyle(WanzaiPressScaleButtonStyle())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $selectedApp) { app in
            NavigationStack {
                ContentUnavailableView(
                    app.name,
                    systemImage: app.symbolName,
                    description: Text("\(app.subtitle)（M2 接入真实门户与 WebView）")
                )
                .navigationTitle(app.name)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { selectedApp = nil }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}
