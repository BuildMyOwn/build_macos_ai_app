import Foundation
import WorkbenchKit

/// AI 助手插件：注册工具 + 提供一个聊天侧边栏。
///
/// 课程要点：
/// 1. 工具在 `activate` 里通过 `context.toolRegistry` 注册。宿主记下归属，
///    禁用插件时这些工具会被自动撤回，Agent 循环就不会再看到它们。
/// 2. 供应商通过 `AgentLoop` 注入。本仓库用 `MockLLMProvider`，
///    换成真实供应商只需要替换这一行。
/// 3. 插件不 import 笔记插件，它能调用的只有注册表里「任何插件注册的工具」。
@MainActor
public final class AgentPlugin: WorkbenchPlugin {
    public let id = "com.example.workbench.plugin.agent"
    public let name = "AI 助手"
    public let iconName = "sparkles"
    public let version = "1.0.0"

    private var context: PluginContext?
    private var viewModel: AgentChatViewModel?

    public init() {}

    public func activate(context: PluginContext) throws {
        self.context = context
        try context.toolRegistry.register(CurrentTimeTool())
        try context.toolRegistry.register(TextStatsTool())

        let loop = AgentLoop(
            provider: MockLLMProvider(script: Self.demoScript),
            toolRegistry: context.toolRegistry,
            maxIterations: 4
        )
        self.viewModel = AgentChatViewModel(loop: loop)
        context.logger.info("AI 助手插件已启动")
    }

    public func deactivate() {
        viewModel = nil
        context = nil
    }

    public func sidebarItems() -> [SidebarItem] {
        guard let viewModel else { return [] }
        return [
            SidebarItem(id: "\(id).sidebar", title: "AI 助手", systemImage: "sparkles") {
                AgentChatView(viewModel: viewModel)
            }
        ]
    }

    /// 演示脚本：第一轮要求调工具，第二轮给出最终回答。
    static let demoScript: [MockLLMProvider.ScriptedReply] = [
        .toolCall(id: "call-1", name: "current_time", arguments: [:]),
        .text("现在是 current_time 工具返回的时间。需要我统计一段文字吗？"),
    ]
}
