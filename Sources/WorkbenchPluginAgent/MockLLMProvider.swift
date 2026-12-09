import Foundation
import WorkbenchKit

public enum MockLLMError: Error, LocalizedError, Sendable {
    case streamFailed(String)

    public var errorDescription: String? {
        switch self {
        case .streamFailed(let reason):
            return "Mock provider failed: \(reason)"
        }
    }
}

/// 不发网络请求的供应商：按脚本逐条回复。
///
/// 课程要点：脚本让测试可以精确控制「模型这一轮是要文本、要工具调用、还是要报错」，
/// 于是 Agent 循环的每一条分支都有确定性的测试，而不需要真的调模型。
public struct MockLLMProvider: LLMProvider {
    /// 一次脚本回复。
    public enum ScriptedReply: Sendable, Equatable {
        /// 逐 token 吐出一段文本。
        case text(String)
        /// 发起一次工具调用。
        case toolCall(id: String, name: String, arguments: [String: JSONValue])
        /// 流中途失败，用来测试供应商错误如何向上传播。
        case failure(String)
    }

    public let id: String

    private let script: [ScriptedReply]
    private let fallback: ScriptedReply
    private let cursor = Cursor()

    public init(
        id: String = "mock",
        script: [ScriptedReply],
        fallback: ScriptedReply = .text("（脚本已用完）")
    ) {
        self.id = id
        self.script = script
        self.fallback = fallback
    }

    /// 收到的全部请求，供测试断言「工具结果确实回传给了模型」。
    public var recordedRequests: [ChatRequest] {
        cursor.requests
    }

    /// 按空格切分并保留空格，保证 `tokenize(text).joined() == text`。
    private static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if character == " " {
                tokens.append(current)
                current = ""
            }
        }
        if !current.isEmpty {
            tokens.append(current)
        }
        return tokens
    }

    public func streamChat(_ request: ChatRequest) -> AsyncThrowingStream<ChatChunk, Error> {
        cursor.record(request)
        let index = cursor.next()
        let reply = index < script.count ? script[index] : fallback

        return AsyncThrowingStream { continuation in
            Task {
                switch reply {
                case .text(let text):
                    // 按空格切分成多个 token（保留空格，拼回去等于原文），模拟真实的流式增量。
                    for token in Self.tokenize(text) {
                        continuation.yield(.text(token))
                        await Task.yield()
                    }
                    continuation.yield(.finished(.stop))
                    continuation.finish()

                case .toolCall(let id, let name, let arguments):
                    continuation.yield(.toolCall(ToolCall(id: id, name: name, arguments: arguments)))
                    continuation.yield(.finished(.toolUse))
                    continuation.finish()

                case .failure(let reason):
                    continuation.finish(throwing: MockLLMError.streamFailed(reason))
                }
            }
        }
    }
}

/// 脚本游标 + 请求记录。用锁保护，因为 `streamChat` 可能在任意上下文被调用。
private final class Cursor: @unchecked Sendable {
    private let lock = NSLock()
    private var index = 0
    private var recorded: [ChatRequest] = []

    func next() -> Int {
        lock.lock()
        defer { lock.unlock() }
        let current = index
        index += 1
        return current
    }

    func record(_ request: ChatRequest) {
        lock.lock()
        defer { lock.unlock() }
        recorded.append(request)
    }

    var requests: [ChatRequest] {
        lock.lock()
        defer { lock.unlock() }
        return recorded
    }
}
