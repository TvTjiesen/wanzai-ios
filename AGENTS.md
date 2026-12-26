# AGENTS.md — 柒合院 iOS（Wanzai iOS）工程与多 AI 协作规范

> **唯一规范真源**：开工前先读本文件与 `STATUS.md` 顶部快照。
> 本仓库为**公开仓库**，所有文件严格脱敏（零真实姓名、零真实学号、零本机绝对路径、零设备序列号、零凭据/抓包）。

---

## 1. 架构与安全红线（1:1 对齐 Android 真源）

1. **最低系统与语言**：仅支持 **iOS 26.0+**，使用 **Swift 6.0** + `SWIFT_STRICT_CONCURRENCY: complete` + SwiftUI + `@Observable`。直接采用系统原生 Liquid Glass API（`GlassEffectContainer`、`.glassEffect(_:in:)`、`.glassEffectID(_:in:)`、`.navigationTransition(.zoom(sourceID:in:))`、`.matchedTransitionSource(id:in:)`、`.tabBarMinimizeBehavior(.onScrollDown)`），不引入第三方模糊栈或 iOS 17/18 降级分支。
2. **唯一组合根 `AppGraph` & 全局唯一 `HzcuClient`**：
   - 全应用只允许存在一个 `AppGraph` 与一个 `HzcuClient`（以及一个 Host 分桶 `HzcuCookieJar`）。严禁任何视图或仓库私建独立 `URLSession` 或 Cookie 存储。
   - 后台异步任务必须挂在应用级域上（`AppGraph.fetch`），避免视图消失/切 Tab 取消请求污染仓库状态。
3. **严格串行限流（`HzcuRateLimiter`）**：
   - 全局最小间隔 **`1000ms`**，单端点最小间隔 **`2000ms`**，基于单调时钟（`DispatchTime.now().uptimeNanoseconds`），**禁止**改成突发令牌桶。
   - Swift `actor` 在 `await` 挂起点可重入，必须用显式 FIFO 异步队列（`CheckedContinuation`）确保同一时刻仅一个请求在闸门内执行。
4. **ATS 与加密边界**：
   - `Info.plist` 必须保持 `NSAllowsArbitraryLoads = false`，仅在 `NSExceptionDomains` 中为 `hzcu.edu.cn`（含子域）放行 HTTP 明文（因学校 CAS/门户仅开 80 端口）。
   - CAS 密码加密：`AES-128-ECB + PKCS#7`（公开 16 字节前端密钥 `"c6dda3852e2d4be2"`），使用系统 `CommonCrypto`（`CCCrypt`）。
   - CJH52 签名：`CryptoKit.Insecure.MD5` + 16 位 `[A-Za-z]` nonce（`X-BD` / `X-XW` / `X-QW`）。
   - 凭据存储：仅允许 iOS Keychain Services（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）。
5. **脱敏红线（`Redaction`）**：
   - 日志、异常、界面摘要一律先过 `Redaction.redact` / `Redaction.sanitizedRequestURI`：先剥离 URL（含 `;jsessionid=` 与 query），再剥离 header 与表单字段，只记 host 与参数名，**永不记录值、Token、Cookie 或密码**。
   - 响应摘要先判 HTML 再判 JSON。
6. **缓存韧性与诚实状态**：
   - 强制 `retainCachedOnFailure` 语义：刷新失败保留旧缓存不清空；拿不到的数据展示 `未知 / —`，绝不伪造成功状态。
7. **`AiBall` 状态球红线**：
   - 首页状态球**严禁做成 LLM 聊天机器人**！它是挂载在首页「此刻」玻璃卡肩部的真实业务状态感知球（`waiting` / `reading` / `error` / `unknown` / `ready`），保留点按看向触点、双击单圈自旋、限幅 12pt 跟手拖动与临界阻尼回弹、长按查看真实状态与卡片微弱反向视差。
8. **智云课堂同步边界**：
   - 仅打开官方已验证的智云课堂入口于可见 `WKWebView` 中完成统一身份认证同步；严禁抽取/注入 Cookie 或保存/回放明文密码。
9. **零 PII 演示数据**：
   - 离线 Demo 模式固定使用虚构演示账号（`"20260001"`）与虚构姓名（`"林屿"`），纯内存运行，零磁盘/网络污染。

---

## 2. 验证诚实边界与仓库治理

- **Windows 宿主无本地 Swift/Xcode 工具链**：所有构建与单测真相均以 **GitHub Actions `macos-26` runner** 的真实 `swift test` 与 `xcodebuild test` 结果为准。未经真实 macOS Xcode 编译/单测通过的代码，**严禁宣称「编译通过 / 功能已完成」**。
- **根目录文档铁律**：仓库根目录仅允许维护 `README.md`、`AGENTS.md`、`STATUS.md`；Worker 严禁在根目录新建散落阶段报告或交接 `.md` 文件。
- **公开署名**：统一使用 `TvTjiesen`（Apache-2.0）。
