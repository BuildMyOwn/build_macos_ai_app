// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Workbench",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "WorkbenchKit", targets: ["WorkbenchKit"]),
        .executable(name: "WorkbenchApp", targets: ["WorkbenchApp"]),
    ],
    targets: [
        // 基础设施层：日志、设置、事件总线、钥匙串、插件契约。
        // 它不依赖任何插件，也不依赖 SwiftUI 之外的框架。
        .target(name: "WorkbenchKit"),

        // 组合根：装配宿主 + 注册插件。唯一「知道所有插件」的地方。
        .target(name: "WorkbenchFactory", dependencies: ["WorkbenchKit"]),

        // 应用壳：只负责场景与界面骨架，内容全部来自宿主汇总的插件贡献。
        .executableTarget(
            name: "WorkbenchApp",
            dependencies: ["WorkbenchFactory", "WorkbenchKit"]
        ),

        .testTarget(name: "WorkbenchKitTests", dependencies: ["WorkbenchKit"]),
    ],
    swiftLanguageModes: [.v6]
)
