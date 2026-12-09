import Foundation

/// 一条笔记。
public struct Note: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public var content: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), title: String, content: String = "", updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.content = content
        self.updatedAt = updatedAt
    }
}
