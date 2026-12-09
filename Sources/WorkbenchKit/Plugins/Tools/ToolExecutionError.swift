import Foundation

/// 工具失败必须抛错，不能用返回字符串表达。
///
/// 课程要点（来自真实项目的约定）：工具返回的字符串会被当成「成功结果」
/// 回传给模型，模型无从区分「答案是这句话」和「执行失败了」。
/// 所以失败一律 `throw ToolExecutionError`，由注册表 / Agent 循环统一
/// 把它标记成 `isError` 的工具结果。
public enum ToolExecutionError: Error, LocalizedError, Sendable {
    /// 工具没注册。
    case toolNotFound(toolName: String)
    /// 参数不合法（缺必填、类型不符）。
    case invalidArguments(toolName: String, reason: String)
    /// 工具执行过程中失败。
    case executionFailed(toolName: String, reason: String)

    public var errorDescription: String? {
        switch self {
        case .toolNotFound(let toolName):
            return "Tool '\(toolName)' not found."
        case .invalidArguments(let toolName, let reason):
            return "Invalid arguments for '\(toolName)': \(reason)"
        case .executionFailed(let toolName, let reason):
            return "Failed to execute '\(toolName)': \(reason)"
        }
    }
}
