import Foundation
import WorkbenchKit

public enum AgentLoopError: Error, LocalizedError, Sendable {
    case maxIterationsExceeded(limit: Int)

    public var errorDescription: String? {
        switch self {
        case .maxIterationsExceeded(let limit):
            return "Agent loop stopped after \(limit) iterations without a final answer."
        }
    }
}

/// 一次失败的工具调用（错误分支的显式记录）。
public struct ToolFailure: Sendable, Equatable {
    public let toolName: String
    public let reason: String

    public init(toolName: String, reason: String) {
        self.toolName = toolName
        self.reason = reason
    }
}

/// 一轮对话的结果。
public struct AgentTurn: Sendable, Equatable {
    /// 本轮新增的消息：assistant 消息、tool 消息……（不含输入的 user 消息）。
    public let transcript: [ChatMessage]
    public let finalAnswer: String
    public let iterations: Int
    public let toolFailures: [ToolFailure]

    public init(
        transcript: [ChatMessage],
        finalAnswer: String,
        iterations: Int,
        toolFailures: [ToolFailure]
    ) {
        self.transcript = transcript
        self.finalAnswer = finalAnswer
        self.iterations = iterations
        self.toolFailures = toolFailures
    }
}

/// Agent 循环：用户消息 → 模型 → 工具调用 → 工具结果 → …… → 最终回答。
///
/// 课程要点：
/// 1. **最大迭代次数是硬护栏**。模型可能一直要求调工具，没有上限就会烧光额度
///    或者卡死界面；到达上限必须抛错，而不是悄悄返回一句「已完成」。
/// 2. **工具失败不终止循环**。失败被转成 `isError == true` 的工具结果回传给模型，
///    让模型有机会改参数重试；同时记进 `toolFailures`，界面和测试都能看见。
///    绝不能把失败当成成功文本塞回去。
/// 3. 循环本身不碰 UI 状态，只返回 `AgentTurn`，所以可以脱离界面单独测试。
public struct AgentLoop: Sendable {
    public let provider: any LLMProvider
    public let toolRegistry: ToolRegistry
    public let maxIterations: Int

    public init(provider: any LLMProvider, toolRegistry: ToolRegistry, maxIterations: Int = 4) {
        self.provider = provider
        self.toolRegistry = toolRegistry
        self.maxIterations = maxIterations
    }

    @MainActor
    public func run(_ userMessage: String, history: [ChatMessage] = []) async throws -> AgentTurn {
        var conversation = history + [ChatMessage(role: .user, text: userMessage)]
        var transcript: [ChatMessage] = []
        var failures: [ToolFailure] = []
        var iteration = 0

        while true {
            iteration += 1
            guard iteration <= maxIterations else {
                throw AgentLoopError.maxIterationsExceeded(limit: maxIterations)
            }

            let request = ChatRequest(
                messages: conversation,
                tools: toolRegistry.allTools.map {
                    ToolDescriptor(name: $0.name, description: $0.toolDescription, schema: $0.inputSchema)
                }
            )

            var answerText = ""
            var calls: [ToolCall] = []
            for try await chunk in provider.streamChat(request) {
                switch chunk {
                case .text(let delta):
                    answerText += delta
                case .toolCall(let call):
                    calls.append(call)
                case .finished:
                    break
                }
            }

            let assistant = ChatMessage(role: .assistant, text: answerText, toolCalls: calls)
            conversation.append(assistant)
            transcript.append(assistant)

            // 模型没有要求调工具：这一轮就是最终回答。
            guard !calls.isEmpty else {
                return AgentTurn(
                    transcript: transcript,
                    finalAnswer: answerText,
                    iterations: iteration,
                    toolFailures: failures
                )
            }

            for call in calls {
                let result: ToolCallResult
                do {
                    result = try await toolRegistry.execute(call)
                } catch {
                    let reason = (error as? any LocalizedError)?.errorDescription
                        ?? String(describing: error)
                    failures.append(ToolFailure(toolName: call.name, reason: reason))
                    result = ToolCallResult(
                        callID: call.id,
                        toolName: call.name,
                        content: reason,
                        isError: true
                    )
                }
                let message = ChatMessage(role: .tool, text: result.content, toolResult: result)
                conversation.append(message)
                transcript.append(message)
            }
        }
    }
}
