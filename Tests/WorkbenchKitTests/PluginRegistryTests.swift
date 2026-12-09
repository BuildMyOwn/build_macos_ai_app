import Testing
@testable import WorkbenchKit

@MainActor
struct PluginRegistryTests {
    @Test("注册后可按 id 查到同一个实例")
    func registersAndLooksUpByID() throws {
        let registry = PluginRegistry()
        let plugin = SpyPlugin(id: "a")

        try registry.register(plugin)

        #expect(registry.contains(id: "a"))
        #expect(registry.plugin(id: "a") === plugin)
        #expect(registry.plugin(id: "missing") == nil)
    }

    @Test("迭代顺序 = 注册顺序")
    func preservesRegistrationOrder() throws {
        let registry = PluginRegistry()
        try registry.register(SpyPlugin(id: "c"))
        try registry.register(SpyPlugin(id: "a"))
        try registry.register(SpyPlugin(id: "b"))

        #expect(registry.all.map(\.id) == ["c", "a", "b"])
        #expect(registry.enabled.map(\.id) == ["c", "a", "b"])
    }

    @Test("重复 id 抛错，不静默覆盖")
    func duplicateIDThrows() throws {
        let registry = PluginRegistry()
        try registry.register(SpyPlugin(id: "a"))

        #expect(throws: PluginRegistryError.self) {
            try registry.register(SpyPlugin(id: "a"))
        }
        #expect(registry.all.count == 1)
    }

    @Test("操作未知 id 抛错")
    func unknownIDThrows() throws {
        let registry = PluginRegistry()

        #expect(throws: PluginRegistryError.self) { try registry.unregister(id: "nope") }
        #expect(throws: PluginRegistryError.self) { try registry.setEnabled(true, for: "nope") }
    }

    @Test("启用 / 禁用只影响 enabled 列表，不影响注册列表")
    func enableDisableFiltersEnabledList() throws {
        let registry = PluginRegistry()
        try registry.register(SpyPlugin(id: "a"))
        try registry.register(SpyPlugin(id: "b"))

        try registry.setEnabled(false, for: "a")

        #expect(registry.all.map(\.id) == ["a", "b"])
        #expect(registry.enabled.map(\.id) == ["b"])
        #expect(registry.isEnabled(id: "a") == false)
        #expect(registry.isEnabled(id: "b") == true)

        try registry.setEnabled(true, for: "a")
        #expect(registry.enabled.map(\.id) == ["a", "b"])
    }

    @Test("可以按初始状态注册为禁用")
    func registersAsDisabled() throws {
        let registry = PluginRegistry()
        try registry.register(SpyPlugin(id: "a"), enabled: false)

        #expect(registry.isEnabled(id: "a") == false)
        #expect(registry.enabled.isEmpty)
        #expect(registry.all.count == 1)
    }

    @Test("注销后从注册列表与顺序中移除")
    func unregisterRemovesPlugin() throws {
        let registry = PluginRegistry()
        try registry.register(SpyPlugin(id: "a"))
        try registry.register(SpyPlugin(id: "b"))

        try registry.unregister(id: "a")

        #expect(registry.contains(id: "a") == false)
        #expect(registry.all.map(\.id) == ["b"])
    }
}
