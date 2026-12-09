import Foundation

/// 宿主在 `activate(context:)` 时交给插件的全部基础设施。
///
/// 课程要点：插件不持有宿主、不持有全局单例，只拿到这四样东西。
/// 这让插件可以被单独实例化、被测试、被禁用后重新激活。
@MainActor
public struct PluginContext {
    /// 当前插件的 id，方便日志与诊断。
    public let pluginID: String
    /// 派生到 `.plugin` 分类的日志器。
    public let logger: WorkbenchLogger
    /// 类型化设置存储。插件的键名应当带自己的 id 前缀。
    public let settings: SettingsStore
    /// 跨插件通信用的类型化事件总线。
    public let eventBus: EventBus
    /// Agent 工具注册表。
    public let toolRegistry: ToolRegistry

    public init(
        pluginID: String,
        logger: WorkbenchLogger,
        settings: SettingsStore,
        eventBus: EventBus,
        toolRegistry: ToolRegistry
    ) {
        self.pluginID = pluginID
        self.logger = logger
        self.settings = settings
        self.eventBus = eventBus
        self.toolRegistry = toolRegistry
    }
}
