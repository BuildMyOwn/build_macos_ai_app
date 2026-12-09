import Foundation
import Observation
import WorkbenchKit

/// 聊天面板的状态。
///
/// 课程要点：视图模型只做三件事——收集输入、调用 `AgentLoop.run`、把 `AgentTurn`
/// 摊平成可显示的消息。它不自己实现循环，也不直接调工具。
@MainActor
@Observable
public final class AgentChatViewModel {
    public private(set) var messages: [ChatMessage] = []
    public private(set) var isRunning = false
    public private(set) var errorMessage: String?
    public var input = ""

    private let loop: AgentLoop

    public init(loop: AgentLoop) {
        self.loop = loop
    }

    public func send() async {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isRunning else { return }
        input = ""
        isRunning = true
        defer { isRunning = false }

        do {
            let turn = try await loop.run(text)
            messages.append(ChatMessage(role: .user, text: text))
            messages.append(contentsOf: turn.transcript)
            errorMessage = nil
        } catch {
            messages.append(ChatMessage(role: .user, text: text))
            errorMessage = error.localizedDescription
        }
    }
}
