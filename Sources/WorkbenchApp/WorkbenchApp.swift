import SwiftUI
import WorkbenchFactory
import WorkbenchKit
import WorkbenchUI

/// 应用入口：三个场景（主窗口 / 设置 / 菜单栏）共用同一个宿主。
///
/// 课程要点：App 目标里没有任何业务逻辑，甚至没有视图实现。它只做两件事：
/// 1. 从组合根拿到宿主；
/// 2. 把 `WorkbenchUI` 里的壳视图摆到三个场景上。
/// 壳视图能被截图工具复用，所以单独放在 `WorkbenchUI` 里。
@main
struct WorkbenchApp: App {
    @State private var host = WorkbenchAssembly.makeHost()

    var body: some Scene {
        WindowGroup("Workbench") {
            RootView(host: host)
        }

        Settings {
            SettingsRootView(host: host)
        }

        MenuBarExtra("Workbench", systemImage: "hammer") {
            MenuBarContentView(host: host)
        }
    }
}
