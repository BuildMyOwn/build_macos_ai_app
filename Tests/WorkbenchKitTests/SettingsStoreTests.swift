import Foundation
import Testing
@testable import WorkbenchKit

/// 每个测试用独立的 UserDefaults suite，互不污染，也不碰宿主真实设置。
private func makeDefaults() -> UserDefaults {
    UserDefaults(suiteName: "workbench.tests.\(UUID().uuidString)")!
}

@MainActor
struct SettingsStoreTests {
    private struct Theme: Codable, Sendable, Equatable {
        let name: String
        let contrast: Int
    }

    @Test("基础类型：写入后落盘，换一个 store 仍能读回")
    func roundTripsScalarValues() {
        let defaults = makeDefaults()
        let key = SettingsKey<Bool>("general.showMenuBar", default: false)
        let intKey = SettingsKey<Int>("general.fontSize", default: 13)

        let store = SettingsStore(defaults: defaults)
        store.setValue(true, for: key)
        store.setValue(16, for: intKey)

        // 新建 store 只带着同一份 defaults，证明值确实写进了 UserDefaults。
        let reopened = SettingsStore(defaults: defaults)
        #expect(reopened.value(for: key) == true)
        #expect(reopened.value(for: intKey) == 16)
    }

    @Test("未写入时返回默认值")
    func returnsDefaultWhenUnset() {
        let store = SettingsStore(defaults: makeDefaults())
        let key = SettingsKey<String>("general.accent", default: "blue")
        #expect(store.value(for: key) == "blue")
        #expect(store.contains(key) == false)
    }

    @Test("Codable 值走 JSON 往返")
    func roundTripsCodableValue() {
        let defaults = makeDefaults()
        let key = SettingsKey<Theme>("general.theme", default: Theme(name: "system", contrast: 1))
        let store = SettingsStore(defaults: defaults)

        store.setValue(Theme(name: "dark", contrast: 3), for: key)

        let reopened = SettingsStore(defaults: defaults)
        #expect(reopened.value(for: key) == Theme(name: "dark", contrast: 3))
    }

    @Test("removeValue 之后回到默认值")
    func removeValueRestoresDefault() {
        let store = SettingsStore(defaults: makeDefaults())
        let key = SettingsKey<Int>("general.fontSize", default: 13)

        store.setValue(20, for: key)
        #expect(store.contains(key) == true)
        store.removeValue(for: key)

        #expect(store.value(for: key) == 13)
        #expect(store.contains(key) == false)
    }

    @Test("落盘类型对不上时回默认值，而不是崩溃")
    func fallsBackWhenStoredTypeMismatch() {
        let defaults = makeDefaults()
        defaults.set("not-a-bool", forKey: "general.showMenuBar")

        let store = SettingsStore(defaults: defaults)
        let key = SettingsKey<Bool>("general.showMenuBar", default: false)
        #expect(store.value(for: key) == false)
    }

    @Test("binding 读到的就是当前值，写入会落盘")
    func bindingReadsAndWrites() {
        let defaults = makeDefaults()
        let store = SettingsStore(defaults: defaults)
        let key = SettingsKey<Bool>("general.showMenuBar", default: false)

        let binding = store.binding(for: key)
        #expect(binding.wrappedValue == false)

        binding.wrappedValue = true

        #expect(store.value(for: key) == true)
        #expect(SettingsStore(defaults: defaults).value(for: key) == true)
    }
}
