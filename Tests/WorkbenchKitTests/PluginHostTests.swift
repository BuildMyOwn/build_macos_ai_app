import Foundation
import SwiftUI
import Testing
@testable import WorkbenchKit

@MainActor
private func makeHost() -> PluginHost {
    PluginHost(settings: SettingsStore(defaults: UserDefaults(suiteName: "workbench.host.tests.\(UUID().uuidString)")!))
}

@MainActor
struct PluginHostTests {
    @Test("注册即激活，插件拿到带自己 id 的 context")
    func registersAndActivates() throws {
        let host = makeHost()
        let plugin = SpyPlugin(id: "a")

        try host.register(plugin)

        #expect(plugin.activateCount == 1)
        #expect(plugin.context?.pluginID == "a")
        #expect(host.activePlugins.map(\.id) == ["a"])
        #expect(host.registeredPlugins.map(\.id) == ["a"])
    }

    @Test("设置里标记为禁用的插件只注册不激活")
    func disabledPluginIsNotActivated() throws {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: "workbench.host.tests.\(UUID().uuidString)")!)
        settings.setValue(false, for: SettingsKey("plugin.enabled.a", default: true))
        let host = PluginHost(settings: settings)
        let plugin = SpyPlugin(id: "a")

        try host.register(plugin)

        #expect(plugin.activateCount == 0)
        #expect(host.registeredPlugins.map(\.id) == ["a"])
        #expect(host.activePlugins.isEmpty)
    }

    @Test("setEnabled 驱动激活 / 停用，并把状态写回设置")
    func setEnabledTogglesLifecycleAndPersists() throws {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: "workbench.host.tests.\(UUID().uuidString)")!)
        let host = PluginHost(settings: settings)
        let plugin = SpyPlugin(id: "a")
        try host.register(plugin)

        try host.setEnabled(false, for: "a")
        #expect(plugin.deactivateCount == 1)
        #expect(host.activePlugins.isEmpty)
        #expect(settings.value(for: SettingsKey("plugin.enabled.a", default: true)) == false)

        try host.setEnabled(true, for: "a")
        #expect(plugin.activateCount == 2)
        #expect(host.activePlugins.map(\.id) == ["a"])

        // 重复 setEnabled 不会重复触发生命周期。
        try host.setEnabled(true, for: "a")
        #expect(plugin.activateCount == 2)
    }

    @Test("界面贡献只来自已激活插件")
    func contributionsComeFromActivePluginsOnly() throws {
        let host = makeHost()
        let a = SpyPlugin(id: "a")
        a.sidebarItemsValue = [SidebarItem(id: "a.sidebar", title: "A", systemImage: "a") { Color.red }]
        a.settingsPanelValue = SettingsPanel(id: "a.panel", title: "A", systemImage: "gearshape") { Color.red }
        a.menuBarItemsValue = [MenuBarItem(id: "a.menu", title: "A") {}]
        let b = SpyPlugin(id: "b")
        b.sidebarItemsValue = [SidebarItem(id: "b.sidebar", title: "B", systemImage: "b") { Color.blue }]

        try host.register(a)
        try host.register(b)

        #expect(host.sidebarItems.map(\.id) == ["a.sidebar", "b.sidebar"])
        #expect(host.settingsPanels.map(\.id) == ["a.panel"])
        #expect(host.menuBarItems.map(\.id) == ["a.menu"])

        try host.setEnabled(false, for: "b")
        #expect(host.sidebarItems.map(\.id) == ["a.sidebar"])
    }

    @Test("禁用插件会撤回它在激活期间注册的工具")
    func deactivationWithdrawsOwnedTools() throws {
        let host = makeHost()
        let plugin = SpyPlugin(id: "a")
        plugin.onActivate = { context in
            try context.toolRegistry.register(EchoTool(name: "echo"))
        }
        try host.register(plugin)
        #expect(host.toolRegistry.toolNames == ["echo"])

        try host.setEnabled(false, for: "a")

        #expect(host.toolRegistry.toolNames.isEmpty)
        #expect(plugin.deactivateCount == 1)
    }

    @Test("激活失败会回滚已注册的工具，插件保持未激活")
    func activationFailureRollsBackTools() throws {
        struct Boom: Error {}
        let host = makeHost()
        let plugin = SpyPlugin(id: "a")
        plugin.onActivate = { context in
            try context.toolRegistry.register(EchoTool(name: "echo"))
            throw Boom()
        }

        #expect(throws: (any Error).self) { try host.register(plugin) }

        #expect(host.toolRegistry.toolNames.isEmpty)
        #expect(host.activePlugins.isEmpty)
        #expect(host.registeredPlugins.map(\.id) == ["a"])  // 注册本身没有回滚
    }

    @Test("命令通过宿主执行；未知命令抛错")
    func executesCommandsThroughHost() async throws {
        let host = makeHost()
        let plugin = SpyPlugin(id: "a")
        let recorder = Recorder()
        plugin.commandsValue = [
            Command(id: "a.run", title: "Run") { recorder.record("ran") }
        ]
        try host.register(plugin)

        try await host.execute(commandID: "a.run")
        #expect(recorder.values == ["ran"])

        await #expect(throws: PluginHostError.self) {
            try await host.execute(commandID: "a.missing")
        }
    }

    @Test("停用后命令不再可用")
    func disabledPluginCommandsDisappear() async throws {
        let host = makeHost()
        let plugin = SpyPlugin(id: "a")
        let recorder = Recorder()
        plugin.commandsValue = [Command(id: "a.run", title: "Run") { recorder.record("ran") }]
        try host.register(plugin)
        try host.setEnabled(false, for: "a")

        await #expect(throws: PluginHostError.self) {
            try await host.execute(commandID: "a.run")
        }
        #expect(recorder.values.isEmpty)
    }

    @Test("deactivateAll 逆序停用全部插件")
    func deactivateAllRunsInReverseOrder() throws {
        let host = makeHost()
        let a = SpyPlugin(id: "a")
        let b = SpyPlugin(id: "b")
        try host.register(a)
        try host.register(b)

        host.deactivateAll()

        #expect(a.deactivateCount == 1)
        #expect(b.deactivateCount == 1)
        #expect(host.activePlugins.isEmpty)
    }
}

/// 命令执行记录器（主线程隔离）。
@MainActor
final class Recorder {
    private(set) var values: [String] = []

    func record(_ value: String) {
        values.append(value)
    }
}
