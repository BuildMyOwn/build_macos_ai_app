import Foundation

/// 一个带默认值的类型化设置键。
///
/// 课程要点：设置项不要散落成字符串字面量。`SettingsKey` 把「键名 + 默认值 + 值类型」
/// 绑成一个值，`SettingsStore` 才能提供类型安全的读写，新增设置项也不会漏掉默认值。
public struct SettingsKey<Value: Codable & Sendable>: Sendable {
    /// 写入 `UserDefaults` 的键名，建议形如 `plugin.enabled.<插件 id>`。
    public let rawValue: String
    /// 键不存在或类型不匹配时返回的默认值。
    public let defaultValue: Value

    public init(_ rawValue: String, default defaultValue: Value) {
        self.rawValue = rawValue
        self.defaultValue = defaultValue
    }
}
