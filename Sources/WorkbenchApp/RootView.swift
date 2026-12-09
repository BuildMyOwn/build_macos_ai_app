import AppKit
import SwiftUI
import WorkbenchKit

/// 主窗口：左侧是插件贡献的侧边栏条目，右侧是选中条目的视图。
struct RootView: View {
    let host: PluginHost

    @State private var selection: String?
    @State private var isShowingPalette = false
    @State private var openSettingsSubscription: EventSubscription?

    var body: some View {
        NavigationSplitView {
            List(host.sidebarItems, selection: $selection) { item in
                Label(item.title, systemImage: item.systemImage)
                    .tag(item.id)
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 220)
        } detail: {
            if let selection, let item = host.sidebarItems.first(where: { $0.id == selection }) {
                item.view()
            } else {
                ContentUnavailableView(
                    "没有可显示的插件",
                    systemImage: "puzzlepiece.extension",
                    description: Text("在 WorkbenchAssembly.makePlugins() 里注册插件后，这里会出现它们贡献的侧边栏条目。")
                )
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isShowingPalette = true
                } label: {
                    Label("命令面板", systemImage: "command")
                }
                .keyboardShortcut("k", modifiers: .command)
            }
        }
        .sheet(isPresented: $isShowingPalette) {
            CommandPaletteView(host: host)
        }
        .task {
            // 插件只发布「意图」事件，App 负责把意图变成真正的窗口操作。
            openSettingsSubscription = host.eventBus.subscribe(OpenSettingsRequested.self) { _ in
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }
        }
        .onDisappear {
            openSettingsSubscription?.cancel()
            openSettingsSubscription = nil
        }
        .frame(minWidth: 720, minHeight: 480)
    }
}
