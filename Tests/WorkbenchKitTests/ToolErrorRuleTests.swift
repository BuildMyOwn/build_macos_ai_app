import Foundation
import Testing
@testable import WorkbenchKit

/// 错误规则的可执行版本（一）：工具失败必须抛错。
///
/// 课程要点（工程约束）：失败一旦用「返回一段文案」表达，模型和调用方就再也
/// 分不清「这是答案」还是「这执行失败了」。所以注册表只有两种结局：
/// 返回 `isError == false` 的结果，或者抛 `ToolExecutionError`。
@MainActor
struct ToolErrorRuleTests {
    @Test("工具失败时注册表抛 ToolExecutionError，不返回错误字符串")
    func failingToolThrowsToolExecutionError() async throws {
        let registry = ToolRegistry()
        try registry.register(FailingTool(name: "boom"))

        var result: ToolCallResult?
        do {
            result = try await registry.execute(ToolCall(id: "call-1", name: "boom"))
            Issue.record("失败的工具必须抛错，不能返回结果")
        } catch let error as ToolExecutionError {
            guard case .executionFailed(let toolName, let reason) = error else {
                Issue.record("应当是 executionFailed，实际是 \(error)")
                return
            }
            #expect(toolName == "boom")
            #expect(reason == "disk is on fire")
        }

        #expect(result == nil, "注册表不能把失败包装成结果交出去")
    }

    @Test("四种失败方式都抛 ToolExecutionError，没有一种会退化成返回结果")
    func everyFailureModeThrows() async throws {
        let registry = ToolRegistry()
        try registry.register(FailingTool(name: "boom"))
        try registry.register(RawFailingTool(name: "raw"))
        try registry.register(EchoTool(name: "echo"))

        let calls = [
            ToolCall(id: "1", name: "boom", arguments: [:]),   // 工具自己抛工具错误
            ToolCall(id: "2", name: "raw", arguments: [:]),    // 工具抛了无关错误
            ToolCall(id: "3", name: "ghost", arguments: [:]),  // 工具没注册
            ToolCall(id: "4", name: "echo", arguments: [:]),   // 参数不合法
        ]

        for call in calls {
            do {
                let result = try await registry.execute(call)
                Issue.record("\(call.name) 不应该成功：\(result)")
            } catch let error as ToolExecutionError {
                // 抛出来的错误必须带可读文案，Agent 循环才有东西交给调用方。
                #expect(error.errorDescription?.isEmpty == false)
            } catch {
                Issue.record("\(call.name) 应当抛 ToolExecutionError，实际是 \(error)")
            }
        }
    }
}
