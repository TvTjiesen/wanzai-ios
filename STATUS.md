# STATUS.md — 柒合院 iOS（Wanzai iOS）项目状态板

> **维护规则**：仅由总大脑在里程碑推进或验证完成后更新顶部快照；严禁在根目录另建散落进度 `.md`。
> **诚实边界**：严格区分「Windows 静态代码与审核已验证」「macOS CI `xcodebuild` 已实测」「真机已验收」。未经真实 macOS Xcode 编译通过前不得标为已完成。

---

## 当前快照（2026-12-26 · M1 静态代码与 CI 骨架就绪）

- **目标**：独立仓库，仅支持 **iOS 26.0+**（100% 原生 Liquid Glass），Swift 6.0 + `SWIFT_STRICT_CONCURRENCY: complete`，XcodeGen（`project.yml`）+ GitHub Actions `macos-26` 自动单测与无签 `.ipa` 打包。
- **已验证事实（Windows 静态审计）**：
  - 全仓共 **44 个文件**（含 **34 个 `.swift` 文件**、3 个 `Assets.xcassets` JSON、2 个 YAML 配置、根目录仅 `README.md` / `AGENTS.md` / `STATUS.md`）。
  - `Packages/WanzaiCore`（19 个文件：12 个源码/清单 + 7 套 XCTest）：`HzcuEndpoints`、`Redaction`、`HzcuRateLimiter`（FIFO 严格串行锁 `gate(path:action:)`，全局 `≥1000ms` / 单端点 `≥2000ms`）、`HzcuCasCrypto`（`CommonCrypto` AES-128-ECB + PKCS#7，已知向量 `"Passw0rd!"` → `"NDujZ9CcEZlFoAr42lwuAA=="`）、`Cjh52Signature`（`CryptoKit.Insecure.MD5`，`X-BD`/`X-XW`/`X-QW`）、`ListState`（`retainCachedOnFailure`）、`SchoolPeriods`（11 组观测区间自洽）/ `SchoolCalendar`、`CampusModels`、`DemoCampusData`（纯虚构账号 `20260001` / `林屿`，零 PII）、`UnifiedSearchEngine`（多词 AND + 拼音别名 + 容错评分）。
  - `Sources/WanzaiApp`（14 个 Swift 文件）+ `Tests/WanzaiAppTests/WanzaiAppSmokeTests.swift`：纯原生 iOS 26 Liquid Glass 封装（`GlassEffectContainer` / `.glassEffect` / `.tabBarMinimizeBehavior` / `.navigationTransition(.zoom)`）、`AiBallView` 真实业务状态球（`SpatialTapGesture` 视线跟随、双击自旋、12pt 限幅拖动回弹 + 卡片反向视差、长按状态提示）、四主区 + 独立圆形「设置」与 Spotlight 搜索、五套背景预设、全部 Demo 业务二级页。
  - 静态审计通过：零真实姓名/学号/本机路径/设备序列号/全网明文放行、3 个 JSON 有效、2 个 YAML 无制表符、34 个 Swift 文件括号/引号配对零错误、无直接 `URLSession` 私建、无 `#available(iOS 26` 降级分支。
- **待验项（未通过前不宣称「编译通过 / 已完成」）**：
  - 仓库尚未推送至 GitHub；**`macos-26` CI（`swift test`、`xcodegen`、`xcodebuild test`、无签 `.ipa`）尚未实跑**。
  - M1 剩余 40% 在 `macos-26` CI 全绿并产出 `.ipa` 后解锁。
- **DSH 派单记录**：
  - `fuli-62sol`（401）、`kscsnkli`（401）、`workbuddy-fast`（401）、`agentrouter`（503）、`casa/gpt-6.2-sol`（503）、`dsh-codearts`（插件版本不兼容）均暂不可用；
  - `casa/gpt-6.1-sol` 完成 Wave 1 `DesignSystem`（exit 0）、`WanzaiCore` 全量落盘（收尾网络超时）及 Wave 2 核心 8 文件（超时后由总大脑核对并补齐剩余 4 文件、修正 `Cjh52Signature` / `HzcuEndpoints` / `Redaction` / `HzcuRateLimiter` / `UnifiedSearchEngine` / 7 套测试与跨文件契约对齐，清理越界 `Demo/` 目录）。

---

## M1–M5 加权里程碑总表

| 交付阶段 | 权重 | 最新进度 | 变化 | 现状说明 |
|---|---:|---:|---:|---|
| M1 工程脚手架、CI 与离线 Demo 主壳 | 15% | 60% | +60% | 44 文件骨架、iOS 26 Liquid Glass、Demo 主壳、CI 与 Windows 静态审计通过；待 `macos-26` CI 实跑全绿解锁剩余 40% |
| M2 核心协议与安全底座（7 路数据源） | 25% | 0% | — | `WanzaiCore` 已落盘端点/脱敏/限流/CAS加密/CJH52签名基础件；待 M1 CI 验证后移植 `HzcuClient`/Cookie罐/Keychain/7 路仓库 |
| M3 首页状态球、Spotlight 与全业务页 | 30% | 0% | — | M1 已落 Demo 态主壳、状态球、搜索与二级页；待 M2 完成后接入真实 7 路与扫码签到 |
| M4 主题自定义、五语与 iOS 平台扩展 | 20% | 0% | — | 待排期（`Localizable.xcstrings`、`UserNotifications`、`ActivityKit`、`WidgetKit`） |
| M5 实机联调、真号验证与动效精修 | 10% | 0% | — | 待 M1–M4 交付后侧载 iPhone 实测 |
