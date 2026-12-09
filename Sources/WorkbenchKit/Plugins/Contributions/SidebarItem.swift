import SwiftUI

/// 主窗口侧边栏里的一个条目。
///
/// 视图用 `@ViewBuilder` 闭包延迟构造：宿主只保存「怎么造视图」，
/// 真正造视图发生在渲染那一刻，因此插件内部状态变化能自然反映到界面。
public struct SidebarItem: Identifiable {
    public let id: String
    public let title: String
    public let systemImage: String
    private let makeView: @MainActor () -> AnyView

    public init<Content: View>(
        id: String,
        title: String,
        systemImage: String,
        @ViewBuilder view: @escaping @MainActor () -> Content
    ) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.makeView = { AnyView(view()) }
    }

    @MainActor
    public func view() -> AnyView {
        makeView()
    }
}
