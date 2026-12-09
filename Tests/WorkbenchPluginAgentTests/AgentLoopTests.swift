import Foundation
import Testing
import WorkbenchKit
@testable import WorkbenchPluginAgent

/// 记录调用次数的工具；可选地在执行时抛错。
struct SpyTool: AgentTool {
    let name: String
    var toolDescription: String { "Spy tool." }
    var inputSchema: ToolInputSchema {
        ToolInputSchema(parameters: [
            ToolParameter(name: "text", type: .string, description: "Text", isRequired: false)
        ])
    }

    let recorder: CallRecorder
    let failure: ToolExecutionError?

    init(name: String, recorder: CallRecorder, failure: ToolExecutionError? = nil) {
        self.name = name
        self.recorder = recorder
        self.failure = failure
    }

    func execute(arguments: [String: JSONValue]) async throws -> String {
        await recorder.record(name)
        if let failure { throw failure }
        return "已处理：\(arguments["text"]?.stringValue ?? "（无参数）")"
    }
}

/// 主线程隔离的调用记录器。
@MainActor
final class CallRecorder {
    private(set) var names: [String] = []

    func record(_ name: String) {
        names.append(name)
    }
}

@MainActor
struct AgentLoopTests {
    private func makeRegistry() throws -> ToolRegistry {
        let registry = ToolRegistry()
        try registry.register(SpyTool(name: "search", recorder: CallRecorder()))
        return registry
    }

    @Test("模型直接给文本时，一轮结束")
    func returnsFinalAnswerWithoutToolCalls() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(script: [.text("直接回答")])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("你好")

        #expect(turn.finalAnswer == "直接回答")
        #expect(turn.iterations == 1)
        #expect(turn.toolFailures.isEmpty)
        #expect(turn.transcript.count == 1)
        #expect(turn.transcript.first?.role == .assistant)
    }

    @Test("工具调用 → 工具结果 → 最终回答")
    func runsToolCallThenFinalAnswer() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "search", arguments: ["text": .string("swift")]),
            .text("找到了"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("搜索 swift")

        #expect(turn.iterations == 2)
        #expect(turn.finalAnswer == "找到了")
        #expect(turn.toolFailures.isEmpty)

        // transcript：assistant（带 toolCall）→ tool（结果）→ assistant（最终回答）
        #expect(turn.transcript.map(\.role) == [.assistant, .tool, .assistant])
        #expect(turn.transcript[0].toolCalls.map(\.name) == ["search"])
        #expect(turn.transcript[1].toolResult?.callID == "call-1")
        #expect(turn.transcript[1].toolResult?.isError == false)
        #expect(turn.transcript[1].toolResult?.content == "已处理：swift")
    }

    @Test("工具结果确实回传给了模型")
    func feedsToolResultsBackToProvider() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "search", arguments: ["text": .string("swift")]),
            .text("完成"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        _ = try await loop.run("搜索 swift")

        #expect(provider.recordedRequests.count == 2)
        let second = provider.recordedRequests[1]
        #expect(second.messages.map(\.role) == [.user, .assistant, .tool])
        #expect(second.messages.last?.toolResult?.callID == "call-1")
    }

    @Test("工具目录会随请求发给模型")
    func advertisesRegisteredTools() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(script: [.text("ok")])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        _ = try await loop.run("你好")

        let tools = provider.recordedRequests[0].tools
        #expect(tools.map(\.name) == ["search"])
        #expect(tools.first?.schema.parameters.map(\.name) == ["text"])
    }

    @Test("工具失败被标记成 isError，并记进 toolFailures——不是静默字符串")
    func toolFailureSurfacesAsError() async throws {
        let registry = ToolRegistry()
        let recorder = CallRecorder()
        try registry.register(
            SpyTool(
                name: "search",
                recorder: recorder,
                failure: .executionFailed(toolName: "search", reason: "索引不可用")
            )
        )
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "search", arguments: [:]),
            .text("我换个办法"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("搜索")

        #expect(turn.toolFailures.count == 1)
        #expect(turn.toolFailures.first?.toolName == "search")
        #expect(turn.toolFailures.first?.reason.contains("索引不可用") == true)

        let toolMessage = turn.transcript[1]
        #expect(toolMessage.role == .tool)
        #expect(toolMessage.toolResult?.isError == true)
        #expect(turn.transcript[0].toolResult == nil)
        // 循环没有因为工具失败而中断，模型仍然拿到了最终回答。
        #expect(turn.finalAnswer == "我换个办法")
    }

    @Test("调用未注册的工具同样以 isError 回传")
    func unknownToolSurfacesAsError() async throws {
        let registry = ToolRegistry()
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "ghost", arguments: [:]),
            .text("抱歉"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("搜索")

        #expect(turn.toolFailures.first?.toolName == "ghost")
        #expect(turn.transcript[1].toolResult?.isError == true)
    }

    @Test("参数不合法在进入工具实现之前就被拒绝")
    func invalidArgumentsAreRejectedBeforeToolRuns() async throws {
        let recorder = CallRecorder()
        let registry = ToolRegistry()
        try registry.register(StrictTool(recorder: recorder))

        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "strict", arguments: ["text": .number(3)]),
            .text("好的"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("统计")

        #expect(recorder.names.isEmpty)  // 工具实现一次都没被调用
        #expect(turn.toolFailures.count == 1)
        #expect(turn.transcript[1].toolResult?.isError == true)
    }

    @Test("模型一直要求调工具时，循环在上限处抛错")
    func maxIterationsGuardThrows() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(
            script: [],
            fallback: .toolCall(id: "call-x", name: "search", arguments: [:])
        )
        let loop = AgentLoop(provider: provider, toolRegistry: registry, maxIterations: 3)

        do {
            _ = try await loop.run("循环")
            Issue.record("应当抛错")
        } catch let error as AgentLoopError {
            guard case .maxIterationsExceeded(let limit) = error else {
                Issue.record("应当是 maxIterationsExceeded，实际是 \(error)")
                return
            }
            #expect(limit == 3)
        }
        #expect(provider.recordedRequests.count == 3)
    }

    @Test("供应商抛错时循环直接向上传播")
    func providerErrorPropagates() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(script: [.failure("上游 500")])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        do {
            _ = try await loop.run("你好")
            Issue.record("应当抛错")
        } catch let error as MockLLMError {
            guard case .streamFailed(let reason) = error else {
                Issue.record("应当是 streamFailed，实际是 \(error)")
                return
            }
            #expect(reason == "上游 500")
        }
    }

    @Test("历史消息会带进本轮对话")
    func keepsHistory() async throws {
        let registry = try makeRegistry()
        let provider = MockLLMProvider(script: [.text("ok")])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)
        let history = [
            ChatMessage(role: .user, text: "上一句"),
            ChatMessage(role: .assistant, text: "上一答"),
        ]

        _ = try await loop.run("这一句", history: history)

        #expect(provider.recordedRequests[0].messages.map(\.text) == ["上一句", "上一答", "这一句"])
    }
}

/// 必填参数的工具，用于验证「非法参数在进工具前被拒绝」。
struct StrictTool: AgentTool {
    let name = "strict"
    var toolDescription: String { "Requires a text parameter." }
    var inputSchema: ToolInputSchema {
        ToolInputSchema(parameters: [
            ToolParameter(name: "text", type: .string, description: "Text", isRequired: true)
        ])
    }

    let recorder: CallRecorder

    func execute(arguments: [String: JSONValue]) async throws -> String {
        await recorder.record(name)
        return "ok"
    }
}
