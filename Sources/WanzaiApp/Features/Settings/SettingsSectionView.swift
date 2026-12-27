import SwiftUI
import WanzaiCore

struct SettingsSectionView: View {
    @Environment(AppGraph.self) private var graph
    @AppStorage(WanzaiPrefsKeys.skyPreset) private var skyPresetRaw: String = SkyPresetID.auto.rawValue

    var body: some View {
        @Bindable var graph = graph

        ZStack {
            WanzaiPageBackground(preset: graph.theme.backgroundPresetID)
            List {
                Section {
                    HStack(spacing: 10) {
                        AiBallView(observation: graph.ballObservation, diameter: 34, statusSummary: graph.ballStatusSummary)
                        Text("设置").font(.largeTitle.bold())
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 2, trailing: 0))
                }

                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(WanzaiBrand.qingdaiTeal)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(graph.isDemo ? DemoCampusData.studentName : "校内账号已登录")
                                .font(.headline)
                            Text(graph.isDemo
                                 ? "演示账号 \(DemoCampusData.demoAccount) · 纯内存离线模式"
                                 : (graph.lastErrorMessage == nil ? "实时会话有效 · 凭据存 Keychain" : "部分数据已回退缓存"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 4)
                        Text(graph.isDemo ? "演示" : (graph.lastErrorMessage == nil ? "已连接" : "缓存"))
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background((graph.isDemo ? Color.secondary : (graph.lastErrorMessage == nil ? WanzaiBrand.qingdaiTeal : Color.orange)).opacity(0.12), in: Capsule())
                            .foregroundStyle(graph.isDemo ? Color.secondary : (graph.lastErrorMessage == nil ? WanzaiBrand.qingdaiTeal : Color.orange))
                    }
                    .padding(.vertical, 4)
                }

                Section("外观与天空壁纸") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("天空壁纸")
                            .font(.subheadline.weight(.medium))
                        ScrollView(.horizontal) {
                            HStack(spacing: 10) {
                                ForEach(SkyPresetID.allCases) { preset in
                                    let selected = skyPresetRaw == preset.rawValue
                                    Button {
                                        skyPresetRaw = preset.rawValue
                                        WanzaiHaptics.select()
                                    } label: {
                                        VStack(spacing: 5) {
                                            skyPreview(for: preset)
                                                .frame(width: 48, height: 34)
                                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(selected ? WanzaiBrand.qingdaiTeal : Color.primary.opacity(0.12), lineWidth: selected ? 2 : 1))
                                                .overlay(alignment: .topTrailing) { if selected { Image(systemName: "checkmark.circle.fill").font(.system(size: 13)).foregroundStyle(.white).shadow(radius: 1).offset(x: 4, y: -4) } }
                                            Text(preset.displayName)
                                                .font(.caption2)
                                                .foregroundStyle(selected ? WanzaiBrand.qingdaiTeal : .secondary)
                                        }
                                        .frame(minWidth: 48)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("天空壁纸：\(preset.displayName)")
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                    .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("背景预设")
                            .font(.subheadline.weight(.medium))
                        ScrollView(.horizontal) {
                            HStack(spacing: 10) {
                                ForEach(BackgroundPresetID.allCases) { preset in
                                    let selected = graph.theme.backgroundPresetID == preset
                                    Button {
                                        graph.theme.backgroundPresetID = preset
                                        WanzaiHaptics.select()
                                    } label: {
                                        VStack(spacing: 5) {
                                            Circle()
                                                .fill(WanzaiBackgroundPalette.palette(for: preset).paper(for: .light))
                                                .frame(width: 38, height: 38)
                                                .overlay(Circle().strokeBorder(selected ? WanzaiBrand.qingdaiTeal : Color.primary.opacity(0.12), lineWidth: selected ? 2 : 1))
                                            Text(preset.displayName)
                                                .font(.caption2)
                                                .foregroundStyle(selected ? WanzaiBrand.qingdaiTeal : .secondary)
                                        }
                                        .frame(minWidth: 48)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("背景预设：\(preset.displayName)")
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                    Picker("深浅模式", selection: $graph.theme.colorSchemeMode) {
                        ForEach(ColorSchemePreference.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    NavigationLink("外观预览与说明") {
                        AppearanceSettingsView()
                    }
                    NavigationLink("首页快捷入口（最多 4 项）") {
                        QuickActionsEditorView()
                    }
                }

                Section("教学周校准") {
                    Toggle("自动校历推算", isOn: Binding(
                        get: { graph.theme.manualTeachingWeek == nil },
                        set: { auto in
                            graph.theme.manualTeachingWeek = auto ? nil : DemoCampusData.demoCurrentWeek
                        }
                    ))
                    if let manual = graph.theme.manualTeachingWeek {
                        Stepper("当前第 \(manual) 周", value: Binding(
                            get: { manual },
                            set: { graph.theme.manualTeachingWeek = $0 }
                        ), in: 1...25)
                    } else {
                        LabeledContent("当前周次", value: "第 \(DemoCampusData.demoCurrentWeek) 周（演示默认）")
                    }
                }

                Section("交互与动效") {
                    Toggle("底栏滚动收起", isOn: $graph.theme.bottomBarElasticity)
                    Toggle("列表弹性回弹", isOn: $graph.theme.scrollSpringEnabled)
                    Toggle("显示通知角标", isOn: $graph.theme.showNavigationBadges)
                }

                Section("课前提醒与灵动岛") {
                    Button {
                        Task { await graph.scheduleCourseReminders() }
                    } label: {
                        Label("开启课前提醒", systemImage: "bell.badge")
                    }
                    if graph.isLiveActivityRunning {
                        Button(role: .destructive) {
                            Task { await graph.stopLiveActivity() }
                        } label: {
                            Label("结束灵动岛", systemImage: "stop.circle")
                        }
                    } else {
                        Button {
                            graph.startLiveActivityPreview()
                        } label: {
                            Label("启动灵动岛预览", systemImage: "platter.filled.top.and.arrow.up.iphone")
                        }
                    }
                    if let message = graph.lastPlatformStatusMessage {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("存储与缓存") {
                    LabeledContent("本地只读缓存", value: ByteCountFormatter.string(fromByteCount: graph.cacheSizeBytes, countStyle: .file))
                    Button(role: .destructive) {
                        graph.clearHTTPCache()
                        WanzaiHaptics.tap()
                    } label: {
                        Label("清除本地缓存", systemImage: "trash")
                    }
                }

                Section("账号与关于") {
                    NavigationLink("账号源与会话") {
                        AccountsOverviewView()
                    }
                    NavigationLink("关于柒合院") {
                        AboutWanzaiView()
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func skyPreview(for preset: SkyPresetID) -> some View {
        let look = SkyLook.of(preset)
        return ZStack(alignment: .bottom) {
            LinearGradient(colors: [look.top, look.mid ?? look.bottom, look.bottom], startPoint: .top, endPoint: .bottom)
            HStack(alignment: .bottom, spacing: 0) {
                Ellipse().fill(look.ridgeFar).frame(width: 34, height: 12).offset(x: 4, y: 4)
                Ellipse().fill(look.ridgeNear).frame(width: 38, height: 10).offset(x: -7, y: 5)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: 48, height: 34)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

struct QuickActionsEditorView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        List {
            Section {
                ForEach(HomeQuickActionCatalog.all) { spec in
                    let isSelected = graph.theme.homeQuickActions.contains(spec.id)
                    Button {
                        WanzaiHaptics.select()
                        var current = graph.theme.homeQuickActions
                        if let idx = current.firstIndex(of: spec.id) {
                            if current.count > 1 {
                                current.remove(at: idx)
                            }
                        } else if current.count < 4 {
                            current.append(spec.id)
                        }
                        graph.updateQuickActions(current)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: spec.symbolName)
                                .foregroundStyle(WanzaiBrand.qingdaiTeal)
                                .frame(width: 24)
                            Text(spec.title)
                                .foregroundStyle(.primary)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(WanzaiBrand.qingdaiTeal)
                            } else if graph.theme.homeQuickActions.count >= 4 {
                                Text("已满")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("已选 \(graph.theme.homeQuickActions.count) / 4 项")
                    Text("固定在首页「此刻」卡片下方，改动自动保存。")
                        .font(.caption2)
                        .textCase(nil)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button("恢复默认快捷入口") {
                    WanzaiHaptics.tap()
                    graph.updateQuickActions(HomeQuickActionCatalog.defaults)
                }
            }
        }
        .listStyle(.insetGrouped)
        .safeAreaPadding(.bottom, 24)
        .navigationTitle("首页快捷入口")
    }
}
