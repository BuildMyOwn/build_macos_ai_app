import SwiftUI
import WorkbenchKit

/// 「通用设置」插件：只贡献一个设置面板，不持有任何业务状态。
///
/// 课程要点：这是最小的插件形态——四个身份属性 + `activate` 记住 context +
/// 一个贡献方法。注意它**没有** import 任何别的插件，也不需要知道宿主是谁。
@MainActor
public final class SettingsPlugin: WorkbenchPlugin {
    public let id = "com.example.workbench.plugin.settings"
    public let name = "通用设置"
    public let iconName = "gearshape"
    public let version = "1.0.0"

    /// 宿主在 `activate` 时交过来的基础设施；停用后清空，
    /// 这样即便宿主仍然调用贡献方法，也不会拿到失效的 context。
    private var context: PluginContext?

    public init() {}

    public func activate(context: PluginContext) throws {
        self.context = context
        context.logger.info("通用设置插件已启动")
    }

    public func deactivate() {
        context = nil
    }

    public func settingsPanel() -> SettingsPanel? {
        guard let context else { return nil }
        return SettingsPanel(
            id: "\(id).general",
            title: "通用",
            systemImage: "gearshape"
        ) {
            GeneralSettingsView(settings: context.settings)
        }
    }
}
