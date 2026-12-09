import Foundation
import Testing
import WorkbenchKit
@testable import WorkbenchPluginAgent

/// 错误规则的可执行版本（二）：Agent 循环必须把工具失败交给调用方。
///
/// 课程要点（工程约束）：工具失败不终止循环（模型还有机会改参数重试），
/// 但它绝不能被当成普通工具结果混进对话——调用方必须拿到两样东西：
/// `AgentTurn.toolFailures` 里的失败记录，以及回传给模型的 `isError == true` 结果。
@MainActor
struct AgentLoopErrorRuleTests {
    private func makeRegistry(failures: [(name: String, reason: String)]) throws -> ToolRegistry {
        let registry = ToolRegistry()
        for failure in failures {
            try registry.register(
                SpyTool(
                    name: failure.name,
                    recorder: CallRecorder(),
                    failure: .executionFailed(toolName: failure.name, reason: failure.reason)
                )
            )
        }
        return registry
    }

    @Test("工具失败被记进 toolFailures 交给调用方，而不是当普通结果")
    func toolFailureIsSurfacedToCaller() async throws {
        let registry = try makeRegistry(failures: [("search", "索引不可用")])
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "search", arguments: [:]),
            .text("我换个办法"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("搜索")

        // 调用方看得见这次失败。
        #expect(turn.toolFailures.count == 1)
        #expect(turn.toolFailures.first?.toolName == "search")
        #expect(turn.toolFailures.first?.reason.contains("索引不可用") == true)

        // 失败以 isError 的工具结果出现，而不是一条「看起来成功」的结果。
        let toolMessage = turn.transcript[1]
        #expect(toolMessage.role == .tool)
        #expect(toolMessage.toolResult?.callID == "call-1")
        #expect(toolMessage.toolResult?.isError == true)

        // 循环没有把失败文案当成最终回答。
        #expect(turn.finalAnswer == "我换个办法")
        #expect(turn.finalAnswer.contains("索引不可用") == false)
    }

    @Test("回传给模型的失败结果带着 isError，不会被当成正常工具结果")
    func failureIsFedBackAsError() async throws {
        let registry = try makeRegistry(failures: [("search", "索引不可用")])
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "search", arguments: [:]),
            .text("好的"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        _ = try await loop.run("搜索")

        #expect(provider.recordedRequests.count == 2)
        let second = provider.recordedRequests[1]
        let toolMessage = second.messages.last
        #expect(toolMessage?.role == .tool)
        #expect(toolMessage?.toolResult?.isError == true)
        #expect(second.messages.contains { $0.role == .tool && $0.toolResult?.isError == false } == false)
    }

    @Test("每一轮失败的调用都交给调用方，一个都不会被吞掉")
    func everyFailedCallIsSurfaced() async throws {
        let registry = try makeRegistry(failures: [("search", "索引不可用"), ("fetch", "网络超时")])
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "search", arguments: [:]),
            .toolCall(id: "call-2", name: "fetch", arguments: [:]),
            .text("两个都失败了"),
        ])
        let loop = AgentLoop(provider: provider, toolRegistry: registry)

        let turn = try await loop.run("都试一遍")

        #expect(turn.iterations == 3)
        #expect(turn.toolFailures.map(\.toolName) == ["search", "fetch"])
        #expect(turn.toolFailures.map(\.reason).allSatisfy { !$0.isEmpty })
        let toolMessages = turn.transcript.filter { $0.role == .tool }
        #expect(toolMessages.count == 2)
        #expect(toolMessages.allSatisfy { $0.toolResult?.isError == true })
    }
}
