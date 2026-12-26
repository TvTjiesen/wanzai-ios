# STATUS.md — 柒合院 iOS（Wanzai iOS）项目状态板

> **维护规则**：仅由总大脑在里程碑推进或验证完成后更新顶部快照；严禁在根目录另建散落进度 `.md`。
> **诚实边界**：严格区分「Windows 静态代码与审核已验证」「macOS CI `xcodebuild` 已实测」「真机已验收」。未经真实 macOS Xcode 编译通过前不得标为已完成。

---

## 当前快照（2026-12-27 · M1 + M2 双双 100% 收官并获 `macos-26` CI 全绿）

- **公开仓库**：`https://github.com/TvTjiesen/wanzai-ios`（`Apache-2.0`，署名 `TvTjiesen`）
- **M1 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51970632154`（提交 `43efdb3`，`Xcode 26.6` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，耗时 `10m45s`）。
  - **单测**：`swift test` **7 套件 / 18 项通过** + `xcodebuild test` **1 套件 / 4 项通过** = **8 套件 / 22 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`533K` / Artifact zip `541,310 bytes`，`expired: false`）。
- **M2 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51987747448`（提交 `8dacb4e`，`Xcode 26.6` `17F113` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，Job 执行 `6m50s`）。
  - **单测**：`swift test` **16 套件 / 55 项通过**（`0.061s`）+ `xcodebuild test` **1 套件 / 6 项通过**（`0.096s`）= **17 套件 / 61 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`791K` / Artifact zip `802,582 bytes`，Artifact ID `17927668995`，`expired: false`）。
  - **交付范围**：
    - **Session & 安全底座**：`AccountEpoch`（代际隔离 + SHA-256 owner 摘要）、`SecureStore`（`InMemorySecureStore` + `KeychainSecureStore` 使用 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）、6 路 `Sessions` + `SessionTransaction.clearAll()` 原子清理、`ResponseCache`（SHA-256 哈希落盘 + `bindEpoch`）。
    - **网络层 & 认证**：`HzcuError`、`HzcuModels`（纯 `Sendable` `JSONValue`，`rows` 优先顶层 `raw["rows"]`）、`HzcuCookieJar`（精确 Host 分桶防串域）、`HzcuClient`（唯一出口 + `URLSessionHTTPTransport` 禁用 OS Cookie 与自动重定向 + 串行 `rateLimiter.gate` + 读操作 401 续期重放）、`HzcuCasForm`、`HzcuCasService`。
    - **7 路协议与解析器**：`PortalApi`、`TronclassClient`、`Cjh52Client`、`SztyClient`（6 个只读接口 + 1.8s 独立串行限流）与 `SztyParsers`/`parseSztyPaste`、`JwTimetableParser`/`JwScoreSummarizer`、`ZyFirstLoginSync`/`ZyReplayURLs`/`QrPayloadParser`。
    - **App 接线与 Web 引擎**：`AppGraph` 挂载 `LiveServices` 后台成对恢复会话（修复了 `AccountEpoch` 激活顺序导致 `CookieJar` 被清空的真实 Bug）、`LoginSheetView`、`WanzaiWebShellView`（可见官方 `WKWebView`）、`JwWebEngine`（受控隐藏 `WKWebView`）、`SztyDemoView` 合规剪贴板解析与设置页缓存清理。
  - **Windows 静态审计**：全仓 **73 个文件 / 63 个 `.swift` 文件**括号/引号配对零错误、零 PII、无私建 `URLSession`、无 `#available(iOS 26` 降级分支，ATS 仅放行 `hzcu.edu.cn` 子域 HTTP 明文、禁止全网明文。
- **本轮 CI 实测修复记录**：
  - `d7cae71`：修复 Swift 6 `Optional.flatMap` 误命中 `String.flatMap`、`Self.` 默认参数、`NSLock` 异步上下文调用（含 3 个单测 mock）。
  - `6820eac`：补齐 `PortalApi.markMessageRead(id:)` 缺失参数标签。
  - `8dacb4e`：修复 `AppGraph.restorePairedSession()` 与 `loginPortal(...)` 中 `epoch.activate` 误清 `CookieJar` 的真实顺序 Bug（由 `WanzaiAppSmokeTests` 捕获）。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 100% | — | `macos-26`（Xcode 26.6）全绿：`8` 套件 `22` 项单测 `0` 失败，已产出无签 `WanzaiApp-unsigned-ipa`（`541,310 B` zip） |
| M2 核心协议与安全底座（7 路数据源） | 25% | 100% | +60% | `macos-26` CI `51987747448` 全绿：`17` 套件 `61` 项单测 `0` 失败，无签 `WanzaiApp-unsigned-ipa`（`802,582 B` zip）；修复 `AccountEpoch`/`CookieJar` 恢复顺序 Bug |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 0% | — | M1 已落 Demo 态主壳、状态球、搜索与二级页；待接入真实 7 路仓库、实数据搜索与 `VisionKit`/`AVFoundation` 扫码签到 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 0% | — | 待排期（`Localizable.xcstrings`、`UserNotifications`、`ActivityKit`、`WidgetKit`） |
| M5 实机联调、真号验证与动效精修 | 10% | 0% | — | 待 M1–M4 交付后侧载 iPhone 实测 |
