import SwiftUI
import WanzaiCore

struct TodoBoardView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                ForEach(graph.todoBoard.groups) { group in
                    Section(group.title) {
                        ForEach(group.items) { item in
                            Button {
                                WanzaiHaptics.tap()
                                graph.toggleTodoCompleted(id: item.id)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(item.isCompleted ? WanzaiBrand.qingdaiTeal : .secondary)
                                        .font(.title3)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.title)
                                            .font(.body)
                                            .strikethrough(item.isCompleted)
                                            .foregroundStyle(item.isCompleted ? .secondary : .primary)
                                        Text("\(item.subtitle) · \(item.deadlineLabel)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if item.isUrgent && !item.isCompleted {
                                        WanzaiStatusBadge(text: "紧急", tint: Color(hex: 0xD47D73))
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("待办看板")
    }
}

struct RollcallView: View {
    @Environment(AppGraph.self) private var graph
    @State private var showScanner = false

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                if let scanned = graph.lastScannedRollcallCode {
                    Section("最近解析的签到码（未自动提交）") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(scanned)
                                .font(.body.monospaced())
                                .textSelection(.enabled)
                            Button("清除记录", role: .destructive) {
                                graph.lastScannedRollcallCode = nil
                            }
                            .font(.caption)
                        }
                    }
                }
                ForEach(graph.rollcalls) { item in
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(item.title).font(.headline)
                                Spacer()
                                WanzaiStatusBadge(
                                    text: item.myStatus,
                                    tint: item.myStatus == "已签到" ? WanzaiBrand.qingdaiTeal : (item.expired ? .secondary : Color(hex: 0xD8AE68))
                                )
                            }
                            Text("\(item.source) · \(item.rollcallTime) - \(item.endTime)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !item.expired && item.myStatus != "已签到" {
                                Button {
                                    WanzaiHaptics.success()
                                    graph.answerDemoRollcall(id: item.id)
                                } label: {
                                    Label(graph.isDemo ? "演示签到" : "查看签到", systemImage: "checkmark.seal.fill")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(WanzaiBrand.qingdaiTeal)
                                .padding(.top, 4)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("课堂签到")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showScanner = true
                } label: {
                    Label("扫码签到", systemImage: "qrcode.viewfinder")
                }
            }
        }
        .sheet(isPresented: $showScanner) {
            QrScannerSheetView { code in
                graph.lastScannedRollcallCode = code
            }
        }
    }
}

struct JwDemoView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("学业概览") {
                    LabeledContent("当前学期", value: DemoCampusData.demoTermLabel)
                    LabeledContent("已选课程", value: "\(graph.courses.count) 门")
                    LabeledContent("总学分", value: "\(Int(DemoCampusData.courseSummary.totalCredits))")
                    LabeledContent("平均绩点 (GPA)", value: "未知 / —")
                }
                Section("本学期课程") {
                    ForEach(graph.courses) { course in
                        NavigationLink {
                            CourseDetailView(courseID: course.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(course.name).font(.body.weight(.medium))
                                Text("\(course.courseCode) · \(course.teachers) · \(course.credit) 学分")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("教务系统")
    }
}

struct TronHomeDemoView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("我的课程（演示）") {
                    ForEach(graph.courses) { course in
                        NavigationLink {
                            CourseDetailView(courseID: course.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(course.name).font(.body.weight(.medium))
                                Text(course.teachingClass).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("说明") {
                    Text("已接入 TronClass 只读课程、待办与签到仓库，支持扫码解析；作业提交与课件预览将在后续阶段完善。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("学在城院")
    }
}

struct SztyDemoView: View {
    @Environment(AppGraph.self) private var graph
    @State private var pasteInput = ""
    @State private var parsedResult: SztyPasted?

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("体测与校园跑（演示）") {
                    LabeledContent("学期总里程", value: "未知 / —")
                    LabeledContent("有效跑步次数", value: "未知 / —")
                    LabeledContent("体测综合等级", value: "未知 / —")
                }
                Section("合规剪贴板解析（只读）") {
                    TextField("粘贴含 SPORT_API_ 与 userId 的文本…", text: $pasteInput, axis: .vertical)
                        .lineLimit(2...4)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("解析 token 与数字 userId") {
                        parsedResult = parseSztyPaste(pasteInput)
                        pasteInput = ""
                    }
                    .disabled(pasteInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if let parsedResult {
                        LabeledContent("token 识别", value: parsedResult.token == nil ? "未识别" : "已识别（长度 \(parsedResult.token?.count ?? 0)）")
                        LabeledContent("userId 识别", value: parsedResult.userID.map(String.init) ?? "未识别（绝不猜裸数字）")
                    }
                }
                Section("安全说明") {
                    Text("数智体育客户端仅暴露 6 个只读查询接口（独立 1.8s 串行限流），不含任何写接口。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("数智体育")
    }
}

struct ZyDemoView: View {
    @Environment(AppGraph.self) private var graph
    @State private var showSyncSheet = false

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("智云课堂回放与同步") {
                    ContentUnavailableView(
                        "尚未同步智云会话",
                        systemImage: "play.rectangle.on.rectangle",
                        description: Text("点击下方按钮在可见官方 WKWebView 中完成一次统一身份认证同步，绝不窃取/注入 Cookie 或回放明文密码。")
                    )
                    Button {
                        showSyncSheet = true
                    } label: {
                        Label("打开官方 WKWebView 同步", systemImage: "safari")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(WanzaiBrand.qingdaiTeal)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("智云课堂")
        .sheet(isPresented: $showSyncSheet) {
            WanzaiWebShellView(
                title: "智云课堂同步",
                urlString: ZyFirstLoginSync.loginURL,
                dismissLabel: "稍后再说"
            )
        }
    }
}

struct CjhHomeDemoView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("CJH52 服务目录") {
                    Label("日常通知", systemImage: "bell.badge")
                    Label("我的考试", systemImage: "doc.text")
                    Label("爱讲座", systemImage: "mic")
                    Label("我的班级", systemImage: "person.3")
                    Label("我的成长（KQA）", systemImage: "chart.bar")
                    Label("体测查询", systemImage: "figure.walk")
                }
                Section("协议说明") {
                    Text("CJH52 请求签名 `X-BD` / `X-XW` / `X-QW` 与只读条目解析器已在 WanzaiCore 实现并附确定性单测向量。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("CJH52 服务")
    }
}

struct ZhgyDemoView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("智慧公寓") {
                    ContentUnavailableView(
                        "未绑定公寓凭据",
                        systemImage: "house.and.flag",
                        description: Text("凭据仅保存在 iOS Keychain（AfterFirstUnlockThisDeviceOnly），永不写入日志或导航状态。")
                    )
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("智慧公寓")
    }
}

struct CourseDetailView: View {
    @Environment(AppGraph.self) private var graph
    let courseID: Int

    private var course: CampusCourse? {
        graph.courses.first { $0.id == courseID }
    }

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                if let course {
                    Section("课程档案") {
                        LabeledContent("课程代码", value: course.courseCode)
                        LabeledContent("教学班", value: course.teachingClass)
                        LabeledContent("开课学院", value: course.department)
                        LabeledContent("学分", value: course.credit)
                        LabeledContent("授课教师", value: course.teachers)
                        LabeledContent("学期", value: course.semesterName)
                    }
                    let relatedSlots = graph.scheduleSlots.filter { $0.courseID == courseID }
                    if !relatedSlots.isEmpty {
                        Section("上课安排") {
                            ForEach(relatedSlots) { slot in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(slot.sectionLabel) · \(slot.timeLabel)")
                                        .font(.body.weight(.medium))
                                    Text("\(slot.room) · \(slot.weekStart)–\(slot.weekEnd)周")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } else {
                    ContentUnavailableView("未找到课程信息", systemImage: "book.closed")
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle(course?.name ?? "课程详情")
    }
}

struct AppearanceSettingsView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        @Bindable var graph = graph
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("实时预览") {
                    WanzaiGlassCard(cornerRadius: 24, padding: 16) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("此刻 · Liquid Glass")
                                    .font(.headline)
                                Text(graph.theme.backgroundPresetID.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            AiBallView(
                                observation: graph.ballObservation,
                                diameter: 48,
                                statusSummary: graph.ballStatusSummary
                            )
                        }
                    }
                    .listRowBackground(Color.clear)
                }
                Section("背景预设") {
                    ForEach(BackgroundPresetID.allCases) { preset in
                        Button {
                            WanzaiHaptics.select()
                            graph.theme.backgroundPresetID = preset
                        } label: {
                            HStack {
                                Text(preset.displayName).foregroundStyle(.primary)
                                Spacer()
                                if graph.theme.backgroundPresetID == preset {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(WanzaiBrand.qingdaiTeal)
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("外观与状态")
    }
}

struct AccountsOverviewView: View {
    @Environment(AppGraph.self) private var graph
    @State private var showLogin = false

    private var sources: [(name: String, status: String)] {
        [
            ("统一认证门户 (CAS)", graph.portalSessionState == .loggedIn ? "已登录" : "未登录 · 演示态"),
            ("教务系统 (WKWebView)", "引擎与解析器已就绪"),
            ("学在城院 (TronClass)", "协议客户端已就绪"),
            ("CJH52 服务", "协议与签名已就绪"),
            ("智云课堂", "可见 WKWebView 引导已就绪"),
            ("数智体育 / 智慧公寓", "只读客户端与解析器已就绪")
        ]
    }

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section("会话操作") {
                    Button {
                        showLogin = true
                    } label: {
                        Label("统一认证登录（CAS）", systemImage: "person.badge.key")
                    }
                    if graph.portalSessionState == .loggedIn {
                        Button(role: .destructive) {
                            graph.logoutPortal()
                        } label: {
                            Label("退出登录并清除 Keychain 会话", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
                Section("六路数据源状态") {
                    ForEach(sources, id: \.name) { src in
                        LabeledContent(src.name, value: src.status)
                    }
                }
                Section("安全边界") {
                    Text("全应用仅保留单一 HzcuClient 与 Host 分桶 Cookie 罐；敏感凭据仅存 iOS Keychain（AfterFirstUnlockThisDeviceOnly）；日志经 Redaction 强制脱敏。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("账号源")
        .sheet(isPresented: $showLogin) {
            LoginSheetView()
                .environment(graph)
        }
    }
}

struct AboutWanzaiView: View {
    @Environment(AppGraph.self) private var graph

    var body: some View {
        WanzaiSecondaryContainer(preset: graph.theme.backgroundPresetID) {
            List {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "building.2.crop.circle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(WanzaiBrand.qingdaiTeal)
                        Text("柒合院 · iOS 26 原生版")
                            .font(.title3.bold())
                        Text("v0.1.0 (M1 Demo 骨架)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                }
                Section("署名与许可") {
                    LabeledContent("公开署名", value: "TvTjiesen")
                    LabeledContent("开源协议", value: "Apache License 2.0")
                    LabeledContent("最低系统", value: "iOS 26.0 (Liquid Glass)")
                }
                Section("诚实构建声明") {
                    Text("本工程在 Windows 环境完成源码骨架与静态审计，真实编译与单元测试需通过 GitHub Actions macos-26 runner 或 Xcode 26 执行验证。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("关于柒合院")
    }
}
