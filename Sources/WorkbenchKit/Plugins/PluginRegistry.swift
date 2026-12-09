import Foundation
import Observation

public enum PluginRegistryError: Error, LocalizedError, Sendable {
    case duplicateID(String)
    case unknownID(String)

    public var errorDescription: String? {
        switch self {
        case .duplicateID(let id):
            return "Plugin '\(id)' is already registered."
        case .unknownID(let id):
            return "Plugin '\(id)' is not registered."
        }
    }
}

/// 插件注册表：只管「有哪些插件、谁开着」，不执行生命周期。
///
/// 课程要点：把「注册表」和「宿主」分开，是为了能单独测试容器语义
/// （重复 id、顺序、启用状态），而生命周期（激活 / 停用）留给 `PluginHost`。
/// 注册表刻意不处理依赖关系——插件之间不允许互相依赖。
@MainActor
@Observable
public final class PluginRegistry {
    private struct Entry {
        let plugin: any WorkbenchPlugin
        var isEnabled: Bool
    }

    private var entries: [String: Entry] = [:]
    /// 注册顺序，即 `all` / `enabled` 的迭代顺序。
    private var order: [String] = []

    public init() {}

    /// 注册插件，默认启用。id 重复会抛错——重复注册是装配错误，不该静默覆盖。
    public func register(_ plugin: any WorkbenchPlugin, enabled: Bool = true) throws {
        guard entries[plugin.id] == nil else {
            throw PluginRegistryError.duplicateID(plugin.id)
        }
        entries[plugin.id] = Entry(plugin: plugin, isEnabled: enabled)
        order.append(plugin.id)
    }

    public func unregister(id: String) throws {
        guard entries.removeValue(forKey: id) != nil else {
            throw PluginRegistryError.unknownID(id)
        }
        order.removeAll { $0 == id }
    }

    public func plugin(id: String) -> (any WorkbenchPlugin)? {
        entries[id]?.plugin
    }

    public func contains(id: String) -> Bool {
        entries[id] != nil
    }

    /// 全部已注册插件，按注册顺序。
    public var all: [any WorkbenchPlugin] {
        order.compactMap { entries[$0]?.plugin }
    }

    /// 已注册且启用的插件，按注册顺序。
    public var enabled: [any WorkbenchPlugin] {
        order.compactMap { id in
            guard let entry = entries[id], entry.isEnabled else { return nil }
            return entry.plugin
        }
    }

    public func isEnabled(id: String) -> Bool {
        entries[id]?.isEnabled ?? false
    }

    /// 只改启用状态，不触发任何生命周期——那是 `PluginHost` 的职责。
    public func setEnabled(_ enabled: Bool, for id: String) throws {
        guard var entry = entries[id] else {
            throw PluginRegistryError.unknownID(id)
        }
        entry.isEnabled = enabled
        entries[id] = entry
    }
}
