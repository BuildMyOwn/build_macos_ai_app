import AppKit
import Foundation
import SwiftUI
import WorkbenchFactory
import WorkbenchKit
import WorkbenchPluginAgent
import WorkbenchPluginCommand
import WorkbenchPluginNotes
import WorkbenchPluginSettings
import WorkbenchUI

/// 把 App 壳视图渲染成 PNG，输出到 `docs/screenshots/`。
///
/// 课程要点：截图工具和 App 用的是**同一批视图**（`WorkbenchUI`），
/// 所以图片不会和真实界面脱节。它与 App 的唯一区别是：
/// - 设置走独立 suite，不读真实用户设置；
/// - 笔记插件换成内存存储，不碰 `~/Library/Application Support`。
///
/// 为什么不用 `ImageRenderer`：在无界面（headless）环境下，`ImageRenderer`
/// 渲染 `List` / `NavigationSplitView` / `TextField` 这类由 AppKit 支撑的控件时
/// 只会得到一张黄底红叉的占位图（这是 AppKit 的「无法离屏绘制」标记，不是真实界面）。
/// 所以这里退回到最朴素的做法：建一个真实的 `NSWindow`，把 `NSHostingView` 塞进去，
/// 跑一小段 runloop 让 SwiftUI 完成布局，再用 `cacheDisplay(in:to:)` 抓图。
/// 这样画出来的是 AppKit 自己画的内容，和屏幕上看到的一致。
///
/// 用法：`swift run WorkbenchShots [输出目录]`
@main
struct WorkbenchShots {
    struct Shot {
        let name: String
        let size: CGSize
        let view: AnyView
    }

    static func main() async {
        await render()
    }

    @MainActor
    private static func render() async {
        // 需要一个 NSApplication 实例，NSWindow 才有东西可画。
        // 用 .regular + activate：窗口必须真的上屏并成为 key window，AppKit 才会去画。
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        application.activate(ignoringOtherApps: true)

        let outputDirectory = CommandLine.arguments.count > 1
            ? URL(fileURLWithPath: CommandLine.arguments[1])
            : URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("docs/screenshots", isDirectory: true)

        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        let settings = SettingsStore(
            defaults: UserDefaults(suiteName: "com.example.workbench.shots")!
        )
        let host = WorkbenchAssembly.makeHost(
            settings: settings,
            plugins: [
                SettingsPlugin(),
                CommandPlugin(),
                NotesPlugin(store: InMemoryNoteStore(notes: Self.demoNotes)),
                AgentPlugin(),
            ]
        )

        // 插件在 activate 里发起的预加载是异步的：让主 runloop 转一小会儿，
        // 预加载任务才有机会跑完（用 Thread.sleep 会把主线程堵死）。
        spin(for: 0.6)

        let shots: [Shot] = [
            Shot(
                name: "main-window-notes",
                size: CGSize(width: 1080, height: 680),
                view: AnyView(RootView(
                    host: host,
                    initialSelection: "com.example.workbench.plugin.notes.sidebar"
                ))
            ),
            Shot(
                name: "main-window-agent",
                size: CGSize(width: 1080, height: 680),
                view: AnyView(RootView(
                    host: host,
                    initialSelection: "com.example.workbench.plugin.agent.sidebar"
                ))
            ),
            Shot(
                name: "settings",
                size: CGSize(width: 720, height: 460),
                view: AnyView(SettingsRootView(
                    host: host,
                    initialSelection: "com.example.workbench.plugin.settings.general"
                ))
            ),
            Shot(
                name: "command-palette",
                size: CGSize(width: 420, height: 320),
                view: AnyView(CommandPaletteView(host: host))
            ),
            Shot(
                name: "menu-bar",
                size: CGSize(width: 260, height: 220),
                view: AnyView(MenuBarContentView(host: host))
            ),
        ]

        var failures = 0
        for shot in shots {
            let url = outputDirectory.appendingPathComponent("\(shot.name).png")
            if write(view: shot.view, size: shot.size, to: url) {
                print("✔ \(url.path)")
            } else {
                failures += 1
                print("✘ 渲染失败：\(url.path)")
            }
        }

        host.deactivateAll()
        exit(failures == 0 ? 0 : 1)
    }

    /// 把视图塞进一个真实窗口，布局稳定后抓图。
    @MainActor
    private static func write(view: AnyView, size: CGSize, to url: URL) -> Bool {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = CGRect(origin: .zero, size: size)

        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: size),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.contentView = hosting
        window.makeKeyAndOrderFront(nil)
        window.layoutIfNeeded()
        hosting.layoutSubtreeIfNeeded()
        spin(for: 0.4)
        hosting.layoutSubtreeIfNeeded()

        defer { window.orderOut(nil) }

        guard let bitmap = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            return false
        }
        do {
            try png.write(to: url)
            return true
        } catch {
            return false
        }
    }

    /// 让主 runloop 转一小段时间：SwiftUI 的布局和插件的异步预加载都靠它推进。
    @MainActor
    private static func spin(for seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    private static let demoNotes: [Note] = [
        Note(
            title: "架构笔记",
            content: "Kit ← Plugin ← Factory ← UI ← App",
            updatedAt: Date(timeIntervalSinceNow: -120)
        ),
        Note(
            title: "工具失败必须抛错",
            content: "不要用返回字符串表达失败。",
            updatedAt: Date(timeIntervalSinceNow: -3_600)
        ),
        Note(
            title: "异步写回要校验身份",
            content: "捕获身份 → await → 写回前比对。",
            updatedAt: Date(timeIntervalSinceNow: -86_400)
        ),
    ]
}
