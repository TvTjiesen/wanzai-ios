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
- **真机前打磨批次已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/52071225026`（提交 `f83f3d5`，Job 执行 `11m0s`）。
  - **单测**：`swift test` **21 套件 / 74 项通过**（`9.496s`）+ `xcodebuild test` **1 套件 / 12 项通过**（`9.224s`）= **22 套件 / 86 项 0 失败**。
  - **最新产物**：无签 `WanzaiApp-unsigned-ipa`（`1.4M` / Artifact zip `1,490,433 bytes`，Artifact ID `17960757756`，`expired: false`）。
  - **打磨内容**：`WanzaiApp` 切至 `AppGraph.production()`（真实 `KeychainSecureStore` + `UserDefaults` 主题持久化 + 首帧后异步会话恢复）、`TimetableSectionView` 周次与周一~周日过滤、`NotifySectionView` 下拉刷新与 `liveUnreadCount`、`SettingsSectionView` 诚实账号卡与 `QuickActionsEditorView`、修复 `TronclassClient` 持续 `401` 误报 `parse` 的真实 Bug，并补齐 `PreM5CoverageTests` 与 3 项 App 冒烟测试。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 100% | — | `macos-26`（Xcode 26.6）全绿：`8` 套件 `22` 项单测 `0` 失败，无签 IPA `541,310 B` zip |
| M2 核心协议与安全底座（7 路数据源） | 25% | 100% | — | `macos-26` CI `51987747448` 全绿：`17` 套件 `61` 项单测 `0` 失败，无签 IPA `802,582 B` zip |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 100% | — | `macos-26` CI `52065886913` / `52071225026` 全绿 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 100% | — | `macos-26` CI `52065886913` / `52071225026` 全绿：`WanzaiWidgets.appex` + 五语 `Localizable.strings` |
| M5 实机联调、真号验证与动效精修 | 10% | 0% | — | 真机前打磨与单测扩充已验证（`22` 套件 `86` 项 `0` 失败，最新 IPA `1,490,433 B` zip），待侧载 iPhone 实机验收 |
