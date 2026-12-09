import Foundation
import Observation

public enum ToolRegistryError: Error, LocalizedError, Sendable {
    case duplicateToolName(String)

    public var errorDescription: String? {
        switch self {
        case .duplicateToolName(let name):
            return "Tool '\(name)' is already registered."
        }
    }
}

/// 工具注册表：插件在 `activate` 里注册工具，Agent 循环从这里取工具执行。
///
/// 课程要点：注册表是宿主持有的共享容器，插件只是「往里放」。
/// 因此宿主能在插件被禁用时把它放进去的工具原样撤回（见 `PluginHost`）。
@MainActor
@Observable
public final class ToolRegistry {
    private var toolsByName: [String: any AgentTool] = [:]
    private var order: [String] = []

    public init() {}

    /// 已注册工具名，按注册顺序。
    public var toolNames: [String] { order }

    /// 已注册工具，按注册顺序。
    public var allTools: [any AgentTool] { order.compactMap { toolsByName[$0] } }

    public func tool(named name: String) -> (any AgentTool)? {
        toolsByName[name]
    }

    public func register(_ tool: any AgentTool) throws {
        guard toolsByName[tool.name] == nil else {
            throw ToolRegistryError.duplicateToolName(tool.name)
        }
        toolsByName[tool.name] = tool
        order.append(tool.name)
    }

    /// 撤回工具；名字不存在时静默忽略（撤回是幂等的）。
    public func unregister(name: String) {
        guard toolsByName.removeValue(forKey: name) != nil else { return }
        order.removeAll { $0 == name }
    }

    /// 执行一次工具调用。
    ///
    /// 失败一律抛 `ToolExecutionError`；已经抛出的工具错误原样透传，
    /// 不再二次包装成普通文案。
    public func execute(_ call: ToolCall) async throws -> ToolCallResult {
        guard let tool = toolsByName[call.name] else {
            throw ToolExecutionError.toolNotFound(toolName: call.name)
        }
        try tool.inputSchema.validate(call.arguments, toolName: call.name)
        do {
            let output = try await tool.execute(arguments: call.arguments)
            return ToolCallResult(callID: call.id, toolName: call.name, content: output, isError: false)
        } catch let error as ToolExecutionError {
            throw error
        } catch {
            throw ToolExecutionError.executionFailed(
                toolName: call.name,
                reason: String(describing: error)
            )
        }
    }
}
