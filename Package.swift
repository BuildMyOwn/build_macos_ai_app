// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Workbench",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "WorkbenchKit", targets: ["WorkbenchKit"]),
        .library(name: "WorkbenchPluginSettings", targets: ["WorkbenchPluginSettings"]),
        .library(name: "WorkbenchPluginCommand", targets: ["WorkbenchPluginCommand"]),
        .library(name: "WorkbenchPluginNotes", targets: ["WorkbenchPluginNotes"]),
        .library(name: "WorkbenchPluginAgent", targets: ["WorkbenchPluginAgent"]),
        .executable(name: "WorkbenchApp", targets: ["WorkbenchApp"]),
    ],
    targets: [
        // 基础设施层：日志、设置、事件总线、钥匙串、插件契约。
        // 它不依赖任何插件，也不依赖 SwiftUI 之外的框架。
        .target(name: "WorkbenchKit"),

        // 插件层：每个插件只依赖 Kit，插件之间互不依赖。
        .target(name: "WorkbenchPluginSettings", dependencies: ["WorkbenchKit"]),
        .target(name: "WorkbenchPluginCommand", dependencies: ["WorkbenchKit"]),
        .target(name: "WorkbenchPluginNotes", dependencies: ["WorkbenchKit"]),
        .target(name: "WorkbenchPluginAgent", dependencies: ["WorkbenchKit"]),

        // 组合根：装配宿主 + 注册插件。唯一「知道所有插件」的地方。
        .target(
            name: "WorkbenchFactory",
            dependencies: [
                "WorkbenchKit",
                "WorkbenchPluginSettings",
                "WorkbenchPluginCommand",
                "WorkbenchPluginNotes",
                "WorkbenchPluginAgent",
            ]
        ),

        // 应用壳：只负责场景与界面骨架，内容全部来自宿主汇总的插件贡献。
        .executableTarget(
            name: "WorkbenchApp",
            dependencies: ["WorkbenchFactory", "WorkbenchKit"]
        ),

        .testTarget(name: "WorkbenchKitTests", dependencies: ["WorkbenchKit"]),
        .testTarget(
            name: "WorkbenchPluginNotesTests",
            dependencies: ["WorkbenchPluginNotes", "WorkbenchKit"]
        ),
        .testTarget(
            name: "WorkbenchPluginAgentTests",
            dependencies: ["WorkbenchPluginAgent", "WorkbenchKit"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
