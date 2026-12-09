import Foundation
import Observation
import SwiftUI

/// 类型化的设置存储（UserDefaults 之上的一层）。
///
/// 课程要点：
/// 1. 读出来的值永远有类型、永远有默认值——调用方不需要处理 `nil`；
/// 2. 基础类型（Bool/Int/Double/String/Data）直接落 UserDefaults，其余 `Codable` 值走 JSON，
///    这样「能存什么」由 Swift 类型系统决定，而不是由调用方记得怎么序列化；
/// 3. `mirror` 是已写入值的镜像，SwiftUI 视图通过 `value(for:)` 读取时会登记对它的依赖，
///    写入时视图自动刷新。
@MainActor
@Observable
public final class SettingsStore {
    private let defaults: UserDefaults
    private var mirror: [String: Any] = [:]

    /// 用指定的 `UserDefaults` 构造；测试里传一个独立 suite 即可隔离。
    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    /// 用 suite 名构造；传入不存在的 suite 时退回 `.standard`。
    public convenience init(suiteName: String = "com.example.workbench.settings") {
        self.init(defaults: UserDefaults(suiteName: suiteName) ?? .standard)
    }

    // MARK: - 读

    public func value<Value>(for key: SettingsKey<Value>) -> Value {
        if let cached = mirror[key.rawValue] as? Value {
            return cached
        }
        guard let object = defaults.object(forKey: key.rawValue) else {
            return key.defaultValue
        }
        if let plain = object as? Value {
            return plain
        }
        if let data = object as? Data, let decoded = try? JSONDecoder().decode(Value.self, from: data) {
            return decoded
        }
        // 落盘类型与声明类型对不上：宁可回默认值，也不要崩溃。
        return key.defaultValue
    }

    // MARK: - 写

    public func setValue<Value>(_ value: Value, for key: SettingsKey<Value>) {
        mirror[key.rawValue] = value
        switch value {
        case let v as Bool: defaults.set(v, forKey: key.rawValue)
        case let v as Int: defaults.set(v, forKey: key.rawValue)
        case let v as Double: defaults.set(v, forKey: key.rawValue)
        case let v as String: defaults.set(v, forKey: key.rawValue)
        case let v as Data: defaults.set(v, forKey: key.rawValue)
        default:
            guard let data = try? JSONEncoder().encode(value) else { return }
            defaults.set(data, forKey: key.rawValue)
        }
    }

    /// 恢复默认值：删掉落盘值和镜像。
    public func removeValue<Value>(for key: SettingsKey<Value>) {
        mirror.removeValue(forKey: key.rawValue)
        defaults.removeObject(forKey: key.rawValue)
    }

    /// 是否已经落盘（区分「用户显式存过 false」与「从来没存过」）。
    public func contains<Value>(_ key: SettingsKey<Value>) -> Bool {
        mirror[key.rawValue] != nil || defaults.object(forKey: key.rawValue) != nil
    }

    // MARK: - SwiftUI

    /// 生成双向绑定，供 `Toggle` / `TextField` 直接使用。
    public func binding<Value>(for key: SettingsKey<Value>) -> Binding<Value> {
        Binding(
            get: { self.value(for: key) },
            set: { self.setValue($0, for: key) }
        )
    }
}
