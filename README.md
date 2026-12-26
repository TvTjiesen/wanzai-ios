# 柒合院 · iOS 26 原生版（Wanzai iOS）

浙大城市学院校园聚合入口的 **原生 iOS 26 重写**：Swift 6 + SwiftUI + `@Observable` + 原生 Liquid Glass。

> 个人学习项目，与学校官方无关。仓库为公开仓库，不含任何真实姓名、学号、密码、Cookie、Token、设备序列号或本机绝对路径。

## 设计原则

- **仅支持 iOS 26.0+**：直接使用系统原生 `GlassEffectContainer`、`.glassEffect(_:in:)`、`.glassEffectID(_:in:)`、`.navigationTransition(.zoom(sourceID:in:))` 与 `.tabBarMinimizeBehavior(.onScrollDown)`，无旧系统兼容包袱。
- **保留柒合院核心体验**：四大主区（首页 / 课表 / 通知 / 应用）+ 独立圆形「设置」入口、全站 0ms Spotlight 搜索（多词 AND、拼音首字母、容错评分）、首页真实业务状态球（`AiBall`，非聊天机器人）、五套算过对比度的背景预设与完整离线 Demo 模式。
- **架构与安全红线**：全局唯一 `AppGraph` 与 `HzcuClient`（Host 分桶 Cookie 罐）、严格串行限流（全局 ≥ 1000ms / 单端点 ≥ 2000ms）、ATS 仅对 `hzcu.edu.cn` 及其子域放行明文、日志强制脱敏、凭据仅存 Keychain。

## 目录结构

```text
wanzai-ios/
├── project.yml                         # XcodeGen 工程真源
├── .github/workflows/ios-ci.yml        # macos-26 自动构建、单测与无签 .ipa 打包
├── Packages/WanzaiCore/                # 纯 Swift 6 核心包（协议/加密/限流/脱敏/课表/搜索/Demo）
├── Sources/WanzaiApp/                  # iOS 26 SwiftUI 主工程
│   ├── App/                            # 入口与唯一组合根 AppGraph
│   ├── DesignSystem/                   # Liquid Glass 适配层、背景预设、动效与 AiBall 状态球
│   ├── Navigation/                     # 主壳 TabView、分体控制钮与 Route 路由
│   ├── Features/                       # 首页 / 课表 / 通知 / 应用 / 设置 / 搜索 / 业务页
│   └── Resources/                      # Info.plist（ATS 限定域）与 Assets.xcassets
└── Tests/WanzaiAppTests/               # App 层冒烟测试
```

## 构建与验证（macOS / Xcode 26）

```bash
# 1. 运行核心包单测
swift test --package-path Packages/WanzaiCore

# 2. 生成 Xcode 工程（需安装 XcodeGen）
xcodegen generate

# 3. 模拟器运行 App 测试（无签）
xcodebuild test -project WanzaiApp.xcodeproj -scheme WanzaiApp \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO

# 4. 打包无签设备 .ipa（通过 GitHub Actions macos-26 自动执行）
xcodebuild build -project WanzaiApp.xcodeproj -scheme WanzaiApp \
  -configuration Release -sdk iphoneos -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM=""
```

## 署名与许可

- 代码署名：`TvTjiesen`（[GitHub](https://github.com/TvTjiesen)）
- 许可证：[Apache License 2.0](LICENSE)
