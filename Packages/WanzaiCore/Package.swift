// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WanzaiCore",
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [.library(name: "WanzaiCore", targets: ["WanzaiCore"])],
    targets: [
        .target(name: "WanzaiCore", path: "Sources/WanzaiCore"),
        .testTarget(name: "WanzaiCoreTests", dependencies: ["WanzaiCore"])
    ],
    swiftLanguageModes: [.v6]
)
