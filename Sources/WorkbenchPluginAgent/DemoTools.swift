import Foundation
import WorkbenchKit

/// 返回当前时间。演示「没有入参的工具」。
public struct CurrentTimeTool: AgentTool {
    public let name = "current_time"
    public var toolDescription: String { "Returns the current date and time in ISO 8601 format." }
    public var inputSchema: ToolInputSchema { ToolInputSchema() }

    private let now: @Sendable () -> Date

    public init(now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
    }

    public func execute(arguments: [String: JSONValue]) async throws -> String {
        ISO8601DateFormatter().string(from: now())
    }
}

/// 统计一段文本的字数。演示「必填参数 + 失败必须抛错」。
public struct TextStatsTool: AgentTool {
    public let name = "text_stats"
    public var toolDescription: String { "Counts characters and words in the given text." }
    public var inputSchema: ToolInputSchema {
        ToolInputSchema(parameters: [
            ToolParameter(name: "text", type: .string, description: "Text to analyze", isRequired: true)
        ])
    }

    public init() {}

    public func execute(arguments: [String: JSONValue]) async throws -> String {
        guard let text = arguments["text"]?.stringValue else {
            throw ToolExecutionError.invalidArguments(toolName: name, reason: "text must be a string")
        }
        guard !text.isEmpty else {
            // 失败必须抛错：返回 "Error: empty text" 会让模型以为统计结果是这句话。
            throw ToolExecutionError.executionFailed(toolName: name, reason: "text must not be empty")
        }
        let words = text.split(whereSeparator: \.isWhitespace).count
        return "characters: \(text.count), words: \(words)"
    }
}
