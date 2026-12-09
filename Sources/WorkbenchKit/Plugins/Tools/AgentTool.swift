import Foundation

/// Agent 工具契约。
///
/// 课程要点：
/// - 工具是 `Sendable` 的纯能力描述，宿主 / Agent 循环可以在任意上下文调用；
/// - `execute` **必须抛错**表达失败（见 `ToolExecutionError`）；
/// - 返回的字符串只用于「成功的结果文本」，空结果（例如「没有笔记」）属于成功，
///   可以直接返回字符串。
public protocol AgentTool: Sendable {
    /// 工具名，全局唯一，不翻译。
    var name: String { get }

    /// 给模型看的功能描述，决定模型什么时候会选它。
    var toolDescription: String { get }

    /// 入参声明：既是给模型的说明书，也是宿主校验参数的依据。
    var inputSchema: ToolInputSchema { get }

    /// 执行工具。失败必须抛出，典型是 `ToolExecutionError.executionFailed(...)`。
    func execute(arguments: [String: JSONValue]) async throws -> String
}
