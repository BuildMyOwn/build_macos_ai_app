import Foundation
import WorkbenchKit

/// 笔记插件：有状态、有持久化、有事件、有一个侧边栏界面。
///
/// 课程要点：这是「典型有状态插件」的样子——
/// 1. 状态放在 `NotesViewModel` 里，插件本身只负责装配与订阅；
/// 2. 订阅在 `activate` 里建立、在 `deactivate` 里取消，副作用不会泄漏；
/// 3. 它订阅 `NewNoteRequested`（Kit 定义的意图事件），
///    而命令插件只发布这个事件——两个插件之间没有任何 import。
@MainActor
public final class NotesPlugin: WorkbenchPlugin {
    public let id = "com.example.workbench.plugin.notes"
    public let name = "笔记"
    public let iconName = "note.text"
    public let version = "1.0.0"

    private var context: PluginContext?
    private var viewModel: NotesViewModel?
    private var subscriptions: [EventSubscription] = []
    /// 注入的存储实现；为 nil 时用 Application Support 下的 JSON 文件。
    private let injectedStore: (any NoteStoring)?

    public init(store: (any NoteStoring)? = nil) {
        self.injectedStore = store
    }

    public func activate(context: PluginContext) throws {
        self.context = context
        let viewModel = NotesViewModel(
            store: injectedStore ?? NoteStore(fileURL: NoteStore.applicationSupportFileURL()),
            eventBus: context.eventBus
        )
        self.viewModel = viewModel
        subscriptions.append(
            context.eventBus.subscribe(NewNoteRequested.self) { [weak self] event in
                Task { await self?.viewModel?.createNote(title: event.title) }
            }
        )
        // 预加载一次，界面出现时列表已经有内容。
        Task { await viewModel.reload() }
        context.logger.info("笔记插件已启动")
    }

    public func deactivate() {
        for subscription in subscriptions {
            subscription.cancel()
        }
        subscriptions.removeAll()
        viewModel = nil
        context = nil
    }

    public func sidebarItems() -> [SidebarItem] {
        guard let viewModel else { return [] }
        return [
            SidebarItem(id: "\(id).sidebar", title: "笔记", systemImage: "note.text") {
                NotesView(viewModel: viewModel)
            }
        ]
    }
}
