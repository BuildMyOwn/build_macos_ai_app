import Foundation
@testable import WorkbenchPluginNotes

/// 第一次读取会慢（并可返回一份旧快照）、之后读取立即返回最新数据的存储实现。
///
/// 用来构造「旧请求晚到」：先发起的请求后完成，不能覆盖后发起的新状态。
actor GatedNoteStore: NoteStoring {
    private(set) var stored: [Note]
    private var loadCallCount = 0
    private let firstLoadDelay: Duration
    /// 第一次读取返回的快照；为 nil 时返回当前数据。
    private let firstLoadResult: [Note]?

    init(
        notes: [Note] = [],
        firstLoadDelay: Duration = .zero,
        firstLoadResult: [Note]? = nil
    ) {
        self.stored = notes
        self.firstLoadDelay = firstLoadDelay
        self.firstLoadResult = firstLoadResult
    }

    func load() async throws -> [Note] {
        loadCallCount += 1
        if loadCallCount == 1 {
            if firstLoadDelay > .zero {
                try? await Task.sleep(for: firstLoadDelay)
            }
            return firstLoadResult ?? stored
        }
        return stored
    }

    func save(_ notes: [Note]) async throws {
        stored = notes
    }
}

/// 第一次读取会失败、之后正常的存储实现，用来验证错误分支的身份校验。
actor FlakyNoteStore: NoteStoring {
    private(set) var stored: [Note]
    private var loadCallCount = 0
    private let firstLoadDelay: Duration

    enum Failure: Error {
        case firstLoadFailed
    }

    init(notes: [Note] = [], firstLoadDelay: Duration = .zero) {
        self.stored = notes
        self.firstLoadDelay = firstLoadDelay
    }

    func load() async throws -> [Note] {
        loadCallCount += 1
        if loadCallCount == 1 {
            try? await Task.sleep(for: firstLoadDelay)
            throw Failure.firstLoadFailed
        }
        return stored
    }

    func save(_ notes: [Note]) async throws {
        stored = notes
    }
}

/// 永远失败的存储实现。
actor FailingNoteStore: NoteStoring {
    enum Failure: Error, LocalizedError {
        case readOnly

        var errorDescription: String? { "磁盘只读" }
    }

    func load() async throws -> [Note] { [] }

    func save(_ notes: [Note]) async throws {
        throw Failure.readOnly
    }
}
