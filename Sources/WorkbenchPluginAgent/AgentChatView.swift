import SwiftUI
import WorkbenchKit

/// AI 助手界面：一个输入框 + 一条消息时间线。
struct AgentChatView: View {
    @Bindable var viewModel: AgentChatViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(viewModel.messages.enumerated()), id: \.offset) { _, message in
                        ChatMessageRow(message: message)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            HStack {
                TextField("问点什么…", text: $viewModel.input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await viewModel.send() } }

                Button("发送") {
                    Task { await viewModel.send() }
                }
                .disabled(viewModel.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding()
        .overlay {
            if viewModel.isRunning {
                ProgressView()
            }
        }
    }
}

/// 单条消息。工具调用与工具结果都显式画出来，方便观察循环过程。
struct ChatMessageRow: View {
    let message: ChatMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            if !message.text.isEmpty {
                Text(message.text)
            }

            ForEach(message.toolCalls, id: \.id) { call in
                Label("调用 \(call.name)", systemImage: "wrench.and.screwdriver")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let result = message.toolResult {
                Label(
                    "\(result.toolName) → \(result.content)",
                    systemImage: result.isError ? "exclamationmark.triangle" : "checkmark.circle"
                )
                .font(.footnote)
                .foregroundStyle(result.isError ? .red : .secondary)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 8))
    }

    private var title: String {
        switch message.role {
        case .user: "你"
        case .assistant: "助手"
        case .tool: "工具"
        }
    }
}
