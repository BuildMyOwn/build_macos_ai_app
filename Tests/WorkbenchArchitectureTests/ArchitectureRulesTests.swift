import Foundation
import Testing

/// 架构规则的可执行版本。
///
/// 课程要点（工程约束）：架构约定如果只写在文档里，迟早会被下一次重构打破。
/// 所以这里把「依赖方向」写成测试：`swift test` 每次都会重新读 `Package.swift`
/// 和插件源码，谁加了一条反向 import，测试立刻变红。
///
/// 规则本身拆成纯函数（`ArchitectureRules`），这样除了校验真实仓库，
/// 还能用一份「故意写错」的清单证明规则真的会失败——不会因为解析器失灵
/// 而永远变绿。

// MARK: - Package.swift 解析

/// `Package.swift` 里的一个 target 声明。
struct PackageTarget: Equatable, Sendable {
    enum Kind: String, Sendable {
        case target
        case executableTarget
        case testTarget
    }

    let name: String
    let kind: Kind
    /// `dependencies:` 数组里的字符串字面量（只关心包内目标名）。
    let dependencies: [String]
}

enum PackageManifestError: Error, CustomStringConvertible {
    case manifestNotFound(URL)
    case targetsArrayNotFound

    var description: String {
        switch self {
        case .manifestNotFound(let url):
            return "找不到 Package.swift：\(url.path)"
        case .targetsArrayNotFound:
            return "Package.swift 里找不到 targets: [...] 数组"
        }
    }
}

/// 一个够用的 `Package.swift` 解析器：只认 target 声明与它的 `dependencies`。
enum PackageManifest {
    static func load(packageRoot: URL) throws -> [PackageTarget] {
        let url = packageRoot.appendingPathComponent("Package.swift")
        guard let source = try? String(contentsOf: url, encoding: .utf8) else {
            throw PackageManifestError.manifestNotFound(url)
        }
        return try parse(source)
    }

    static func parse(_ source: String) throws -> [PackageTarget] {
        let code = strippingComments(source)

        // `targets:` 在 products 的 `.library(name:targets:)` 里也出现过，
        // 真正要的是包级别那个最大的数组。
        guard let targetsBody = largestArrayBody(in: code, label: "targets") else {
            throw PackageManifestError.targetsArrayNotFound
        }

        var targets: [PackageTarget] = []
        for (kind, body) in declarations(in: targetsBody) {
            guard let name = firstCapture(in: body, pattern: "name\\s*:\\s*\"([^\"]+)\"") else {
                continue
            }
            targets.append(
                PackageTarget(name: name, kind: kind, dependencies: dependencies(in: body))
            )
        }
        return targets
    }

    // MARK: 私有

    private static func strippingComments(_ source: String) -> String {
        source
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { line -> Substring in
                guard let range = line.range(of: "//") else { return line }
                return line[line.startIndex..<range.lowerBound]
            }
            .joined(separator: "\n")
    }

    /// 找到 `label: [` 的所有出现，返回跨度最大的那个数组的内部文本。
    private static func largestArrayBody(in code: String, label: String) -> String? {
        var best: String?
        for matchRange in matchRanges(in: code, pattern: "\(label)\\s*:\\s*\\[") {
            let open = code.index(before: matchRange.upperBound)
            guard let end = endOfBalanced(in: code[open...], open: "[", close: "]") else { continue }
            let body = String(code[code.index(after: open)..<end])
            if best == nil || body.count > best!.count { best = body }
        }
        return best
    }

    /// 扫出 `targets: [...]` 里的每个 `.target(` / `.executableTarget(` / `.testTarget(` 声明。
    private static func declarations(in targetsBody: String) -> [(PackageTarget.Kind, String)] {
        var result: [(PackageTarget.Kind, String)] = []
        let pattern = "\\.(target|executableTarget|testTarget)\\s*\\("
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let full = NSRange(targetsBody.startIndex..<targetsBody.endIndex, in: targetsBody)

        for match in regex.matches(in: targetsBody, range: full) {
            guard let kindRange = Range(match.range(at: 1), in: targetsBody),
                  let matchRange = Range(match.range, in: targetsBody),
                  let kind = PackageTarget.Kind(rawValue: String(targetsBody[kindRange]))
            else { continue }

            let open = targetsBody.index(before: matchRange.upperBound)
            guard let end = endOfBalanced(in: targetsBody[open...], open: "(", close: ")") else {
                continue
            }
            result.append((kind, String(targetsBody[targetsBody.index(after: open)..<end])))
        }
        return result
    }

    private static func dependencies(in declarationBody: String) -> [String] {
        guard let arrayBody = largestArrayBody(in: declarationBody, label: "dependencies") else {
            return []
        }
        return allCaptures(in: arrayBody, pattern: "\"([^\"]+)\"")
    }

    private static func endOfBalanced(
        in code: Substring,
        open: Character,
        close: Character
    ) -> String.Index? {
        var depth = 0
        var index = code.startIndex
        while index < code.endIndex {
            let character = code[index]
            if character == open { depth += 1 }
            if character == close {
                depth -= 1
                if depth == 0 { return code.index(after: index) }
            }
            index = code.index(after: index)
        }
        return nil
    }

    private static func matchRanges(in text: String, pattern: String) -> [Range<String.Index>] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let full = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: full).compactMap { Range($0.range, in: text) }
    }

    private static func allCaptures(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let full = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: full).compactMap { match in
            guard let range = Range(match.range(at: 1), in: text) else { return nil }
            return String(text[range])
        }
    }

    private static func firstCapture(in text: String, pattern: String) -> String? {
        allCaptures(in: text, pattern: pattern).first
    }
}

// MARK: - 规则

/// 依赖方向：`Kit ← Plugin ← Factory ← UI ← App`。
enum ArchitectureRules {
    static let kit = "WorkbenchKit"
    static let ui = "WorkbenchUI"
    static let factory = "WorkbenchFactory"
    static let app = "WorkbenchApp"

    /// 包内插件库目标（`WorkbenchPlugin*`，不含 `...Tests` 测试目标）。
    static func pluginTargets(in targets: [PackageTarget]) -> [String] {
        targets
            .filter { $0.kind == .target && $0.name.hasPrefix("WorkbenchPlugin") }
            .map(\.name)
    }

    /// 返回所有被违反的规则；空数组表示通过。
    static func dependencyViolations(in targets: [PackageTarget]) -> [String] {
        var violations: [String] = []
        let byName = Dictionary(targets.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        let allNames = Set(targets.map(\.name))
        let plugins = pluginTargets(in: targets)

        func require(_ name: String) -> PackageTarget? {
            guard let target = byName[name] else {
                violations.append("Package.swift 里找不到目标 \(name)")
                return nil
            }
            return target
        }

        // 0. 依赖必须是包内已声明的目标（出现陌生名字说明清单变了，规则要同步更新）。
        for target in targets {
            for dependency in target.dependencies where !allNames.contains(dependency) {
                violations.append(
                    "\(target.name) 依赖了包内不存在的目标 \(dependency)：架构规则需要同步更新"
                )
            }
        }

        // 1. Kit 不依赖包内任何目标。
        if let kitTarget = require(kit) {
            for dependency in kitTarget.dependencies where allNames.contains(dependency) {
                violations.append("\(kit) 不允许依赖包内目标，实际依赖了 \(dependency)")
            }
        }

        // 2 & 3. 插件只依赖 Kit；插件之间互不依赖。
        if plugins.isEmpty {
            violations.append("没有找到任何 WorkbenchPlugin* 目标")
        }
        for plugin in plugins.sorted() {
            guard let target = byName[plugin] else { continue }
            for dependency in target.dependencies {
                if dependency.hasPrefix("WorkbenchPlugin"), dependency != plugin {
                    violations.append("插件 \(plugin) 不允许依赖另一个插件 \(dependency)")
                } else if dependency != kit {
                    violations.append("插件 \(plugin) 只能依赖 \(kit)，实际依赖了 \(dependency)")
                }
            }
        }

        // 4. UI 只依赖 Kit（壳视图能被截图工具复用，所以不能碰插件）。
        if let uiTarget = require(ui) {
            let unexpected = uiTarget.dependencies.filter { $0 != kit }
            if !unexpected.isEmpty {
                violations.append("\(ui) 只能依赖 \(kit)，实际还依赖了 \(unexpected.sorted())")
            }
            if !uiTarget.dependencies.contains(kit) {
                violations.append("\(ui) 应当依赖 \(kit)")
            }
        }

        // 5. Factory 依赖 Kit + 全部插件库（唯一「知道所有插件」的地方）。
        if let factoryTarget = require(factory) {
            let expected = Set([kit] + plugins)
            let actual = Set(factoryTarget.dependencies)
            if actual != expected {
                violations.append("\(factory) 应当依赖 \(expected.sorted())，实际是 \(actual.sorted())")
            }
        }

        // 6. App 依赖 Factory + Kit + UI，不直接依赖任何插件。
        if let appTarget = require(app) {
            let expected: Set<String> = [factory, kit, ui]
            let actual = Set(appTarget.dependencies)
            if actual != expected {
                violations.append("\(app) 应当依赖 \(expected.sorted())，实际是 \(actual.sorted())")
            }
        }

        return violations
    }

    /// 插件源码里只允许 import 自己与 `WorkbenchKit`。
    static func importViolations(
        pluginModule: String,
        fileName: String,
        source: String
    ) -> [String] {
        var violations: [String] = []
        let pattern = "(?m)^\\s*(?:@testable\\s+)?import\\s+([A-Za-z_][A-Za-z0-9_]*)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let full = NSRange(source.startIndex..<source.endIndex, in: source)
        for match in regex.matches(in: source, range: full) {
            guard let moduleRange = Range(match.range(at: 1), in: source) else { continue }
            let module = String(source[moduleRange])
            guard module.hasPrefix("Workbench") else { continue }
            if module == pluginModule || module == kit { continue }
            violations.append("\(fileName) 不允许 import \(module)")
        }
        return violations
    }
}

// MARK: - 测试

struct ArchitectureRulesTests {
    /// 从 `#filePath` 往上找仓库根目录（包含 `Package.swift` 的那一层）。
    private static func packageRoot() throws -> URL {
        var directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        while directory.path != "/" {
            let manifest = directory.appendingPathComponent("Package.swift")
            if FileManager.default.fileExists(atPath: manifest.path) { return directory }
            directory.deleteLastPathComponent()
        }
        throw PackageManifestError.manifestNotFound(URL(fileURLWithPath: #filePath))
    }

    @Test("Package.swift 的依赖方向符合 Kit ← Plugin ← Factory ← UI ← App")
    func manifestFollowsDependencyDirection() throws {
        let targets = try PackageManifest.load(packageRoot: try Self.packageRoot())
        let violations = ArchitectureRules.dependencyViolations(in: targets)

        #expect(violations.isEmpty, Comment(rawValue: "架构违规：\n" + violations.joined(separator: "\n")))

        // 解析器不能「什么都没读到」还通过。
        let names = Set(targets.map(\.name))
        #expect(names.contains("WorkbenchKit"))
        #expect(names.contains("WorkbenchUI"))
        #expect(names.contains("WorkbenchFactory"))
        #expect(names.contains("WorkbenchApp"))
        #expect(ArchitectureRules.pluginTargets(in: targets).count == 4)
    }

    @Test("插件源码不 import 其它插件，也不 import 宿主层模块")
    func pluginSourcesDoNotImportOtherModules() throws {
        let sources = try Self.packageRoot().appendingPathComponent("Sources", isDirectory: true)
        let directories = try FileManager.default.contentsOfDirectory(
            at: sources,
            includingPropertiesForKeys: [.isDirectoryKey]
        )
        .filter { url in
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            return isDirectory && url.lastPathComponent.hasPrefix("WorkbenchPlugin")
        }

        #expect(directories.count == 4, "应当有 4 个插件源码目录")

        var scanned = 0
        var violations: [String] = []
        for directory in directories.sorted(by: { $0.path < $1.path }) {
            let module = directory.lastPathComponent
            let enumerator = FileManager.default.enumerator(
                at: directory,
                includingPropertiesForKeys: nil
            )
            while let file = enumerator?.nextObject() as? URL {
                guard file.pathExtension == "swift" else { continue }
                scanned += 1
                guard let source = try? String(contentsOf: file, encoding: .utf8) else {
                    violations.append("读不到 \(file.path)")
                    continue
                }
                violations += ArchitectureRules.importViolations(
                    pluginModule: module,
                    fileName: "\(module)/\(file.lastPathComponent)",
                    source: source
                )
            }
        }

        #expect(scanned > 0, "一个插件源码文件都没扫到")
        #expect(violations.isEmpty, Comment(rawValue: "架构违规：\n" + violations.joined(separator: "\n")))
    }

    // MARK: 规则本身必须能失败

    @Test("规则会失败：插件依赖另一个插件")
    func ruleRejectsPluginDependingOnPlugin() {
        let targets = [
            PackageTarget(name: "WorkbenchKit", kind: .target, dependencies: []),
            PackageTarget(
                name: "WorkbenchPluginNotes",
                kind: .target,
                dependencies: ["WorkbenchKit"]
            ),
            PackageTarget(
                name: "WorkbenchPluginAgent",
                kind: .target,
                dependencies: ["WorkbenchKit", "WorkbenchPluginNotes"]
            ),
        ]

        let violations = ArchitectureRules.dependencyViolations(in: targets)

        #expect(violations.contains { $0.contains("不允许依赖另一个插件") })
    }

    @Test("规则会失败：Kit 反向依赖插件")
    func ruleRejectsKitDependingOnPlugin() {
        let targets = [
            PackageTarget(
                name: "WorkbenchKit",
                kind: .target,
                dependencies: ["WorkbenchPluginNotes"]
            ),
            PackageTarget(
                name: "WorkbenchPluginNotes",
                kind: .target,
                dependencies: ["WorkbenchKit"]
            ),
        ]

        let violations = ArchitectureRules.dependencyViolations(in: targets)

        #expect(violations.contains { $0.contains("不允许依赖包内目标") })
    }

    @Test("规则会失败：插件源码 import 另一个插件")
    func ruleRejectsCrossPluginImport() {
        let source = """
        import Foundation
        import WorkbenchKit
        @testable import WorkbenchPluginNotes
        """

        let violations = ArchitectureRules.importViolations(
            pluginModule: "WorkbenchPluginAgent",
            fileName: "AgentPlugin.swift",
            source: source
        )

        #expect(violations == ["AgentPlugin.swift 不允许 import WorkbenchPluginNotes"])
    }

    @Test("解析器认得声明与依赖数组")
    func parserReadsDeclarations() throws {
        let manifest = """
        // swift-tools-version: 6.0
        import PackageDescription

        let package = Package(
            products: [
                .library(name: "WorkbenchKit", targets: ["WorkbenchKit"]),
            ],
            targets: [
                .target(name: "WorkbenchKit"),
                .target(name: "WorkbenchPluginNotes", dependencies: ["WorkbenchKit"]),
                .executableTarget(
                    name: "WorkbenchApp",
                    dependencies: ["WorkbenchFactory", "WorkbenchKit"]
                ),
                .testTarget(name: "WorkbenchKitTests", dependencies: ["WorkbenchKit"]),
            ]
        )
        """

        let targets = try PackageManifest.parse(manifest)

        #expect(targets.map(\.name) == [
            "WorkbenchKit", "WorkbenchPluginNotes", "WorkbenchApp", "WorkbenchKitTests",
        ])
        #expect(targets[0].dependencies.isEmpty)
        #expect(targets[1].dependencies == ["WorkbenchKit"])
        #expect(targets[2].kind == .executableTarget)
        #expect(targets[2].dependencies == ["WorkbenchFactory", "WorkbenchKit"])
        #expect(targets[3].kind == .testTarget)
    }
}
