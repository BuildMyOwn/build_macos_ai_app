import Foundation
import Testing
import WorkbenchKit
@testable import WorkbenchPluginAgent

@MainActor
struct MockLLMProviderTests {
    @Test("文本回复按 token 流式到达，并带上结束分片")
    func streamsTextTokens() async throws {
        let provider = MockLLMProvider(script: [.text("你好 世界")])

        var text = ""
        var finished: StopReason?
        for try await chunk in provider.streamChat(ChatRequest(messages: [])) {
            switch chunk {
            case .text(let delta): text += delta
            case .toolCall: break
            case .finished(let reason): finished = reason
            }
        }

        #expect(text == "你好 世界")
        #expect(finished == .stop)
    }

    @Test("工具调用回复只产生一个 toolCall 分片")
    func streamsToolCall() async throws {
        let provider = MockLLMProvider(script: [
            .toolCall(id: "call-1", name: "current_time", arguments: ["flag": .bool(true)])
        ])

        var calls: [ToolCall] = []
        var finished: StopReason?
        for try await chunk in provider.streamChat(ChatRequest(messages: [])) {
            switch chunk {
            case .text: break
            case .toolCall(let call): calls.append(call)
            case .finished(let reason): finished = reason
            }
        }

        #expect(calls == [ToolCall(id: "call-1", name: "current_time", arguments: ["flag": .bool(true)])])
        #expect(finished == .toolUse)
    }

    @Test("脚本用完后回落到 fallback")
    func fallsBackWhenScriptIsExhausted() async throws {
        let provider = MockLLMProvider(script: [.text("第一条")], fallback: .text("兜底"))

        var texts: [String] = []
        for _ in 0..<2 {
            for try await chunk in provider.streamChat(ChatRequest(messages: [])) {
                if case .text(let delta) = chunk { texts.append(delta) }
            }
        }

        #expect(texts.joined() == "第一条兜底")
    }

    @Test("失败回复把错误抛给调用方")
    func failurePropagates() async throws {
        let provider = MockLLMProvider(script: [.failure("上游 500")])

        do {
            for try await _ in provider.streamChat(ChatRequest(messages: [])) {}
            Issue.record("应当抛错")
        } catch let error as MockLLMError {
            guard case .streamFailed(let reason) = error else {
                Issue.record("应当是 streamFailed，实际是 \(error)")
                return
            }
            #expect(reason == "上游 500")
        }
    }

    @Test("记录收到的每个请求")
    func recordsRequests() async throws {
        let provider = MockLLMProvider(script: [.text("a"), .text("b")])
        let request = ChatRequest(messages: [ChatMessage(role: .user, text: "hi")])

        for try await _ in provider.streamChat(request) {}
        for try await _ in provider.streamChat(request) {}

        #expect(provider.recordedRequests.count == 2)
        #expect(provider.recordedRequests.first?.messages.first?.text == "hi")
    }
}
