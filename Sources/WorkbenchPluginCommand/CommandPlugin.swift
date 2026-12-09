import Foundation
import WorkbenchKit

public enum CommandPluginError: Error, LocalizedError, Sendable {
    case diagnosticsUnavailable(String)

    public var errorDescription: String? {
        switch self {
        case .diagnosticsUnavailable(let reason):
            return "无法导出诊断信息：\(reason)"
        }
    }
}

/// 命令插件：贡献命令与菜单栏条目，自己不持有业务状态。
///
/// 课程要点：
/// 1. 命令是 `Command` 值，宿主拿到后由 `PluginHost.execute(commandID:)` 触发，
///    插件不需要在命令面板里注册回调，也拿不到命令面板本身；
/// 2. 命令的副作用要通过**事件**表达。「新建笔记」不是直接去调笔记插件，
///    而是发布 `NewNoteRequested`——笔记插件订阅后自己决定怎么做。
///    这样两个插件之间没有任何 import。
/// 3. 会失败的命令直接抛错，错误由命令面板呈现给用户。
@MainActor
public final class CommandPlugin: WorkbenchPlugin {
    public let id = "com.example.workbench.plugin.command"
    public let name = "命令"
    public let iconName = "command"
    public let version = "1.0.0"

    private var context: PluginContext?

    public init() {}

    public func activate(context: PluginContext) throws {
        self.context = context
        context.logger.info("命令插件已启动")
    }

    public func deactivate() {
        context = nil
    }

    public func commands() -> [Command] {
        guard let context else { return [] }
        return [
            Command(id: "\(id).newNote", title: "新建笔记", systemImage: "square.and.pencil") {
                context.eventBus.publish(NewNoteRequested())
            },
            Command(id: "\(id).openSettings", title: "打开设置…", systemImage: "gearshape") {
                context.eventBus.publish(OpenSettingsRequested())
            },
            // 故意保留一个会失败的命令：演示「抛错 → 宿主 → 命令面板显示红字」这条链路。
            Command(id: "\(id).exportDiagnostics", title: "导出诊断信息…", systemImage: "doc.text.magnifyingglass") {
                throw CommandPluginError.diagnosticsUnavailable("教学示例未实现导出逻辑")
            },
        ]
    }

    public func menuBarItems() -> [MenuBarItem] {
        guard let context else { return [] }
        return [
            MenuBarItem(id: "\(id).menu.newNote", title: "新建笔记", systemImage: "square.and.pencil") {
                context.eventBus.publish(NewNoteRequested())
            },
            MenuBarItem(id: "\(id).menu.openSettings", title: "打开设置", systemImage: "gearshape") {
                context.eventBus.publish(OpenSettingsRequested())
            },
        ]
    }
}
