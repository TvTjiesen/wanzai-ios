import SwiftUI
import WanzaiCore

struct AppsSectionView: View {
    @Environment(AppGraph.self) private var graph
    @AppStorage("wanzai_pinned_apps") private var pinnedNames: String = ""
    @AppStorage("wanzai_apps_web_collapsed") private var webCollapsed = true
    @State private var scanMessage: String?
    @State private var selectedApp: PortalAppEntry?
    @State private var scannerPresented = false
    @State private var searchText = ""
    @State private var organizing = false

    private let nativeServices: [(title: String, subtitle: String, icon: String, color: Color, route: AppRoute)] = [
        ("教务系统", "课表、考试与成绩", "graduationcap.fill", Color(hex: 0x4E82C4), .jw),
        ("学在城院", "课程、作业与动态", "books.vertical.fill", Color(hex: 0x8C6CC1), .tronHome),
        ("课堂签到", "进行中与扫码签到", "person.badge.clock.fill", Color(hex: 0xD28A4B), .rollcall),
        ("待办看板", "跨源作业与审批", "checklist", Color(hex: 0x48A18C), .todoBoard),
        ("智云课堂", "回放与同步引导", "play.rectangle.fill", Color(hex: 0xD16C78), .zy),
        ("数智体育", "体测与校园跑", "figure.run", Color(hex: 0x56A6B4), .szty),
        ("CJH52 服务", "讲座与班级成长", "building.columns.fill", Color(hex: 0xB38B42), .cjhHome),
        ("智慧公寓", "宿舍服务入口", "house.fill", Color(hex: 0x6E9A5B), .zhgy)
    ]

    private var pinned: Set<String> {
        Set(pinnedNames.split(separator: "|").map(String.init))
    }

    private var webApps: [PortalAppEntry] {
        var seen = Set(nativeServices.map(\.title))
        return graph.appGroups.flatMap(\.apps).filter { seen.insert($0.name).inserted }
            .filter { searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText) || $0.subtitle.localizedCaseInsensitiveContains(searchText) }
    }

    private var filteredNative: [(title: String, subtitle: String, icon: String, color: Color, route: AppRoute)] {
        nativeServices.filter { searchText.isEmpty || $0.title.localizedCaseInsensitiveContains(searchText) || $0.subtitle.localizedCaseInsensitiveContains(searchText) }
    }

    private var pinnedApps: [PortalAppEntry] {
        webApps.filter { pinned.contains(String($0.id)) }.filter { !pinned.contains($0.name) }
    }

    var body: some View {
        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 10) {
                        AiBallView(observation: graph.ballObservation, diameter: 34, statusSummary: graph.ballStatusSummary)
                        Text("应用").font(.largeTitle.bold())
                        Spacer()
                        Button { organizing.toggle() } label: {
                            Label(organizing ? "完成" : "整理", systemImage: organizing ? "checkmark" : "slider.horizontal.3")
                                .font(.caption.weight(.semibold)).padding(.horizontal, 12).padding(.vertical, 8)
                                .background(.thinMaterial, in: Capsule())
                        }
                        .accessibilityLabel(organizing ? "完成整理" : "整理应用")
                    }
                    HStack(spacing: 10) {
                        Button { graph.searchPresented = true } label: {
                            Label("搜索课程、应用、待办...", systemImage: "magnifyingglass")
                                .font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14).frame(height: 44)
                                .background(.thinMaterial, in: Capsule())
                        }.buttonStyle(.plain)
                        Button { scannerPresented = true } label: {
                            Image(systemName: "qrcode.viewfinder").font(.system(size: 19, weight: .medium))
                                .frame(width: 44, height: 44).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }.buttonStyle(.plain).accessibilityLabel("扫一扫")
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("常用").font(.title3.bold())
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                            ForEach(Array(nativeServices.prefix(4)), id: \.title) { service in
                                Button {
                                    if organizing { togglePinnedName(service.title) } else { graph.path.append(service.route) }
                                } label: {
                                    VStack(spacing: 7) {
                                        Image(systemName: service.icon).font(.system(size: 21, weight: .semibold)).foregroundStyle(.white)
                                            .frame(width: 52, height: 52).background(service.color.gradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                            .overlay(alignment: .topTrailing) { if pinned.contains(service.title) { Image(systemName: "checkmark.circle.fill").font(.system(size: 15)).foregroundStyle(.white).offset(x: 4, y: -4) } }
                                        Text(service.title).font(.caption.weight(.medium)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
                                    }.frame(maxWidth: .infinity)
                                }.buttonStyle(.plain).accessibilityHint(organizing ? "点按切换常用状态" : service.subtitle)
                            }
                        }
                    }
                    if !filteredNative.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("原生应用").font(.title3.bold())
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                                ForEach(filteredNative, id: \.title) { service in
                                    Button {
                                        WanzaiHaptics.tap()
                                        graph.path.append(service.route)
                                    } label: {
                                        VStack(spacing: 7) {
                                            Image(systemName: service.icon).font(.system(size: 21, weight: .semibold)).foregroundStyle(.white)
                                                .frame(width: 52, height: 52).background(service.color.gradient, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                                            Text(service.title).font(.caption.weight(.medium)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
                                        }.frame(maxWidth: .infinity)
                                    }.buttonStyle(.plain).accessibilityHint(service.subtitle)
                                }
                            }
                        }
                    }
                    if !webApps.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Button { withAnimation(.snappy) { webCollapsed.toggle() } } label: {
                                HStack { Text("网页服务").font(.title3.bold()); Text("\(webApps.count)").font(.caption).foregroundStyle(.secondary); Spacer(); Text(webCollapsed ? "展开" : "收起").font(.caption).foregroundStyle(.secondary); Image(systemName: webCollapsed ? "chevron.down" : "chevron.up").foregroundStyle(.secondary) }
                            }.buttonStyle(.plain).accessibilityLabel(webCollapsed ? "展开网页服务" : "收起网页服务")
                            if !webCollapsed { appGrid(webApps) }
                        }
                    }
                }
                    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 96)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $selectedApp) { app in
            NavigationStack {
                ContentUnavailableView(app.name, systemImage: app.symbolName, description: Text("\(app.subtitle)（M2 接入真实门户与 WebView）"))
                    .navigationTitle(app.name).toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { selectedApp = nil } } }
            }.presentationDetents([.medium])
        }
        .sheet(isPresented: $scannerPresented) {
            QrScannerSheetView(onDecoded: { rawCode in
                if graph.handleScannedQrPayload(rawCode) != nil {
                    graph.path.append(.rollcall)
                } else {
                    scanMessage = "未识别为有效签到码"
                }
                scannerPresented = false
            })
        }
        .alert("扫一扫", isPresented: Binding(get: { scanMessage != nil }, set: { if !$0 { scanMessage = nil } })) {
            Button("好的", role: .cancel) { scanMessage = nil }
        } message: { Text(scanMessage ?? "") }
    }

    @ViewBuilder
    private func appSection(_ title: String, icon: String, apps: [PortalAppEntry]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: icon).font(.title3.bold())
            appGrid(apps)
        }
    }

    @ViewBuilder
    private func appGrid(_ apps: [PortalAppEntry]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
            ForEach(apps) { app in
                Button {
                    if organizing { togglePinned(app) } else { open(app) }
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: app.symbolName).font(.system(size: 21, weight: .semibold)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                            .frame(width: 52, height: 52).background(WanzaiBrand.qingdaiTeal.opacity(0.12), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                        .overlay(alignment: .topTrailing) { if pinned.contains(String(app.id)) { Image(systemName: "checkmark.circle.fill").font(.system(size: 15)).foregroundStyle(WanzaiBrand.qingdaiTeal).offset(x: 4, y: -4) } }
                        Text(app.name).font(.caption.weight(.medium)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(maxWidth: .infinity)
                }.buttonStyle(.plain).accessibilityHint(organizing ? "点按切换常用状态" : app.subtitle)
            }
        }
    }

    private func open(_ app: PortalAppEntry) {
        WanzaiHaptics.tap()
        if let key = app.routeKey, !key.isEmpty, ["jw", "tronclass", "timetable", "messages", "appearance"].contains(key) {
            graph.openRouteKey(key)
        } else { selectedApp = app }
    }

    private func appTile(_ app: PortalAppEntry) -> some View {
        Button { if organizing { togglePinned(app) } else { open(app) } } label: {
            VStack(spacing: 7) {
                Image(systemName: app.symbolName).font(.system(size: 21, weight: .semibold)).foregroundStyle(WanzaiBrand.qingdaiTeal)
                    .frame(width: 52, height: 52).background(WanzaiBrand.qingdaiTeal.opacity(0.12), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(alignment: .topTrailing) { if pinned.contains(String(app.id)) { Image(systemName: "checkmark.circle.fill").font(.system(size: 15)).foregroundStyle(WanzaiBrand.qingdaiTeal).offset(x: 4, y: -4) } }
                Text(app.name).font(.caption.weight(.medium)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(maxWidth: .infinity)
        }.buttonStyle(.plain).accessibilityHint(organizing ? "点按切换常用状态" : app.subtitle)
    }

    private func togglePinnedName(_ name: String) {
        var values = pinned
        if !values.insert(name).inserted { values.remove(name) }
        pinnedNames = values.sorted().joined(separator: "|")
    }

    private func togglePinned(_ app: PortalAppEntry) {
        var values = pinned
        let key = String(app.id)
        if !values.insert(key).inserted { values.remove(key) }
        pinnedNames = values.sorted().joined(separator: "|")
    }
}
