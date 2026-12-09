import SwiftUI
import WorkbenchKit

/// 设置窗口：左侧是插件贡献的设置面板，右侧是选中面板的视图。
public struct SettingsRootView: View {
    public let host: PluginHost

    @State private var selection: String?

    public init(host: PluginHost, initialSelection: String? = nil) {
        self.host = host
        _selection = State(initialValue: initialSelection)
    }

    public var body: some View {
        NavigationSplitView {
            List(host.settingsPanels, selection: $selection) { panel in
                Label(panel.title, systemImage: panel.systemImage)
                    .tag(panel.id)
            }
            .navigationSplitViewColumnWidth(min: 160, ideal: 200)
        } detail: {
            if let selection, let panel = host.settingsPanels.first(where: { $0.id == selection }) {
                panel.view()
            } else {
                ContentUnavailableView(
                    "没有设置面板",
                    systemImage: "gearshape",
                    description: Text("插件可以通过 settingsPanel() 贡献设置面板。")
                )
            }
        }
        .frame(width: 720, height: 460)
    }
}
