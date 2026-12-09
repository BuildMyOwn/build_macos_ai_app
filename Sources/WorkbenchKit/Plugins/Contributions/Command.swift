import Foundation

/// 一条可以在命令面板 / 菜单里执行的命令。
///
/// 课程要点：命令是「值」，不是「注册回调」。宿主保存的是命令本身，
/// 执行时通过 `PluginHost.execute(commandID:)` 回到宿主，再由宿主找到
/// 所属插件并触发——这样命令面板、执行日志、权限控制都集中在一处。
public struct Command: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let systemImage: String
    /// 命令的执行体。抛错表示执行失败，宿主负责把错误呈现给用户。
    public let action: @MainActor @Sendable () async throws -> Void

    public init(
        id: String,
        title: String,
        systemImage: String = "command",
        action: @escaping @MainActor @Sendable () async throws -> Void
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
}
