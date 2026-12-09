import Foundation
import SwiftUI

/// 插件契约：宿主与插件之间唯一的接口。
///
/// 设计约束（课程重点）：
/// 1. **插件只依赖 Kit**。插件之间不许互相 import，跨插件协作只能走
///    `PluginContext` 给的事件总线和工具注册表。
/// 2. **贡献是可选的**。协议用默认实现给出空贡献，一个插件可以只提供
///    一个设置面板，也可以只注册一个工具，不需要实现任何无关方法。
/// 3. **贡献是「问出来」的，不是「注册进去」的**。宿主在渲染界面时调用
///    `settingsPanel()` / `commands()` / `sidebarItems()` 等方法，
///    插件只需要返回当前状态下的贡献，禁用时宿主自然拿不到。
///
/// 生命周期：
/// - `activate(context:)`：宿主把基础设施（logger / settings / 事件总线 / 工具注册表）
///   交给插件，插件在这里建立自己的状态、订阅事件、注册工具。可以抛错，
///   宿主会回滚本次激活并保持插件未激活。
/// - `deactivate()`：宿主禁用或卸载插件时调用，插件必须在这里停止订阅、
///   释放资源；宿主随后会撤回它在激活期间注册的工具。
@MainActor
public protocol WorkbenchPlugin: AnyObject {
    /// 全局唯一标识，建议用反向域名，如 `com.example.workbench.plugin.notes`。
    var id: String { get }

    /// 展示给用户的名字。
    var name: String { get }

    /// SF Symbol 名称，宿主用它渲染插件图标。
    var iconName: String { get }

    /// 插件自身版本号（与 App 版本无关）。
    var version: String { get }

    /// 启用插件。抛出错误表示激活失败，宿主不会把它标记为已激活。
    func activate(context: PluginContext) throws

    /// 禁用插件。必须在这里停止一切外部副作用。
    func deactivate()

    // MARK: - 可选贡献

    /// 设置窗口里的一个面板。
    func settingsPanel() -> SettingsPanel?

    /// 命令面板 / 菜单里的命令。
    func commands() -> [Command]

    /// 主窗口侧边栏条目。
    func sidebarItems() -> [SidebarItem]

    /// 菜单栏图标展开后的条目。
    func menuBarItems() -> [MenuBarItem]

    /// 暴露给 Agent 的工具。
    func tools() -> [any AgentTool]
}

public extension WorkbenchPlugin {
    func deactivate() {}

    func settingsPanel() -> SettingsPanel? { nil }

    func commands() -> [Command] { [] }

    func sidebarItems() -> [SidebarItem] { [] }

    func menuBarItems() -> [MenuBarItem] { [] }

    func tools() -> [any AgentTool] { [] }
}
