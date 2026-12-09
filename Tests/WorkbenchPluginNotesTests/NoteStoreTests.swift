import Foundation
import Testing
@testable import WorkbenchPluginNotes

struct NoteStoreTests {
    @Test("文件不存在时返回空数组")
    func missingFileReturnsEmpty() async throws {
        let url = Self.temporaryFileURL()
        let store = NoteStore(fileURL: url)

        let loaded = try await store.load()

        #expect(loaded.isEmpty)
    }

    @Test("保存后能原样读回")
    func roundTripsThroughJSON() async throws {
        let url = Self.temporaryFileURL()
        let store = NoteStore(fileURL: url)
        let notes = [
            Note(title: "第一篇", content: "正文", updatedAt: Date(timeIntervalSince1970: 1_700_000_000)),
            Note(title: "第二篇", updatedAt: Date(timeIntervalSince1970: 1_700_000_100)),
        ]

        try await store.save(notes)

        // 换一个 store 实例，证明数据真的落到了文件里。
        let reopened = NoteStore(fileURL: url)
        let loaded = try await reopened.load()
        #expect(loaded == notes)
    }

    @Test("保存会自动创建所在目录")
    func createsParentDirectory() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("workbench-notes-\(UUID().uuidString)", isDirectory: true)
        let url = directory.appendingPathComponent("nested/notes.json")
        let store = NoteStore(fileURL: url)

        try await store.save([Note(title: "A")])

        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    private static func temporaryFileURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("workbench-notes-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("notes.json")
    }
}
