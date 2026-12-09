import Foundation
import Testing
import WorkbenchKit
@testable import WorkbenchPluginNotes

@MainActor
struct NotesViewModelTests {
    @Test("新建笔记会落盘并发布 NotesChanged")
    func createNotePersistsAndPublishes() async {
        let store = GatedNoteStore()
        let bus = EventBus()
        var counts: [Int] = []
        bus.subscribe(NotesChanged.self) { counts.append($0.count) }
        let viewModel = NotesViewModel(store: store, eventBus: bus)

        let created = await viewModel.createNote(title: "新笔记")

        #expect(created?.title == "新笔记")
        #expect(viewModel.notes.count == 1)
        #expect(viewModel.selectedNoteID == created?.id)
        #expect(counts == [1])
        #expect(await store.stored.count == 1)
    }

    @Test("选中后读回该笔记")
    func selectLoadsSelectedNote() async {
        let a = Note(title: "A")
        let b = Note(title: "B")
        let viewModel = NotesViewModel(store: GatedNoteStore(notes: [a, b]), eventBus: EventBus())

        await viewModel.select(b.id)

        #expect(viewModel.selectedNote?.id == b.id)
        #expect(viewModel.notes.map(\.id) == [a.id, b.id])
        #expect(viewModel.errorMessage == nil)
    }

    /// 回归测试（对应「异步写回共享状态必须带身份校验」）：
    /// 用延迟构造「旧请求晚到」，断言新状态不被覆盖。
    @Test("慢的旧请求晚到时，不覆盖用户刚切换到的新笔记")
    func staleSelectionDoesNotOverwriteNewState() async {
        let a = Note(title: "A")
        let fresh = Note(title: "B（最新）")
        let stale = Note(id: fresh.id, title: "B（旧快照）", updatedAt: fresh.updatedAt)
        let store = GatedNoteStore(
            notes: [a, fresh],
            firstLoadDelay: .milliseconds(120),
            firstLoadResult: [a, stale]
        )
        let viewModel = NotesViewModel(store: store, eventBus: EventBus())

        let slow = Task { await viewModel.select(a.id) }  // 第一次读取：慢，拿到的是旧快照
        try? await Task.sleep(for: .milliseconds(20))
        let fast = Task { await viewModel.select(fresh.id) }  // 第二次读取：快，拿到最新数据
        await fast.value
        await slow.value

        #expect(viewModel.selectedNoteID == fresh.id)
        #expect(viewModel.selectedNote?.title == "B（最新）")
        #expect(viewModel.notes.first { $0.id == fresh.id }?.title == "B（最新）")
    }

    /// 错误分支同样要校验：旧请求的失败不能盖住新上下文。
    @Test("旧请求的失败不会写进新上下文")
    func staleFailureDoesNotOverwriteNewContext() async {
        let a = Note(title: "A")
        let b = Note(title: "B")
        let store = FlakyNoteStore(notes: [a, b], firstLoadDelay: .milliseconds(120))
        let viewModel = NotesViewModel(store: store, eventBus: EventBus())

        let slow = Task { await viewModel.select(a.id) }  // 第一次读取：先慢，再失败
        try? await Task.sleep(for: .milliseconds(20))
        await viewModel.select(b.id)                       // 第二次读取：成功
        await slow.value

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.selectedNote?.id == b.id)
    }

    @Test("保存失败时给出错误文案，且不发布事件")
    func saveFailureSurfacesError() async {
        let bus = EventBus()
        var published = 0
        bus.subscribe(NotesChanged.self) { _ in published += 1 }
        let viewModel = NotesViewModel(store: FailingNoteStore(), eventBus: bus)

        let ok = await viewModel.createNote(title: "A")

        #expect(ok == nil)
        #expect(viewModel.errorMessage?.contains("磁盘只读") == true)
        #expect(published == 0)
    }

    @Test("删除笔记会同步选中项并落盘")
    func deleteRemovesNote() async {
        let a = Note(title: "A")
        let b = Note(title: "B")
        let store = GatedNoteStore(notes: [a, b])
        let viewModel = NotesViewModel(store: store, eventBus: EventBus())
        await viewModel.select(a.id)

        let ok = await viewModel.delete(a.id)

        #expect(ok)
        #expect(viewModel.notes.map(\.id) == [b.id])
        #expect(viewModel.selectedNoteID == nil)
        #expect(viewModel.selectedNote == nil)
        #expect(await store.stored.map(\.id) == [b.id])
    }

    @Test("编辑后保存会更新内容与时间")
    func saveUpdatesNote() async {
        let a = Note(title: "A", content: "旧")
        let store = GatedNoteStore(notes: [a])
        let viewModel = NotesViewModel(store: store, eventBus: EventBus())
        await viewModel.select(a.id)

        var edited = a
        edited.title = "A2"
        edited.content = "新"
        let ok = await viewModel.save(edited)

        #expect(ok)
        #expect(viewModel.selectedNote?.title == "A2")
        #expect(viewModel.selectedNote?.content == "新")
        #expect(await store.stored.first?.content == "新")
    }
}
