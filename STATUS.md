# STATUS.md — 柒合院 iOS（Wanzai iOS）项目状态板

> **维护规则**：仅由总大脑在里程碑推进或验证完成后更新顶部快照；严禁在根目录另建散落进度 `.md`。
> **诚实边界**：严格区分「Windows 静态代码与审核已验证」「macOS CI `xcodebuild` 已实测」「真机已验收」。未经真实 macOS Xcode 编译通过前不得标为已完成。

---

## 当前快照（2026-12-27 · M1 100% 收官 / M2 第一阶段代码已推送待 CI 机器分配）

- **公开仓库**：`https://github.com/TvTjiesen/wanzai-ios`（`Apache-2.0`，署名 `TvTjiesen`）
- **M1 已验证事实（`macos-26` CI 全绿）**：
  - **CI Run**：`https://github.com/TvTjiesen/wanzai-ios/actions/runs/51970632154`（提交 `43efdb3`，`Xcode 26.6` / `Apple Swift version 6.3.3` / `iPhoneOS26.5.sdk`，耗时 `10m45s`）。
  - **单测**：`swift test` **7 套件 / 18 项通过** + `xcodebuild test` **1 套件 / 4 项通过** = **8 套件 / 22 项 0 失败**。
  - **产物**：无签 `WanzaiApp-unsigned-ipa`（`533K` / Artifact zip `541,310 bytes`，`expired: false`）。
- **M2 第一阶段已落盘并推送（提交 `3dc106a`，23 文件 / +2471 行）**：
  - **Session & 安全底座**：`AccountEpoch`（代际隔离 + SHA-256 owner 摘要）、`SecureStore`（`InMemorySecureStore` + `KeychainSecureStore` 使用 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）、6 路 `Sessions` + `SessionTransaction.clearAll()` 原子清理。
  - **网络层 & 认证**：`HzcuError`、`HzcuModels`（纯 `Sendable` `JSONValue`，`rows` 优先顶层 `raw["rows"]`）、`HzcuCookieJar`（精确 Host 分桶防串域）、`HzcuClient`（唯一出口 + `URLSessionHTTPTransport` 禁用 OS Cookie 与自动重定向 + 串行 `rateLimiter.gate` + 读操作 401 续期重放）、`HzcuCasForm`（双模板 `fm1` 解析 + 拒绝明文密码）、`HzcuCasService`（逐跳重定向探测 + 双语错密拒不重试 + 原子落盘）。
  - **三路核心客户端**：`PortalApi`（严格区分 form/JSON 包体）、`TronclassClient`（独立 `TronHTTPTransport` 读 `x-session-id`）、`Cjh52Client`（复用 `HzcuClient` + `Cjh52Signature` + `null → []`）。
  - **App 接线与测试**：`AppGraph` 挂载 `LiveServices` 后台成对恢复会话（Demo 态零 Keychain 污染）、新增原生 `LoginSheetView`、`AccountsOverviewView` 会话操作；新增 5 套 mock 单元测试（`HzcuCookieJarTests`、`SecureStoreAndSessionTests`、`HzcuCasFormTests`、`HzcuClientAndCasServiceTests`、`PortalTronCjh52ClientsTests`）及 `WanzaiAppSmokeTests` 恢复用例。
  - **Windows 静态审计**：全仓 **62 个文件 / 52 个 `.swift` 文件**括号/引号配对零错误、零 PII、无私建 `URLSession`、无 `#available(iOS 26` 降级分支，ATS 仅放行 `hzcu.edu.cn` 子域 HTTP 明文、禁止全网明文。
- **M2 第一阶段待验项（严禁虚报通过）**：
  - CI 运行 `https://github.com/TvTjiesen/wanzai-ios/actions/runs/51977829691`（提交 `3dc106a`）及重跑均因 GitHub **`macos-26` arm64 Runner 池临时容量拥塞**（连续两次 15 分钟未分配到机器）自动取消，**尚未进入编译与单测步骤**；M2 暂记 **40%**（待 CI 绿灯后再升至 70%）。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 100% | — | `macos-26`（Xcode 26.6）全绿：`8` 套件 `22` 项单测 `0` 失败，已产出无签 `WanzaiApp-unsigned-ipa`（`541,310 B` zip） |
| M2 核心协议与安全底座（7 路数据源） | 25% | 40% | +40% | 第一阶段 23 文件已推送（`3dc106a`）并通过 Windows 静态审计；因 `macos-26` Runner 拥塞暂未完成 CI 编译实测，待复跑 |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 0% | — | M1 已落 Demo 态主壳、状态球、搜索与二级页；待 M2 完成后接入真实 7 路与扫码签到 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 0% | — | 待排期（`Localizable.xcstrings`、`UserNotifications`、`ActivityKit`、`WidgetKit`） |
| M5 实机联调、真号验证与动效精修 | 10% | 0% | — | 待 M1–M4 交付后侧载 iPhone 实测 |
