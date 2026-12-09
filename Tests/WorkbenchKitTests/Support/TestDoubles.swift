import Foundation
import SwiftUI
@testable import WorkbenchKit

/// 测试用插件：记录生命周期调用次数，并可预先配置各类贡献。
@MainActor
final class SpyPlugin: WorkbenchPlugin {
    let id: String
    let name: String
    let iconName: String
    let version: String

    private(set) var activateCount = 0
    private(set) var deactivateCount = 0
    private(set) var context: PluginContext?

    /// 激活时直接抛出的错误。
    var activateError: (any Error)?
    /// 激活成功后的钩子，用来在激活期间注册工具等。
    var onActivate: ((PluginContext) throws -> Void)?

    var settingsPanelValue: SettingsPanel?
    var commandsValue: [Command] = []
    var sidebarItemsValue: [SidebarItem] = []
    var menuBarItemsValue: [MenuBarItem] = []
    var toolsValue: [any AgentTool] = []

    init(
        id: String,
        name: String = "Spy",
        iconName: String = "puzzlepiece",
        version: String = "1.0.0"
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.version = version
    }

    func activate(context: PluginContext) throws {
        activateCount += 1
        self.context = context
        if let activateError { throw activateError }
        try onActivate?(context)
    }

    func deactivate() {
        deactivateCount += 1
        context = nil
    }

    func settingsPanel() -> SettingsPanel? { settingsPanelValue }

    func commands() -> [Command] { commandsValue }

    func sidebarItems() -> [SidebarItem] { sidebarItemsValue }

    func menuBarItems() -> [MenuBarItem] { menuBarItemsValue }

    func tools() -> [any AgentTool] { toolsValue }
}

/// 成功工具：回显 `text` 参数。
struct EchoTool: AgentTool {
    let name: String
    var toolDescription: String { "Echoes the given text." }
    var inputSchema: ToolInputSchema {
        ToolInputSchema(parameters: [
            ToolParameter(name: "text", type: .string, description: "Text to echo", isRequired: true)
        ])
    }

    func execute(arguments: [String: JSONValue]) async throws -> String {
        guard let text = arguments["text"]?.stringValue else {
            throw ToolExecutionError.invalidArguments(toolName: name, reason: "text must be a string")
        }
        return text
    }
}

/// 失败工具（正确做法）：抛 `ToolExecutionError`。
struct FailingTool: AgentTool {
    let name: String
    var toolDescription: String { "Always fails." }
    var inputSchema: ToolInputSchema { ToolInputSchema() }

    func execute(arguments: [String: JSONValue]) async throws -> String {
        throw ToolExecutionError.executionFailed(toolName: name, reason: "disk is on fire")
    }
}

/// 失败工具（粗糙做法）：抛了一个与工具无关的错误，交给注册表统一包装。
struct RawFailingTool: AgentTool {
    let name: String
    var toolDescription: String { "Throws a non-tool error." }
    var inputSchema: ToolInputSchema { ToolInputSchema() }

    func execute(arguments: [String: JSONValue]) async throws -> String {
        throw NSError(domain: "test", code: 42)
    }
}
