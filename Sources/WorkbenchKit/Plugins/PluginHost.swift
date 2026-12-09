import Foundation
import Observation

public enum PluginHostError: Error, LocalizedError, Sendable {
    case unknownCommand(String)

    public var errorDescription: String? {
        switch self {
        case .unknownCommand(let id):
            return "Command '\(id)' is not available."
        }
    }
}

/// 插件宿主：装配基础设施 + 驱动插件生命周期 + 汇总插件贡献。
///
/// 课程要点：宿主是唯一知道「插件存在」的地方。界面层只问宿主
/// 「现在有哪些侧边栏条目 / 命令 / 设置面板」，从不直接持有插件。
/// 由此得到三个好处：
/// 1. 插件增删只改一处装配列表；
/// 2. 禁用插件 = 宿主不再问它，界面自然少一块；
/// 3. 插件注册的工具由宿主记录归属，禁用时统一撤回，不会残留。
@MainActor
@Observable
public final class PluginHost {
    public let settings: SettingsStore
    public let eventBus: EventBus
    public let toolRegistry: ToolRegistry
    public let logger: WorkbenchLogger

    private let registry: PluginRegistry
    /// 已成功激活的插件 id。
    private var activeIDs: Set<String> = []
    /// 插件在激活期间注册进 `toolRegistry` 的工具名，禁用时据此撤回。
    private var ownedToolNames: [String: [String]] = [:]

    public init(
        settings: SettingsStore = SettingsStore(),
        logger: WorkbenchLogger = WorkbenchLogger(category: .app),
        eventBus: EventBus = EventBus(),
        toolRegistry: ToolRegistry = ToolRegistry(),
        registry: PluginRegistry = PluginRegistry()
    ) {
        self.settings = settings
        self.logger = logger
        self.eventBus = eventBus
        self.toolRegistry = toolRegistry
        self.registry = registry
    }

    // MARK: - 注册与启用状态

    /// 注册插件；启用状态从设置里读（默认启用），启用则立即激活。
    public func register(_ plugin: any WorkbenchPlugin) throws {
        let enabled = settings.value(for: Self.enabledKey(for: plugin.id))
        try registry.register(plugin, enabled: enabled)
        guard enabled else {
            logger.info("插件已注册但处于禁用状态：\(plugin.id)")
            return
        }
        try activate(plugin)
    }

    /// 启用 / 禁用插件，并把状态持久化到设置。
    public func setEnabled(_ enabled: Bool, for pluginID: String) throws {
        guard registry.contains(id: pluginID) else {
            throw PluginRegistryError.unknownID(pluginID)
        }
        settings.setValue(enabled, for: Self.enabledKey(for: pluginID))
        try registry.setEnabled(enabled, for: pluginID)

        guard let plugin = registry.plugin(id: pluginID) else { return }
        if enabled {
            if !activeIDs.contains(pluginID) { try activate(plugin) }
        } else if activeIDs.contains(pluginID) {
            deactivate(plugin)
        }
    }

    /// 停用全部已激活插件（应用退出、测试收尾用）。逆序停用。
    public func deactivateAll() {
        for plugin in activePlugins.reversed() {
            deactivate(plugin)
        }
    }

    public func plugin(id: String) -> (any WorkbenchPlugin)? {
        registry.plugin(id: id)
    }

    public func isEnabled(id: String) -> Bool {
        registry.isEnabled(id: id)
    }

    /// 已注册插件（不管是否启用），按注册顺序。
    public var registeredPlugins: [any WorkbenchPlugin] {
        registry.all
    }

    /// 已注册且已激活的插件，按注册顺序。
    public var activePlugins: [any WorkbenchPlugin] {
        registry.all.filter { activeIDs.contains($0.id) }
    }

    // MARK: - 汇总贡献（只来自已激活插件）

    public var sidebarItems: [SidebarItem] {
        activePlugins.flatMap { $0.sidebarItems() }
    }

    public var settingsPanels: [SettingsPanel] {
        activePlugins.compactMap { $0.settingsPanel() }
    }

    public var commands: [Command] {
        activePlugins.flatMap { $0.commands() }
    }

    public var menuBarItems: [MenuBarItem] {
        activePlugins.flatMap { $0.menuBarItems() }
    }

    /// 通过宿主执行命令：命令面板拿到的是 `Command` 值，真正执行必须回到宿主。
    public func execute(commandID: String) async throws {
        guard let command = commands.first(where: { $0.id == commandID }) else {
            throw PluginHostError.unknownCommand(commandID)
        }
        logger.debug("执行命令 \(commandID)")
        try await command.action()
    }

    // MARK: - 生命周期

    private func activate(_ plugin: any WorkbenchPlugin) throws {
        let context = PluginContext(
            pluginID: plugin.id,
            logger: logger.child(.plugin),
            settings: settings,
            eventBus: eventBus,
            toolRegistry: toolRegistry
        )
        // 记录激活前后工具名的差集，就是这个插件贡献的工具。
        let before = Set(toolRegistry.toolNames)
        do {
            try plugin.activate(context: context)
        } catch {
            // 激活失败：撤回已经塞进注册表的工具，不留半启动状态。
            for name in toolRegistry.toolNames where !before.contains(name) {
                toolRegistry.unregister(name: name)
            }
            logger.error("插件 \(plugin.id) 激活失败：\(String(describing: error))")
            throw error
        }
        ownedToolNames[plugin.id] = toolRegistry.toolNames.filter { !before.contains($0) }
        activeIDs.insert(plugin.id)
        logger.info("插件已激活：\(plugin.name) (\(plugin.id))")
    }

    private func deactivate(_ plugin: any WorkbenchPlugin) {
        plugin.deactivate()
        for name in ownedToolNames.removeValue(forKey: plugin.id) ?? [] {
            toolRegistry.unregister(name: name)
        }
        activeIDs.remove(plugin.id)
        logger.info("插件已停用：\(plugin.name) (\(plugin.id))")
    }

    private static func enabledKey(for pluginID: String) -> SettingsKey<Bool> {
        SettingsKey("plugin.enabled.\(pluginID)", default: true)
    }
}
