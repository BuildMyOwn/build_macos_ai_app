import SwiftUI
import WorkbenchKit

/// 「通用」设置面板的视图。
///
/// 课程要点：视图不自己存状态，全部走 `SettingsStore` 的类型化 binding。
/// 写入立即落盘，读取带默认值，所以这里没有任何 `if let` 或「首次启动」分支。
struct GeneralSettingsView: View {
    let settings: SettingsStore

    var body: some View {
        Form {
            Section("外观") {
                Toggle(
                    "在菜单栏显示图标",
                    isOn: settings.binding(for: GeneralSettingsKeys.showMenuBarExtra)
                )

                Picker(
                    "强调色",
                    selection: settings.binding(for: GeneralSettingsKeys.accentColorName)
                ) {
                    ForEach(AccentOption.allCases) { option in
                        Text(option.title).tag(option.rawValue)
                    }
                }
            }

            Section("诊断") {
                Toggle(
                    "记录详细日志",
                    isOn: settings.binding(for: GeneralSettingsKeys.verboseLogging)
                )
                Text("打开后，插件会输出更多 debug 级别日志，可在 Console.app 按 subsystem 过滤。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("通用")
    }
}
