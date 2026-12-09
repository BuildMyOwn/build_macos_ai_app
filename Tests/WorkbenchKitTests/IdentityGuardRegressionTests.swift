import Foundation
import Testing
@testable import WorkbenchKit

/// 回归测试（对应约定：异步写回共享状态必须带身份校验）。
///
/// 课程要点：这条约定要防的 bug 是「先发起的异步写晚到，把用户刚切换后的新状态覆盖掉」。
/// 光断言「守卫生效」不够直观，所以这里用同一个竞态跑两遍：
/// - 不校验：复现 bug，新状态被旧结果覆盖；
/// - 校验：旧写入被拒绝，新状态保住。
///
/// 顺序完全由测试控制（用闸门放行慢请求），不靠 sleep，所以不会偶发失败。
@MainActor
struct IdentityGuardRegressionTests {
    /// 一道闸门：让慢请求真的停在 `await` 上，直到调用方放行。
    private actor Gate {
        private var isOpen = false
        private var waiters: [CheckedContinuation<Void, Never>] = []

        func wait() async {
            if isOpen { return }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                waiters.append(continuation)
            }
        }

        func open() {
            isOpen = true
            let pending = waiters
            waiters = []
            for waiter in pending { waiter.resume() }
        }
    }

    /// 跑一遍「旧请求晚到」的竞态。
    /// - Parameter guarded: 写回前是否比对身份。
    /// - Returns: 最终状态，以及旧写入是否被守卫拒绝。
    private func runRace(guarded: Bool) async -> (state: String, rejected: Bool) {
        let gate = Gate()
        let identity = IdentityGuard("note-1")
        var state = "（空）"

        // 1. 捕获身份，发起一次慢读取——它会停在 await 上。
        let staleToken = identity.token()
        let staleLoad = Task { () -> String in
            await gate.wait()
            return "note-1 的数据"
        }

        // 2. await 期间用户切到 note-2，新请求已经写回。
        identity.update("note-2")
        state = "note-2 的数据"

        // 3. 旧请求现在才完成。
        await gate.open()
        let staleValue = await staleLoad.value

        // 4. 写回前比对身份。
        if guarded, staleToken.isCurrent(identity) == false {
            return (state, true)
        }
        state = staleValue
        return (state, false)
    }

    @Test("复现 bug：不校验身份时，慢的旧写入会覆盖更新的状态")
    func unguardedWriteOverwritesNewerState() async {
        let outcome = await runRace(guarded: false)

        #expect(outcome.rejected == false)
        #expect(outcome.state == "note-1 的数据")  // 新状态被旧结果盖掉了
    }

    @Test("同一竞态加上身份校验：旧写入被拒绝，新状态保住")
    func guardedWriteRejectsStaleResult() async {
        let outcome = await runRace(guarded: true)

        #expect(outcome.rejected)
        #expect(outcome.state == "note-2 的数据")
    }

    @Test("守卫拒绝的是「晚到」，不是「身份不同」：切回同一身份照样作废更早的写入")
    func staleWriteIsRejectedEvenWhenIdentityComesBack() {
        let identity = IdentityGuard("note-1")
        var state = "（空）"
        let staleToken = identity.token()

        identity.update("note-2")
        identity.update("note-1")  // 用户又切回来了，但这是新的一轮
        state = "note-1（新的一轮）"

        guard staleToken.isCurrent(identity) else {
            #expect(state == "note-1（新的一轮）")
            return
        }
        Issue.record("切回同一身份后，更早的 token 不应再被认作当前上下文")
    }

    @Test("错误分支同样校验：旧请求的失败不会盖住新上下文")
    func staleFailureIsRejected() {
        let identity = IdentityGuard("note-1")
        var errorMessage: String?
        let staleToken = identity.token()

        identity.update("note-2")

        // 模拟 await 之后落到 catch 的那一刻。
        do {
            throw TestError.loadFailed
        } catch {
            guard staleToken.isCurrent(identity) else {
                #expect(errorMessage == nil)
                return
            }
            errorMessage = String(describing: error)
        }
        Issue.record("旧请求的失败不应该写进新上下文")
    }

    private enum TestError: Error {
        case loadFailed
    }
}
