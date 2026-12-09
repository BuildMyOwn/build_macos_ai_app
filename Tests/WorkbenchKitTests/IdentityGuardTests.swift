import Foundation
import Testing
@testable import WorkbenchKit

@MainActor
struct IdentityGuardTests {
    @Test("上下文没变时 token 仍然有效")
    func tokenStaysValidWhileContextIsUnchanged() {
        let identity = IdentityGuard("note-1")
        let token = identity.token()

        #expect(token.isCurrent(identity))
        #expect(token.identity == "note-1")
    }

    @Test("切换上下文后旧 token 失效")
    func tokenBecomesStaleAfterSwitch() {
        let identity = IdentityGuard("note-1")
        let token = identity.token()

        identity.update("note-2")

        #expect(token.isCurrent(identity) == false)
        #expect(identity.token().isCurrent(identity))
        #expect(identity.identity == "note-2")
    }

    @Test("切回同一个身份也算新一轮：更早的请求必须作废")
    func reselectingSameIdentityStillInvalidatesOlderTokens() {
        let identity = IdentityGuard("note-1")
        let old = identity.token()

        identity.update("note-2")
        identity.update("note-1")

        #expect(old.isCurrent(identity) == false)
    }

    /// 回归测试（对应约定）：用延迟构造「旧请求晚到」，断言新状态不被覆盖。
    @Test("旧请求晚到时结果被丢弃，不覆盖当前状态")
    func staleAsyncResultDoesNotOverwriteNewState() async {
        let identity = IdentityGuard("note-1")
        var state = "加载中"

        // 用户选中 note-1，发起加载
        let staleToken = identity.token()
        let staleLoad = Task { () -> String in
            try? await Task.sleep(for: .milliseconds(30))
            return "note-1 的数据"
        }

        // await 期间用户切到了 note-2，并完成了它自己的加载
        identity.update("note-2")
        let freshToken = identity.token()
        let freshLoad = Task { () -> String in
            try? await Task.sleep(for: .milliseconds(5))
            return "note-2 的数据"
        }

        let freshValue = await freshLoad.value
        if freshToken.isCurrent(identity) { state = freshValue }

        // 旧请求后到
        let staleValue = await staleLoad.value
        if staleToken.isCurrent(identity) { state = staleValue }

        #expect(state == "note-2 的数据")
    }

    /// 错误分支同样要校验：旧请求的失败不能覆盖新上下文的界面。
    @Test("旧请求的失败不会覆盖新上下文")
    func staleFailureIsIgnored() async {
        let identity = IdentityGuard("note-1")
        var errorMessage: String?

        let staleToken = identity.token()
        identity.update("note-2")

        do {
            throw TestError.loadFailed
        } catch {
            // 模拟：await 结束后的 catch 分支
            if staleToken.isCurrent(identity) {
                errorMessage = String(describing: error)
            }
        }

        #expect(errorMessage == nil)
    }

    private enum TestError: Error {
        case loadFailed
    }
}
