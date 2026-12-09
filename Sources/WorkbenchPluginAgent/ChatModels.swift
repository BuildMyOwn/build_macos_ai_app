import Foundation
import WorkbenchKit

public enum ChatRole: String, Sendable {
    case user
    case assistant
    case tool
}

/// 对话里的一条消息。
///
/// 课程要点：一条消息可能同时带文本和工具调用；工具结果单独成一条 `tool` 消息，
/// 并把 `callID` 原样带回，模型才能把「调用」和「结果」配对。
public struct ChatMessage: Sendable, Equatable {
    public let role: ChatRole
    public var text: String
    public var toolCalls: [ToolCall]
    public var toolResult: ToolCallResult?

    public init(
        role: ChatRole,
        text: String = "",
        toolCalls: [ToolCall] = [],
        toolResult: ToolCallResult? = nil
    ) {
        self.role = role
        self.text = text
        self.toolCalls = toolCalls
        self.toolResult = toolResult
    }
}

/// 告诉模型「有哪些工具可用」。
public struct ToolDescriptor: Sendable, Equatable {
    public let name: String
    public let description: String
    public let schema: ToolInputSchema

    public init(name: String, description: String, schema: ToolInputSchema) {
        self.name = name
        self.description = description
        self.schema = schema
    }
}

/// 一次流式对话请求。
public struct ChatRequest: Sendable, Equatable {
    public var messages: [ChatMessage]
    public var tools: [ToolDescriptor]

    public init(messages: [ChatMessage], tools: [ToolDescriptor] = []) {
        self.messages = messages
        self.tools = tools
    }
}

public enum StopReason: String, Sendable {
    case stop
    case toolUse
}

/// 流式响应的一个分片。
public enum ChatChunk: Sendable, Equatable {
    case text(String)
    case toolCall(ToolCall)
    case finished(StopReason)
}
