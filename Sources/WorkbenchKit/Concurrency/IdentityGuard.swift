import Foundation

/// 异步写回共享状态前的身份校验。
///
/// 课程要点（来自真实项目的约定）：任何 `Task` / `async` 方法在 `await`
/// 之后写回共享状态之前，必须确认自己仍然属于发起时的那个上下文。
/// 只捕获一次值、等待结束后直接赋值，会让旧请求的结果覆盖用户刚切换后的新状态，
/// 表现为「显示了上一个项目 / 上一条笔记的数据」。
///
/// 统一形态：**捕获身份 → await → 写回前比对**。
///
/// ```swift
/// let token = selection.token()          // 1. 捕获
/// let notes = try await store.load()     // 2. await
/// guard token.isCurrent(selection) else { return }  // 3. 比对，失败直接丢弃
/// self.notes = notes                     // 4. 写回
/// ```
///
/// 错误分支同样要校验：`catch` 里写错误文案之前也要先 `isCurrent`，
/// 否则旧请求的失败会覆盖新上下文。
@MainActor
public final class IdentityGuard<ID: Equatable & Sendable> {
    /// 当前身份（选中项 id、当前项目路径、会话 id……）。
    public private(set) var identity: ID
    /// 代次：同一个身份被重新选中时也会 +1，让更早的请求失效。
    private var generation: UInt64 = 0

    public init(_ identity: ID) {
        self.identity = identity
    }

    /// 切换上下文。之后的旧 token 一律失效。
    public func update(_ newIdentity: ID) {
        identity = newIdentity
        generation &+= 1
    }

    /// 捕获当前身份快照。
    public func token() -> Token {
        Token(identity: identity, generation: generation)
    }

    /// 身份快照。持有它不会阻止上下文切换，它只是一个「我发起时是这样」的记录。
    public struct Token: Sendable, Equatable {
        public let identity: ID
        let generation: UInt64

        /// 这个 token 是否仍然对应当前上下文。
        @MainActor
        public func isCurrent(_ identityGuard: IdentityGuard<ID>) -> Bool {
            identityGuard.identity == identity && identityGuard.generation == generation
        }
    }
}
