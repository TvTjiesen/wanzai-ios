import SwiftUI
import WanzaiCore

struct WanzaiMainShell: View {
    @Environment(AppGraph.self) private var graph
    @Namespace private var zoomNamespace

    var body: some View {
        @Bindable var graph = graph

        NavigationStack(path: $graph.path) {
            TabView(selection: $graph.selectedTab) {
                Tab(MainTab.home.title, systemImage: MainTab.home.systemImage, value: MainTab.home) {
                    HomeSectionView(zoomNamespace: zoomNamespace)
                }
                Tab(MainTab.timetable.title, systemImage: MainTab.timetable.systemImage, value: MainTab.timetable) {
                    TimetableSectionView()
                }
                Tab(MainTab.notify.title, systemImage: MainTab.notify.systemImage, value: MainTab.notify) {
                    NotifySectionView()
                }
                .badge(graph.theme.showNavigationBadges ? graph.unreadCount : 0)
                Tab(MainTab.apps.title, systemImage: MainTab.apps.systemImage, value: MainTab.apps) {
                    AppsSectionView()
                }
            }
            .toolbar(.hidden, for: .tabBar)
            .navigationDestination(for: AppRoute.self) { route in
                destinationView(for: route)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if graph.path.isEmpty {
                    customTabBar(graph: graph)
                }
            }
        }
        .sheet(isPresented: $graph.searchPresented) {
            UnifiedSearchView()
                .environment(graph)
        }
        .sheet(isPresented: $graph.settingsPresented) {
            SettingsSectionView()
                .environment(graph)
        }
    }

    private func customTabBar(graph: AppGraph) -> some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    tabButton(.home, selectedTab: graph.selectedTab, title: "首页", symbol: graph.selectedTab == .home ? "house.fill" : "house") { graph.selectedTab = .home }
                        .accessibilityIdentifier("tab_home")
                    tabButton(.timetable, selectedTab: graph.selectedTab, title: "课表", symbol: "calendar") { graph.selectedTab = .timetable }
                        .accessibilityIdentifier("tab_timetable")
                    tabButton(.notify, selectedTab: graph.selectedTab, title: "通知", symbol: graph.selectedTab == .notify ? "bell.fill" : "bell") { graph.selectedTab = .notify }
                        .accessibilityIdentifier("tab_notify")
                        .overlay(alignment: .topTrailing) {
                            if graph.theme.showNavigationBadges && graph.unreadCount > 0 {
                                Text(graph.unreadCount > 99 ? "99+" : "\(graph.unreadCount)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.red, in: Capsule())
                                    .offset(x: -7, y: 2)
                                    .accessibilityHidden(true)
                            }
                        }
                    tabButton(.apps, selectedTab: graph.selectedTab, title: "应用", symbol: graph.selectedTab == .apps ? "square.grid.2x2.fill" : "square.grid.2x2") { graph.selectedTab = .apps }
                        .accessibilityIdentifier("tab_apps")
                }
                .padding(5)
                .glassEffect(.regular.interactive(), in: Capsule())

                Button {
                    graph.settingsPresented = true
                } label: {
                    Image(systemName: graph.settingsPresented ? "gearshape.fill" : "gearshape")
                        .font(.system(size: 19, weight: .semibold))
                        .frame(width: 54, height: 54)
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab_settings")
                .accessibilityLabel("设置")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
    }

    private func tabButton(_ tab: MainTab, selectedTab: MainTab, title: String, symbol: String, action: @escaping () -> Void) -> some View {
        let selected = selectedTab == tab
        return Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                Text(title)
                    .font(.caption2.weight(.medium))
            }
            .foregroundStyle(selected ? WanzaiBrand.qingdaiTeal : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background {
                if selected {
                    Capsule().fill(WanzaiBrand.qingdaiTeal.opacity(0.16))
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }


    @ViewBuilder
    private func destinationView(for route: AppRoute) -> some View {
        switch route {
        case .todoBoard:
            TodoBoardView()
                .navigationTransition(.zoom(sourceID: "card-todos", in: zoomNamespace))
        case .rollcall:
            RollcallView()
                .navigationTransition(.zoom(sourceID: "card-rollcall", in: zoomNamespace))
        case .jw:
            JwDemoView()
        case .tronHome:
            TronHomeDemoView()
        case .szty:
            SztyDemoView()
        case .zy:
            ZyDemoView()
        case .cjhHome:
            CjhHomeDemoView()
        case .zhgy:
            ZhgyDemoView()
        case let .courseDetail(courseID):
            CourseDetailView(courseID: courseID)
        case .appearance:
            AppearanceSettingsView()
        case .about:
            AboutWanzaiView()
        case .accounts:
            AccountsOverviewView()
        }
    }
}
