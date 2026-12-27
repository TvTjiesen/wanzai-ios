# STATUS.md — 柒合院 iOS（Wanzai iOS）项目状态板

> **维护规则**：仅由总大脑在里程碑推进或验证完成后更新顶部快照；严禁在根目录另建散落进度 `.md`。
> **诚实边界**：严格区分「Windows 静态代码与审核已验证」「macOS CI `xcodebuild` 已实测」「真机已验收」。未经真实 macOS Xcode 编译通过前不得标为已完成。

---

## 当前快照（2026-12-27 · M1 + M2 已 100% CI 全绿 / M3 全部代码与测试已推送待 `macos-26` Runner 分配）

- **公开仓库**：`https://github.com/TvTjiesen/wanzai-ios`（`Apache-2.0`，署名 `TvTjiesen`）
- **M1 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51970632154`（提交 `43efdb3`，`Xcode 26.6` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，耗时 `10m45s`）。
  - **单测**：`swift test` **7 套件 / 18 项通过** + `xcodebuild test` **1 套件 / 4 项通过** = **8 套件 / 22 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`533K` / Artifact zip `541,310 bytes`，`expired: false`）。
- **M2 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51987747448`（提交 `8dacb4e`，`Xcode 26.6` `17F113` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，Job 执行 `6m50s`）。
  - **单测**：`swift test` **16 套件 / 55 项通过**（`0.061s`）+ `xcodebuild test` **1 套件 / 6 项通过**（`0.096s`）= **17 套件 / 61 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`791K` / Artifact zip `802,582 bytes`，Artifact ID `17927668995`，`expired: false`）。
  - **交付范围**：`AccountEpoch`、`SecureStore`（`KeychainSecureStore`）、6 路 `Sessions`、`ResponseCache`、`HzcuClient`、`HzcuCasForm`/`HzcuCasService`、`PortalApi`、`TronclassClient`、`Cjh52Client`、`SztyClient`/`SztyParsers`、`JwTimetableParser`/`JwScoreSummarizer`、`ZyFirstLoginSync`/`ZyReplayURLs`/`QrPayloadParser`、`WanzaiWebShellView`、`JwWebEngine`、`LoginSheetView`、`AppGraph` 会话恢复修复（`d7cae71` / `6820eac` / `8dacb4e`）。
- **M3 已落盘并推送，待 macOS CI 实测（提交 `37357ec`，13 文件 / +1024 -18）**：
  - **核心解析与仓库（DSH Slice 1）**：`PortalParsers`（严格按实测顶层 `rows` 与 `data` 两族解析、未读未知返回 `nil`）、`TronParsers`、`Cjh52Parsers`、`LiveCampusRepositories`（绑定 `AccountEpoch` + `retainCachedOnFailure` 语义 + `TodoBoardAggregator` 来源内去重）。
  - **App 接线与扫码签到**：`QrScannerSheetView`（`AVFoundation` `.qr` 真机扫码 + 模拟器/无权限手动粘贴降级 + `CaptureSessionBox` 隔离并发）、`AppGraph` 挂载 `PortalCampusRepository` + `TronCampusRepository` + `refreshLiveCampusData()`/`handleScannedQrPayload(_:)`、`HomeSectionView` 下拉刷新与诚实状态角标、`RollcallView` 扫码入口（仅解析不自动提交）。
  - **单测（DSH Slice 2 + App 冒烟）**：`PortalParsersTests`、`TronAndTodoRepositoryTests`、`Cjh52ParsersTests` 及 `WanzaiAppSmokeTests`（2 项 M3 用例）。
  - **Windows 静态审计**：全仓 **81 个文件 / 71 个 `.swift` 文件**括号/引号配对零错误、零 PII、无私建 `URLSession`、无 `#available(iOS 26` 降级分支，根目录 `.md` 合规。
  - **CI 阻塞（严禁虚报通过）**：Run `https://github.com/TvTjiesen/wanzai-ios/actions/runs/52053657199`（提交 `37357ec`）因 GitHub **`macos-26` arm64 Runner 池容量拥塞**排队 `15m01s` 后自动取消（`steps_count: 0`，未进入编译与单测步骤）；M3 暂记 **0%**，待实测绿灯后上调至 100%。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 100% | — | `macos-26`（Xcode 26.6）全绿：`8` 套件 `22` 项单测 `0` 失败，已产出无签 `WanzaiApp-unsigned-ipa`（`541,310 B` zip） |
| M2 核心协议与安全底座（7 路数据源） | 25% | 100% | — | `macos-26` CI `51987747448` 全绿：`17` 套件 `61` 项单测 `0` 失败，无签 `WanzaiApp-unsigned-ipa`（`802,582 B` zip）；已修复 `AccountEpoch`/`CookieJar` 恢复顺序 Bug |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 0% | — | 全部 13 文件代码与测试已推送（`37357ec`）并通过 Windows 静态审计；CI `52053657199` 因 `macos-26` Runner 拥塞未分配机器（`steps_count: 0`），待实测 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 0% | — | 待排期（`Localizable.xcstrings`、`UserNotifications`、`ActivityKit`、`WidgetKit`） |
| M5 实机联调、真号验证与动效精修 | 10% | 0% | — | 待 M1–M4 交付后侧载 iPhone 实测 |
