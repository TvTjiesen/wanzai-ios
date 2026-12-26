# STATUS.md — 柒合院 iOS（Wanzai iOS）项目状态板

> **维护规则**：仅由总大脑在里程碑推进或验证完成后更新顶部快照；严禁在根目录另建散落进度 `.md`。
> **诚实边界**：严格区分「Windows 静态代码与审核已验证」「macOS CI `xcodebuild` 已实测」「真机已验收」。未经真实 macOS Xcode 编译通过前不得标为已完成。

---

## 当前快照（2026-12-26 · M1 100% 收官）

- **公开仓库**：`https://github.com/TvTjiesen/wanzai-ios`（`Apache-2.0`，署名 `TvTjiesen`）
- **目标**：仅支持 **iOS 26.0+**（100% 原生 Liquid Glass），Swift 6.0 + `SWIFT_STRICT_CONCURRENCY: complete`，XcodeGen（`project.yml`）+ GitHub Actions `macos-26` 自动构建、单测与无签 `.ipa` 打包。
- **已验证事实（`macos-26` CI 实测通过）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51970632154`（提交 `43efdb3`，耗时 `10m45s`，**全步骤通过**）。
  - **工具链**：`Xcode 26.6` / `Apple Swift version 6.3.3 (swiftlang-6.3.3.1.3 clang-2100.1.1.101)` / `iPhoneOS26.5.sdk` / `iPhoneSimulator26.5.sdk`。
  - **`swift test --package-path Packages/WanzaiCore`**：**7 套件 / 18 项测试 / 0 失败**（`0.038s`）：`Cjh52SignatureTests`(3)、`HomeBallFactsTests`(2)、`HzcuCasCryptoTests`(3)、`HzcuRateLimiterTests`(2)、`RedactionTests`(3)、`SchoolScheduleTests`(2)、`UnifiedSearchEngineTests`(3)。
  - **`xcodebuild test`（iOS 26 Simulator）**：**1 套件 / 4 项测试 / 0 失败**（`WanzaiAppSmokeTests`，`0.045s`）。
  - **总计单测**：**8 套件 / 22 项测试 / 0 失败**。
  - **无签设备 `.ipa` 产物**：`WanzaiApp-unsigned-ipa`（`build/WanzaiApp-unsigned.ipa` `533K`，Artifact zip `541,310 bytes`，`expired: false`）。
  - **安全与脱敏审计**：零真实姓名/学号/设备序列号/本机路径/`NSAllowsArbitraryLoads: true`；ATS 仅放行 `hzcu.edu.cn` 子域；Demo 账号固定虚构 `20260001` / `林屿`。
- **修复记录（CI 首轮拦截）**：
  - `e591899` 首轮 CI 精准拦截 `Package.swift` 中 `.iOS(.v26)` 需要 `swift-tools-version: 6.2`；修复提交 `43efdb3` 后 `macos-26` CI 一次全绿通过。
- **待验项**：
  - 真机侧载安装验收、真实校园账号 7 路协议接入（M2）、扫码签到与完整业务页（M3）、五语/灵动岛 Live Activity/WidgetKit（M4）。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 100% | +40% | `macos-26`（Xcode 26.6）全绿：`8` 套件 `22` 项单测 `0` 失败，已产出无签 `WanzaiApp-unsigned.ipa`（`541,310 B` zip） |
| M2 核心协议与安全底座（7 路数据源） | 25% | 0% | — | `WanzaiCore` 基础件（端点/脱敏/限流/CAS加密/CJH52签名）已过单测；待移植 `HzcuClient`/Cookie罐/Keychain/7 路仓库 |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 0% | — | M1 已落 Demo 态主壳、状态球、搜索与二级页；待 M2 完成后接入真实 7 路与扫码签到 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 0% | — | 待排期（`Localizable.xcstrings`、`UserNotifications`、`ActivityKit`、`WidgetKit`） |
| M5 实机联调、真号验证与动效精修 | 10% | 0% | — | 待 M1–M4 交付后侧载 iPhone 实测 |
