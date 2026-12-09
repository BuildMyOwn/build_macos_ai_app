import Foundation

/// 笔记持久化契约。
///
/// 课程要点：把「存哪里」抽象成协议有两个好处：
/// 1. 测试可以换成内存 / 门闩实现，去验证「旧请求晚到」这类时序问题；
/// 2. 以后想换成 SQLite、CloudKit，只改实现，视图模型不动。
public protocol NoteStoring: Sendable {
    func load() async throws -> [Note]
    func save(_ notes: [Note]) async throws
}

public enum NoteStoreError: Error, LocalizedError, Sendable {
    case notWritable(URL)

    public var errorDescription: String? {
        switch self {
        case .notWritable(let url):
            return "笔记文件不可写：\(url.path)"
        }
    }
}

/// 内存实现：预览、截图与不落盘的测试用。
public actor InMemoryNoteStore: NoteStoring {
    private var notes: [Note]

    public init(notes: [Note] = []) {
        self.notes = notes
    }

    public func load() async throws -> [Note] { notes }

    public func save(_ notes: [Note]) async throws {
        self.notes = notes
    }
}

/// 把笔记存成 Application Support 下的一个 JSON 文件。
///
/// 用 `actor` 是为了让文件读写离开主线程；`async` 签名本身也提醒调用方：
/// 拿到结果之后必须重新确认上下文是否还成立（见 `NotesViewModel`）。
public actor NoteStore: NoteStoring {
    public let fileURL: URL
    /// 人为延迟，仅用于测试与演示慢 IO。
    public let loadDelay: Duration

    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public init(fileURL: URL, loadDelay: Duration = .zero) {
        self.fileURL = fileURL
        self.loadDelay = loadDelay
    }

    /// 默认位置：`~/Library/Application Support/com.example.workbench/notes.json`。
    public static func applicationSupportFileURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let directory = base.appendingPathComponent("com.example.workbench", isDirectory: true)
        return directory.appendingPathComponent("notes.json")
    }

    public func load() async throws -> [Note] {
        if loadDelay > .zero {
            try? await Task.sleep(for: loadDelay)
        }
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode([Note].self, from: data)
    }

    public func save(_ notes: [Note]) async throws {
        let directory = fileURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try encoder.encode(notes)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            throw NoteStoreError.notWritable(fileURL)
        }
    }
}
