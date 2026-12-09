import SwiftUI
import WorkbenchFactory
import WorkbenchKit

/// 应用入口：三个场景（主窗口 / 设置 / 菜单栏）共用同一个宿主。
///
/// 课程要点：App 目标里没有任何业务逻辑。它只做两件事：
/// 1. 从组合根拿到宿主；
/// 2. 把宿主汇总出来的插件贡献摆到界面上。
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
