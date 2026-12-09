import Foundation

/// 请求打开设置窗口。
///
/// 由命令插件发布，App 订阅后真正打开 Settings 场景。
/// 命令插件因此不需要知道窗口怎么开，也不需要 import App。
public struct OpenSettingsRequested: WorkbenchEvent {
    public init() {}
}

/// 请求新建一条笔记。
///
/// 由命令插件发布，笔记插件订阅后真正落盘。
/// 这是「插件之间不互相 import，只靠 Kit 里的意图事件对话」的标准例子。
public struct NewNoteRequested: WorkbenchEvent {
    public let title: String

    public init(title: String = "未命名笔记") {
        self.title = title
    }
}
