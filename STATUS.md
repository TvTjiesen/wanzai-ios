# STATUS.md — 柒合院 iOS（Wanzai iOS）项目状态板

> **维护规则**：仅由总大脑在里程碑推进或验证完成后更新顶部快照；严禁在根目录另建散落进度 `.md`。
> **诚实边界**：严格区分「Windows 静态代码与审核已验证」「macOS CI `xcodebuild` 已实测」「真机已验收」。未经真实 macOS Xcode 编译通过前不得标为已完成。

---

## 当前快照（2026-12-27 · M1–M4 全部 100% 收官并获 `macos-26` CI 全绿）

- **公开仓库**：`https://github.com/TvTjiesen/wanzai-ios`（`Apache-2.0`，署名 `TvTjiesen`）
- **M1 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51970632154`（提交 `43efdb3`，`Xcode 26.6` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，耗时 `10m45s`）。
  - **单测**：`swift test` **7 套件 / 18 项通过** + `xcodebuild test` **1 套件 / 4 项通过** = **8 套件 / 22 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`533K` / Artifact zip `541,310 bytes`，`expired: false`）。
- **M2 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51987747448`（提交 `8dacb4e`，`Xcode 26.6` `17F113` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，Job 执行 `6m50s`）。
  - **单测**：`swift test` **16 套件 / 55 项通过**（`0.061s`）+ `xcodebuild test` **1 套件 / 6 项通过**（`0.096s`）= **17 套件 / 61 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`791K` / Artifact zip `802,582 bytes`，Artifact ID `17927668995`，`expired: false`）。
- **M3 + M4 合并已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/52065886913`（提交 `4ba1c54`，`Xcode 26.6` `17F113` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，Job 执行 `7m59s`）。
  - **单测**：`swift test` **20 套件 / 69 项通过** + `xcodebuild test` **1 套件 / 9 项通过** = **21 套件 / 78 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`1.4M` / Artifact zip `1,453,250 bytes`，Artifact ID `17958557937`，`expired: false`）。
  - **包内已验证内容**：
    - `Payload/WanzaiApp.app/WanzaiApp`
    - `Payload/WanzaiApp.app/PlugIns/WanzaiWidgets.appex/WanzaiWidgets` + `Info.plist`
    - `Payload/WanzaiApp.app/{zh-Hans,zh-Hant,en,ja,ko}.lproj/Localizable.strings`（由 `65` Key × `5` 语 = `325` 条 `Localizable.xcstrings` 编译生成）
  - **M3 交付范围**：`PortalParsers`（顶层 `rows` 与 `data` 两族严格分离、未读未知返回 `nil`）、`TronParsers`、`Cjh52Parsers`、`LiveCampusRepositories`（绑定 `AccountEpoch` + `retainCachedOnFailure` + `TodoBoardAggregator` 来源内去重）、`QrScannerSheetView`（`AVFoundation` `.qr` + 模拟器/无权限手动粘贴降级）、`AppGraph` 实时刷新接线与 `HomeSectionView` 下拉刷新/诚实角标。
  - **M4 交付范围**：`CourseReminderPlanner` + `LocalReminderService`（`UserNotifications`）、`TodayScheduleSnapshot` + `ClassActivityAttributes` + `LiveActivityService`（`ActivityKit` 灵动岛）、`ThemePreferencesStore` 持久化、`WanzaiWidgets` 小组件扩展（Small / Medium / `accessoryRectangular`，免付费证书 App Group）及五语 `Localizable.xcstrings`。
  - **Windows 静态审计**：全仓 **91 个文件 / 80 个 `.swift` 文件**括号/引号配对零错误、零 PII、无私建 `URLSession`、无 `#available(iOS 26` 降级分支，根目录 `.md` 合规。
  - **合并 CI 修复记录**：`3918b24`（`TronParsers.swift:22` `Double.map(String.init)` 消歧）与 `4ba1c54`（清理 `project.yml` `schemes` 下重复粘贴的 `WanzaiWidgets` 块）。
- **真机前打磨与模拟器视觉 QA 已验证事实（`macos-26` CI 全绿）**：
  - **两轮云端 `iPhone 17 Pro / iOS 26.5` 模拟器实拍 QA**：`ui-snapshots.yml` Run `52076951384`（14 图）+ Run `52080856853`（**16 张全量纯 `zh-Hans` PNG + 42.6 MB `walkthrough-light.mp4`**），修复深色模式自适应玉青 `#7FD1C6` 对比度、`AiBall` 深色光晕与原生 `.popover`、`Apps` 4×2 平衡网格去重、搜索键盘间距、快捷入口提示语上移、外观预览中文化及 `card-todos`/`card-rollcall`/`ai-ball-orb` 无障碍标识。
  - **最新正式 CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/52093027306`（提交 `335bb84`，`Xcode 26.6` `17F113` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，Job 执行 `8m45s`）。
  - **单测**：`swift test` **21 套件 / 74 项通过**（`9.589s`）+ `xcodebuild test` **1 套件 / 12 项通过**（`9.422s`）= **22 套件 / 86 项 0 失败**。
  - **最新产物**：无签 `WanzaiApp-unsigned-ipa`（`1.4M` / Artifact zip `1,499,224 bytes`，Artifact ID `17970031527`，`expired: false`）。
  - **打磨内容**：`WanzaiApp` 切至 `AppGraph.production()`（真实 `KeychainSecureStore` + `UserDefaults` 主题持久化 + 首帧后异步会话恢复）、`TimetableSectionView` 周次与周一~周日过滤、`NotifySectionView` 下拉刷新与 `liveUnreadCount`、`SettingsSectionView` 诚实账号卡与 `QuickActionsEditorView`、修复 `TronclassClient` 持续 `401` 误报 `parse` 的真实 Bug，并补齐 `PreM5CoverageTests` 与 3 项 App 冒烟测试。

- **1:1 视觉对齐重构已验证事实（`macos-26` CI 全绿 + iDroid 侧载已触发）**：
  - **2026-12-27 iDroid 实机验收反馈**：旧版 SwiftUI 视图层过度模板化，与安卓真源「柒合院」差距过大。
  - **本轮重构（已获 `macos-26` CI 全绿）**：保持 `WanzaiCore` 100% 不动，通过 4 批并行 DSH 工人（`casa / gpt-6.1-sol`，命令级代理 `127.0.0.1:7897`）完成全部 5 大板块 9 个 UI 文件 1:1 视觉重构：
    - `WanzaiDesignSystem.swift`：7 档 `SkyPresetID`（跟随时间/清晨/黄昏/夜航/青灰/极光/樱雾）、`HomeSkyView` 3 段天光+日月星芒+远近双山脊+48 站 smoothstep 羽化、`CountdownRingView`（49pt/4.4pt 平头弧）、`WanzaiCoursePalette`（10 色 WakeUp 风格色盘）
    - `AiBallView.swift`：96pt 暖瓷白 3D 球（`#F6F3EE → #F3F0E9 → #D6D3CD`）+ `#111516` 胶囊双眼 + 多阶段表情与原生 `.popover`
    - `LiquidGlassChrome.swift`：`FocusGlassCardContainer`（38pt 连续圆角原生 Liquid Glass + 细高光边 + 读取/异常描边）
    - `WanzaiMainShell.swift`：4 主 Tab 悬浮玻璃胶囊 + 独立分体圆形 `设置` 按钮（全板块可达）
    - `HomeSectionView.swift`：大日期天光头图 + 骑跨状态球 + 焦点玻璃卡 + 倒计时环 + 双胶囊按钮 + 4 列快捷入口 + 签到横幅 + 今日日程 + 校园跑卡
    - `TimetableSectionView.swift`：默认 WakeUp 整周矩阵网格（左轴节次×5/7 列星期、竖向合并色块、左缘 3pt 色脊）+ 周次校准弹窗 + 按天日程切换
    - `NotifySectionView.swift` / `AppsSectionView.swift` / `SettingsSectionView.swift`：34pt 内联状态球、轻量纸面列表与未读筛选、应用 4 列图标网格+扫一扫+折叠网页服务、设置页连接状态卡与 7 档天空壁纸可视化选板
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/52127423523`（提交 `207bd32`，`8m14s` 全绿）。
  - **单测**：`swift test` (`WanzaiCore`) **74 项 / 0 失败**（`9.605s`）+ `xcodebuild test` (`WanzaiAppSmokeTests`) **12 项 / 0 失败**（`9.291s`）= **86 项 / 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（Artifact ID `17983994602`，zip `1,732,274 B`，IPA `1,749,531 B`，`sha256:89b823b3...`），已推送至连接设备并通过 MediaStore URI 拉起 iDroid `InstallActivity` 安装。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 100% | — | `macos-26`（Xcode 26.6）全绿：`8` 套件 `22` 项单测 `0` 失败，无签 IPA `541,310 B` zip |
| M2 核心协议与安全底座（7 路数据源） | 25% | 100% | — | `macos-26` CI `51987747448` 全绿：`17` 套件 `61` 项单测 `0` 失败，无签 IPA `802,582 B` zip |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 100% | — | `macos-26` CI `52065886913` / `52093027306` 全绿 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 100% | — | `macos-26` CI `52065886913` / `52093027306` 全绿：`WanzaiWidgets.appex` + 五语 `Localizable.strings` |
| M5 视觉 1:1 对齐、实机联调与动效精修 | 10% | 40% | +40% | 9 个 UI 文件 1:1 重构通过 CI `52127423523`（86 项 0 失败），新 IPA（`1,749,531 B`）已推入手机拉起 iDroid 安装；待杰森肉眼验收与真号联调 |
