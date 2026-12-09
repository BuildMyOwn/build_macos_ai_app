import AppKit
import SwiftUI
import WorkbenchKit

/// 菜单栏展开内容：插件贡献的条目 + 固定的退出项。
public struct MenuBarContentView: View {
    public let host: PluginHost

    public init(host: PluginHost) {
        self.host = host
    }

    public var body: some View {
        if host.menuBarItems.isEmpty {
            Text("没有插件贡献菜单栏条目")
        } else {
            ForEach(host.menuBarItems) { item in
                Button {
                    Task { await item.action() }
                } label: {
                    Label(item.title, systemImage: item.systemImage)
                }
            }
        }

        Divider()

        Button("退出 Workbench") {
            NSApp.terminate(nil)
        }
    }
}
