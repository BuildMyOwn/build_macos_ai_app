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

    public init() {}

    public func activate(context: PluginContext) throws {
        self.context = context
        self.viewModel = NotesViewModel(
            store: NoteStore(fileURL: NoteStore.applicationSupportFileURL()),
            eventBus: context.eventBus
        )
        subscriptions.append(
            context.eventBus.subscribe(NewNoteRequested.self) { [weak self] event in
                Task { await self?.viewModel?.createNote(title: event.title) }
            }
        )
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
