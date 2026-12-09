import WorkbenchKit

/// 「通用设置」插件拥有的设置键。
///
/// 课程要点：键名带插件自己的前缀，值类型和默认值写死在一个地方。
/// 视图、插件、甚至将来别的插件想读同一个值，都从这里取 `SettingsKey`，
/// 不会出现「同一个键名在两个文件里各写一遍、默认值还不一样」。
public enum GeneralSettingsKeys {
    public static let showMenuBarExtra = SettingsKey<Bool>(
        "general.showMenuBarExtra",
        default: true
    )

    public static let accentColorName = SettingsKey<String>(
        "general.accentColorName",
        default: "blue"
    )

    public static let verboseLogging = SettingsKey<Bool>(
        "general.verboseLogging",
        default: false
    )
}

/// 强调色可选项。
public enum AccentOption: String, CaseIterable, Identifiable, Sendable {
    case blue
    case purple
    case green
    case orange

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .blue: "蓝色"
        case .purple: "紫色"
        case .green: "绿色"
        case .orange: "橙色"
        }
    }
}
