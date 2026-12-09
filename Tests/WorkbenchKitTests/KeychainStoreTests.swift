import Testing
@testable import WorkbenchKit

/// 只测内存实现：真实钥匙串在测试进程里会弹授权框，也不可重复。
/// `KeychainStore` 与 `InMemoryKeychainStore` 实现同一个协议，契约一致。
struct KeychainStoreTests {
    @Test("写入 / 读取 / 覆盖 / 删除")
    func basicLifecycle() throws {
        let store = InMemoryKeychainStore()
        #expect(try store.value(for: "llm.apiKey") == nil)

        try store.set("sk-test", for: "llm.apiKey")
        #expect(try store.value(for: "llm.apiKey") == "sk-test")

        try store.set("sk-rotated", for: "llm.apiKey")
        #expect(try store.value(for: "llm.apiKey") == "sk-rotated")

        try store.remove("llm.apiKey")
        #expect(try store.value(for: "llm.apiKey") == nil)
    }

    @Test("删除不存在的 account 不抛错")
    func removingMissingAccountIsNoop() throws {
        let store = InMemoryKeychainStore()
        try store.remove("never.written")
        #expect(try store.value(for: "never.written") == nil)
    }

    @Test("account 之间互不干扰")
    func accountsAreIsolated() throws {
        let store = InMemoryKeychainStore()
        try store.set("a", for: "one")
        try store.set("b", for: "two")

        try store.remove("one")

        #expect(try store.value(for: "one") == nil)
        #expect(try store.value(for: "two") == "b")
    }
}
