# Workbench —— 从零打造你的 macOS AI 工作台

这是课程《从零打造你的 macOS AI 工作台》的配套代码。课程每一章引用的代码块都逐字取自本仓库对应里程碑的 tag，所以**本仓库就是课程的唯一事实来源**——下表的里程碑表是章节与代码之间的对照关系。

Workbench 是一个 SwiftUI 写的 macOS 小应用：主窗口、设置窗口、菜单栏和命令面板都是宿主（host）摆出来的空壳，界面内容全部由插件贡献（侧边栏条目、设置面板、命令、菜单栏条目、Agent 工具）。课程用它讲清楚一套可以长跑的 macOS 插件架构。

## 环境要求

- macOS 14 或更高
- Xcode 16 或更高（提供 Swift 6 工具链；本仓库 `swift-tools-version: 6.0`，并开启了 Swift 6 语言模式）
- 不需要任何第三方依赖，`Package.swift` 里只有本仓库自己的目标

## 常用命令

```bash
swift build              # 编译全部目标（含 App 与截图工具）
swift test               # 跑全部测试：单元测试 + 架构测试
swift run WorkbenchApp   # 启动应用
swift run WorkbenchShots # 把壳视图渲染成 docs/screenshots/*.png
```

`swift run WorkbenchShots [输出目录]` 与 App 共用同一批壳视图（`WorkbenchUI`），只是把设置换成独立 suite、把笔记插件换成内存存储，所以截图不会碰到你的真实设置与 `~/Library/Application Support`。仓库不提交截图：在有图形会话的机器上运行上面那条命令即可重新生成到 `docs/screenshots/`（无窗口会话下 AppKit 画不出内容，只会得到空白图）。

## 目录结构

```
Sources/
  WorkbenchKit/            基础设施：日志、设置、钥匙串、事件总线、插件契约、工具注册表
  WorkbenchPlugin*/        插件：Settings / Command / Notes / Agent，各自只依赖 Kit
  WorkbenchFactory/        组合根：唯一「知道所有插件」的地方
  WorkbenchUI/             应用壳视图：主窗口 / 设置 / 菜单栏 / 命令面板
  WorkbenchApp/            应用入口：只有三个场景（WindowGroup / Settings / MenuBarExtra）
  WorkbenchShots/          截图工具：把壳视图渲染成 PNG
Tests/
  WorkbenchArchitectureTests/  架构规则：直接读 Package.swift 与插件源码
  WorkbenchKitTests/           Kit 单元测试 + 身份校验 / 错误规则回归测试
  WorkbenchPluginNotesTests/   笔记插件测试
  WorkbenchPluginAgentTests/   Agent 循环测试
```

依赖方向只有两条：

```
Kit ← Plugin ← Factory ← App
Kit ← UI ← App
```

`WorkbenchUI` 只依赖 `WorkbenchKit`，与插件和组合根都无关；`WorkbenchApp` 同时依赖 `WorkbenchFactory`、`WorkbenchUI` 与 `WorkbenchKit`，但不依赖任何具体插件。

插件之间互不依赖。这条规则不靠自觉——`Tests/WorkbenchArchitectureTests/ArchitectureRulesTests.swift` 每次 `swift test` 都会重新解析 `Package.swift` 并扫描插件源码，谁加了反向依赖，测试立刻变红。

## 里程碑

| 课程章节 | tag | 内容 |
| --- | --- | --- |
| 00-guide | `main` | 课程导览与最终成品 |
| 01-foundation | `m1-skeleton` | 包骨架与 Kit 基础设施（日志 / 设置 / 钥匙串） |
| 02-plugin-contract | `m2-plugin-contract` | 插件契约、注册表、宿主与事件总线 |
| 03-host | `m3-host-ui` | 组合根与 App 壳（主窗口 / 设置 / 菜单栏 / 命令面板） |
| 04-typical-plugins | `m4-settings-plugin` | 通用设置插件（纯 UI 贡献） |
| 04-typical-plugins | `m5-command-plugin` | 命令插件（命令面板 + 菜单栏条目） |
| 04-typical-plugins | `m6-notes-plugin` | 笔记插件（JSON 持久化 + 事件总线 + 身份校验） |
| 05-agent-loop | `m7-agent-loop` | Agent 循环（供应商协议 + 工具 + 最大迭代护栏） |
| 06-engineering | `m8-polish` | 工程约束（架构测试 + 身份校验 + 错误规则） |
| 07-appendix | `main` | 附录 |

查看某个里程碑的代码：

```bash
git checkout m6-notes-plugin
```
