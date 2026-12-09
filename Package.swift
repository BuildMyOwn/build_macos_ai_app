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
        .library(name: "WorkbenchUI", targets: ["WorkbenchUI"]),
        .executable(name: "WorkbenchApp", targets: ["WorkbenchApp"]),
        .executable(name: "WorkbenchShots", targets: ["WorkbenchShots"]),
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

        // 应用壳视图：主窗口 / 设置 / 菜单栏 / 命令面板。只依赖 Kit，
        // 单独成库是为了让截图工具能复用同一批视图。
        .target(name: "WorkbenchUI", dependencies: ["WorkbenchKit"]),

        // 应用入口：只负责场景（WindowGroup / Settings / MenuBarExtra）。
        .executableTarget(
            name: "WorkbenchApp",
            dependencies: ["WorkbenchFactory", "WorkbenchKit", "WorkbenchUI"]
        ),

        // 截图工具：用 ImageRenderer 把壳视图渲染成 docs/screenshots/*.png。
        .executableTarget(
            name: "WorkbenchShots",
            dependencies: [
                "WorkbenchFactory",
                "WorkbenchKit",
                "WorkbenchUI",
                "WorkbenchPluginSettings",
                "WorkbenchPluginCommand",
                "WorkbenchPluginNotes",
                "WorkbenchPluginAgent",
            ]
        ),

        // 架构测试：直接读 Package.swift 与插件源码，校验依赖方向。
        // 它不依赖任何目标，所以放在最后、单独成组。
        .testTarget(name: "WorkbenchArchitectureTests"),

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
