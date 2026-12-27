import SwiftUI
import WanzaiCore

struct SettingsSectionView: View {
    @Environment(AppGraph.self) private var graph
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var graph = graph

        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(WanzaiBrand.qingdaiTeal)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(DemoCampusData.studentName)
                                .font(.headline)
                            Text("演示账号 \(DemoCampusData.demoAccount) · 纯内存离线模式")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("外观与材质") {
                    Picker("背景预设", selection: $graph.theme.backgroundPresetID) {
                        ForEach(BackgroundPresetID.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                    Picker("深浅模式", selection: $graph.theme.colorSchemeMode) {
                        ForEach(ColorSchemePreference.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    NavigationLink("外观预览与说明") {
                        AppearanceSettingsView()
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
            .navigationTitle("设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}
