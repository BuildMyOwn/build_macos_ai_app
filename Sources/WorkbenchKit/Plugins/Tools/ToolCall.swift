import Foundation

/// 模型发起的一次工具调用。
public struct ToolCall: Sendable, Equatable {
    /// 本次调用 id，工具结果必须原样带回，供模型配对。
    public let id: String
    public let name: String
    public let arguments: [String: JSONValue]

    public init(id: String, name: String, arguments: [String: JSONValue] = [:]) {
        self.id = id
        self.name = name
        self.arguments = arguments
    }
}

/// 一次工具调用的结果。
///
/// `isError` 只有 Agent 循环在捕获到抛出错误时才会置为 true——
/// `ToolRegistry.execute` 要么返回 `isError == false` 的结果，要么直接抛错。
public struct ToolCallResult: Sendable, Equatable {
    public let callID: String
    public let toolName: String
    public let content: String
    public let isError: Bool

    public init(callID: String, toolName: String, content: String, isError: Bool) {
        self.callID = callID
        self.toolName = toolName
        self.content = content
        self.isError = isError
    }
}
