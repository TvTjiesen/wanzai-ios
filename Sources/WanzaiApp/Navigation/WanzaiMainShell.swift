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
                Tab(MainTab.settings.title, systemImage: MainTab.settings.systemImage, value: MainTab.settings) {
                    SettingsSectionView()
                }
            }
            .tabBarMinimizeBehavior(graph.theme.bottomBarElasticity ? .onScrollDown : .never)
            .navigationDestination(for: AppRoute.self) { route in
                destinationView(for: route)
            }
        }
        .sheet(isPresented: $graph.searchPresented) {
            UnifiedSearchView()
                .environment(graph)
        }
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
