import SwiftUI

/// 设置窗口里的一个面板。
///
/// 结构与 `SidebarItem` 相同，但语义不同：设置面板属于 Settings 场景，
/// 侧边栏条目属于主窗口。分开命名是为了让插件作者一眼看出自己该实现哪个。
public struct SettingsPanel: Identifiable {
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
