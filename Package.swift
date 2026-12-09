// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Workbench",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "WorkbenchKit", targets: ["WorkbenchKit"]),
    ],
    targets: [
        // 基础设施层：日志、设置、事件总线、钥匙串、插件契约。
        // 它不依赖任何插件，也不依赖 SwiftUI 之外的框架。
        .target(name: "WorkbenchKit"),
        .testTarget(name: "WorkbenchKitTests", dependencies: ["WorkbenchKit"]),
    ],
    swiftLanguageModes: [.v6]
)
