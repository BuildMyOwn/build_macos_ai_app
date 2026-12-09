import WorkbenchKit
import WorkbenchPluginAgent
import WorkbenchPluginCommand
import WorkbenchPluginNotes
import WorkbenchPluginSettings

/// 组合根：把宿主和插件装配起来。
///
/// 课程要点：这是全工程唯一「知道所有插件」的文件。
/// 想知道这个 App 由哪些插件组成，只需要读 `makePlugins()` 这一份显式列表，
/// 不需要去各个目录里找注册代码。
///
/// 依赖方向（任何反向 import 都是架构错误）：
///
///     Kit ← Plugin ← Factory ← UI ← App
///
/// 插件之间不互相 import；Factory 依赖全部插件；UI 只依赖 Kit；
/// App 只依赖 Factory 与 UI。
@MainActor
public enum WorkbenchAssembly {
    /// 装配一个已经注册好插件的宿主。
    ///
    /// - Parameters:
    ///   - settings: 设置存储。测试与截图工具会传入独立的 suite，避免读到真实用户设置。
    ///   - plugins: 插件清单。默认用 `makePlugins()`；截图工具会传入同一批插件，
    ///     只是把笔记插件的存储换成内存实现。
    public static func makeHost(
        settings: SettingsStore = SettingsStore(),
        logger: WorkbenchLogger = WorkbenchLogger(category: .app),
        plugins: [any WorkbenchPlugin] = makePlugins()
    ) -> PluginHost {
        let host = PluginHost(settings: settings, logger: logger)
        for plugin in plugins {
            do {
                try host.register(plugin)
            } catch {
                // 单个插件装配失败不应该让整个 App 起不来：记录错误，继续装配其余插件。
                host.logger.error("插件 \(plugin.id) 装配失败：\(String(describing: error))")
            }
        }
        return host
    }

    /// 插件清单：唯一的显式列表。新增插件 = 在这里加一行。
    public static func makePlugins() -> [any WorkbenchPlugin] {
        [
            SettingsPlugin(),
            CommandPlugin(),
            NotesPlugin(),
            AgentPlugin(),
        ]
    }
}
