import SwiftUI
import WorkbenchKit

/// 笔记界面：左侧列表 + 右侧编辑器。
struct NotesView: View {
    @Bindable var viewModel: NotesViewModel

    var body: some View {
        HSplitView {
            List(viewModel.notes, selection: $viewModel.selectedNoteID) { note in
                VStack(alignment: .leading, spacing: 2) {
                    Text(note.title)
                        .font(.headline)
                    Text(note.updatedAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .tag(note.id)
            }
            .frame(minWidth: 200)
            .onChange(of: viewModel.selectedNoteID) { _, newValue in
                Task { await viewModel.select(newValue) }
            }

            if let note = viewModel.selectedNote {
                NoteEditorView(note: note) { updated in
                    Task { await viewModel.save(updated) }
                }
                .id(note.id)  // 换笔记时重建编辑器，避免沿用上一条笔记的 @State
            } else {
                ContentUnavailableView(
                    "选择或新建一条笔记",
                    systemImage: "note.text"
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await viewModel.createNote(title: "未命名笔记") }
                } label: {
                    Label("新建", systemImage: "plus")
                }
            }
        }
        .overlay(alignment: .bottom) {
            if let errorMessage = viewModel.errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .padding(8)
                    .background(.red.opacity(0.15), in: .rect(cornerRadius: 8))
                    .padding(.bottom, 12)
            }
        }
        .task { await viewModel.reload() }
    }
}

/// 单条笔记的编辑器。
struct NoteEditorView: View {
    @State private var title: String
    @State private var content: String

    private let note: Note
    private let onSave: (Note) -> Void

    init(note: Note, onSave: @escaping (Note) -> Void) {
        self.note = note
        self.onSave = onSave
        _title = State(initialValue: note.title)
        _content = State(initialValue: note.content)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("标题", text: $title)
                .font(.title2)

            TextEditor(text: $content)
                .font(.body)

            HStack {
                Spacer()
                Button("保存") {
                    onSave(
                        Note(id: note.id, title: title, content: content, updatedAt: note.updatedAt)
                    )
                }
                .keyboardShortcut("s", modifiers: .command)
            }
        }
        .padding()
    }
}
