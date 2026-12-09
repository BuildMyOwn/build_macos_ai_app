import Foundation

/// LLM 供应商契约。
///
/// 课程要点：宿主与 Agent 循环只认这个协议。换成真实供应商（OpenAI / Anthropic /
/// 本地模型）只需要新写一个实现，Agent 循环、工具注册表、界面都不用动。
/// 本仓库不发起任何网络请求，随包提供 `MockLLMProvider`。
public protocol LLMProvider: Sendable {
    var id: String { get }

    /// 流式返回一次补全。真实实现会边收边 yield；mock 会按脚本逐 token 吐出。
    func streamChat(_ request: ChatRequest) -> AsyncThrowingStream<ChatChunk, Error>
}
