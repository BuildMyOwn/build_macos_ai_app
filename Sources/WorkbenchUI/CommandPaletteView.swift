import SwiftUI
import WorkbenchKit

/// 命令面板：搜索并执行宿主汇总出来的命令。
///
/// 课程要点：面板不持有命令，也不直接调用插件。它拿到的是 `Command` 值，
/// 执行时走 `host.execute(commandID:)`——宿主负责确认命令仍然存在、
/// 所属插件仍然启用。
public struct CommandPaletteView: View {
    public let host: PluginHost

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var errorMessage: String?

    public init(host: PluginHost) {
        self.host = host
    }

    private var filteredCommands: [Command] {
        let all = host.commands
        guard !query.isEmpty else { return all }
        return all.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("搜索命令", text: $query)
                .textFieldStyle(.roundedBorder)

            if filteredCommands.isEmpty {
                ContentUnavailableView("没有命令", systemImage: "command", description: Text("没有插件贡献命令。"))
                    .frame(maxHeight: .infinity)
            } else {
                List(filteredCommands) { command in
                    Button {
                        run(command)
                    } label: {
                        Label(command.title, systemImage: command.systemImage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding()
        .frame(width: 420, height: 320)
    }

    private func run(_ command: Command) {
        Task {
            do {
                try await host.execute(commandID: command.id)
                errorMessage = nil
                dismiss()
            } catch {
                errorMessage = "「\(command.title)」执行失败：\(error.localizedDescription)"
            }
        }
    }
}
