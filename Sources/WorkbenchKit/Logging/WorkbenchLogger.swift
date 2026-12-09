import Foundation
import os

/// 日志分类：让一次日志能按「谁写的」过滤，而不是全塞进一个 category。
///
/// 课程要点：结构化日志 = 固定 subsystem（应用标识）+ 细粒度 category（子系统）。
/// 插件拿到的是宿主传进来的 logger，自己不需要知道 subsystem。
public enum LogCategory: String, Sendable, CaseIterable {
    case app
    case plugin
    case settings
    case events
    case storage
    case agent
}

/// 宿主统一分发的日志器。
///
/// 这是对 `os.Logger` 的薄封装，额外提供：
/// - 按 `LogCategory` 派生（`child(_:)`），避免每个插件自己拼 subsystem；
/// - 统一把消息标成 `.public`，否则在 Console.app 里全是 `<private>`。
public struct WorkbenchLogger: Sendable {
    public let subsystem: String
    public let category: LogCategory

    private let osLogger: Logger

    public init(subsystem: String = "com.example.workbench", category: LogCategory) {
        self.subsystem = subsystem
        self.category = category
        self.osLogger = Logger(subsystem: subsystem, category: category.rawValue)
    }

    /// 派生一个同 subsystem、不同 category 的日志器。
    public func child(_ category: LogCategory) -> WorkbenchLogger {
        WorkbenchLogger(subsystem: subsystem, category: category)
    }

    public func debug(_ message: String) {
        osLogger.debug("\(message, privacy: .public)")
    }

    public func info(_ message: String) {
        osLogger.info("\(message, privacy: .public)")
    }

    public func warning(_ message: String) {
        osLogger.warning("\(message, privacy: .public)")
    }

    public func error(_ message: String) {
        osLogger.error("\(message, privacy: .public)")
    }
}
