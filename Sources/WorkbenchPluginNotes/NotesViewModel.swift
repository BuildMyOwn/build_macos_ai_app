import Foundation
import Observation
import WorkbenchKit

/// 笔记状态变化事件。
///
/// 课程要点：事件类型归插件所有。想观察笔记变化的模块要么 import 本插件，
/// 要么在 Kit 里定义一个共享的意图事件——两种都合法，但不推荐在 Kit 里
/// 堆业务事件。本仓库里它的订阅者是测试。
public struct NotesChanged: WorkbenchEvent {
    public let count: Int

    public init(count: Int) {
        self.count = count
    }
}

/// 笔记视图模型：唯一持有笔记状态的地方。
///
/// 课程要点（异步写回共享状态必须带身份校验）：
/// 每个 `async` 方法都是「捕获身份 → await → 写回前比对」。
/// 少了比对，用户快速切换笔记时，慢的那次读取会把上一条笔记的内容
/// 写到界面上；错误分支同理，旧请求的失败不能覆盖新上下文。
@MainActor
@Observable
public final class NotesViewModel {
    public private(set) var notes: [Note] = []
    public private(set) var selectedNote: Note?
    public private(set) var errorMessage: String?
    public var selectedNoteID: Note.ID?

    /// 加载计数：多个操作重叠时用计数，而不是一个会被旧任务提前关掉的布尔值。
    private var loadingCount = 0
    public var isLoading: Bool { loadingCount > 0 }

    private let store: any NoteStoring
    private let eventBus: EventBus
    /// 当前上下文（选中的笔记）的身份守卫。
    private let selection = IdentityGuard<Note.ID?>(nil)

    public init(store: any NoteStoring, eventBus: EventBus) {
        self.store = store
        self.eventBus = eventBus
    }

    // MARK: - 读

    /// 重新读取全部笔记。
    public func reload() async {
        let token = selection.token()
        beginLoading()
        defer { endLoading() }
        do {
            let loaded = try await store.load()
            guard token.isCurrent(selection) else { return }  // 上下文已变，丢弃结果
            notes = loaded
            selectedNote = loaded.first { $0.id == selectedNoteID }
            errorMessage = nil
        } catch {
            guard token.isCurrent(selection) else { return }  // 错误分支同样要校验
            errorMessage = "读取笔记失败：\(error.localizedDescription)"
        }
    }

    /// 切换选中项：先改身份，再异步取数。
    public func select(_ id: Note.ID?) async {
        selectedNoteID = id
        selection.update(id)
        await reload()
    }

    // MARK: - 写

    /// 新建一条笔记并落盘。
    @discardableResult
    public func createNote(title: String) async -> Note? {
        let note = Note(title: title)
        notes.insert(note, at: 0)
        selectedNoteID = note.id
        selection.update(note.id)
        let saved = await persist()
        return saved ? note : nil
    }

    /// 保存编辑后的笔记。
    @discardableResult
    public func save(_ note: Note) async -> Bool {
        var updated = note
        updated.updatedAt = Date()
        if let index = notes.firstIndex(where: { $0.id == updated.id }) {
            notes[index] = updated
        } else {
            notes.insert(updated, at: 0)
        }
        if selectedNoteID == updated.id {
            selectedNote = updated
        }
        return await persist()
    }

    /// 删除一条笔记。
    @discardableResult
    public func delete(_ id: Note.ID) async -> Bool {
        notes.removeAll { $0.id == id }
        if selectedNoteID == id {
            selectedNoteID = nil
            selectedNote = nil
            selection.update(nil)
        }
        return await persist()
    }

    // MARK: - 私有

    /// 落盘并在成功后发布 `NotesChanged`。
    private func persist() async -> Bool {
        let token = selection.token()
        let snapshot = notes
        do {
            try await store.save(snapshot)
            guard token.isCurrent(selection) else { return false }
            eventBus.publish(NotesChanged(count: snapshot.count))
            errorMessage = nil
            return true
        } catch {
            guard token.isCurrent(selection) else { return false }
            errorMessage = "保存笔记失败：\(error.localizedDescription)"
            return false
        }
    }

    private func beginLoading() { loadingCount += 1 }

    private func endLoading() { loadingCount = max(0, loadingCount - 1) }
}
