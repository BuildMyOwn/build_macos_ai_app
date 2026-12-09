import Foundation

/// 菜单栏图标展开后的一个条目。
///
/// 与 `Command` 的区别：菜单栏条目的动作不允许抛错（菜单里没有地方显示错误），
/// 真正会失败的逻辑应该放在 `Command` 里，由命令面板执行。
public struct MenuBarItem: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String
    public let action: @MainActor @Sendable () async -> Void

    public init(
        id: String,
        title: String,
        systemImage: String = "circle",
        action: @escaping @MainActor @Sendable () async -> Void
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
}
