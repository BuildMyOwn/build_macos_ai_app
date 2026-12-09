import Foundation
import Testing
@testable import WorkbenchKit

@MainActor
struct ToolRegistryTests {
    @Test("注册后按名字取到工具，注册顺序被保留")
    func registersAndLooksUp() throws {
        let registry = ToolRegistry()
        try registry.register(EchoTool(name: "echo"))
        try registry.register(FailingTool(name: "boom"))

        #expect(registry.toolNames == ["echo", "boom"])
        #expect(registry.allTools.count == 2)
        #expect(registry.tool(named: "echo")?.name == "echo")
        #expect(registry.tool(named: "nope") == nil)
    }

    @Test("同名工具重复注册抛错")
    func duplicateToolNameThrows() throws {
        let registry = ToolRegistry()
        try registry.register(EchoTool(name: "echo"))

        #expect(throws: ToolRegistryError.self) {
            try registry.register(EchoTool(name: "echo"))
        }
        #expect(registry.toolNames == ["echo"])
    }

    @Test("撤回工具是幂等的")
    func unregisterIsIdempotent() throws {
        let registry = ToolRegistry()
        try registry.register(EchoTool(name: "echo"))

        registry.unregister(name: "echo")
        registry.unregister(name: "echo")

        #expect(registry.toolNames.isEmpty)
        #expect(registry.tool(named: "echo") == nil)
    }

    @Test("成功执行返回 isError == false 的结果")
    func successfulExecutionReturnsResult() async throws {
        let registry = ToolRegistry()
        try registry.register(EchoTool(name: "echo"))

        let result = try await registry.execute(
            ToolCall(id: "call-1", name: "echo", arguments: ["text": .string("hi")])
        )

        #expect(result.callID == "call-1")
        #expect(result.toolName == "echo")
        #expect(result.content == "hi")
        #expect(result.isError == false)
    }

    @Test("工具抛错时注册表也抛错，而不是返回错误字符串")
    func failingToolThrows() async throws {
        let registry = ToolRegistry()
        try registry.register(FailingTool(name: "boom"))

        do {
            _ = try await registry.execute(ToolCall(id: "call-1", name: "boom"))
            Issue.record("失败工具必须抛错")
        } catch let error as ToolExecutionError {
            guard case .executionFailed(let toolName, let reason) = error else {
                Issue.record("应当是 executionFailed，实际是 \(error)")
                return
            }
            #expect(toolName == "boom")
            #expect(reason == "disk is on fire")
        }
    }

    @Test("非工具错误被统一包装成 executionFailed")
    func rawErrorsAreWrapped() async throws {
        let registry = ToolRegistry()
        try registry.register(RawFailingTool(name: "raw"))

        do {
            _ = try await registry.execute(ToolCall(id: "call-1", name: "raw"))
            Issue.record("应当抛错")
        } catch let error as ToolExecutionError {
            guard case .executionFailed(let toolName, _) = error else {
                Issue.record("应当是 executionFailed，实际是 \(error)")
                return
            }
            #expect(toolName == "raw")
        }
    }

    @Test("已抛出的工具错误不会被二次包装")
    func toolErrorsAreNotDoubleWrapped() async throws {
        let registry = ToolRegistry()
        try registry.register(FailingTool(name: "boom"))

        do {
            _ = try await registry.execute(ToolCall(id: "call-1", name: "boom"))
            Issue.record("应当抛错")
        } catch let error as ToolExecutionError {
            guard case .executionFailed(_, let reason) = error else {
                Issue.record("应当是 executionFailed，实际是 \(error)")
                return
            }
            #expect(reason == "disk is on fire")
        }
    }

    @Test("未知工具抛 toolNotFound")
    func unknownToolThrows() async throws {
        let registry = ToolRegistry()

        do {
            _ = try await registry.execute(ToolCall(id: "call-1", name: "ghost"))
            Issue.record("应当抛错")
        } catch let error as ToolExecutionError {
            guard case .toolNotFound(let toolName) = error else {
                Issue.record("应当是 toolNotFound，实际是 \(error)")
                return
            }
            #expect(toolName == "ghost")
        }
    }

    @Test("缺必填参数在进入工具实现之前就被拒绝")
    func missingRequiredArgumentThrows() async throws {
        let registry = ToolRegistry()
        try registry.register(EchoTool(name: "echo"))

        do {
            _ = try await registry.execute(ToolCall(id: "call-1", name: "echo", arguments: [:]))
            Issue.record("应当抛错")
        } catch let error as ToolExecutionError {
            guard case .invalidArguments(let toolName, let reason) = error else {
                Issue.record("应当是 invalidArguments，实际是 \(error)")
                return
            }
            #expect(toolName == "echo")
            #expect(reason.contains("text"))
        }
    }

    @Test("参数类型与 schema 不符时抛 invalidArguments")
    func argumentTypeMismatchThrows() async throws {
        let registry = ToolRegistry()
        try registry.register(EchoTool(name: "echo"))

        do {
            _ = try await registry.execute(
                ToolCall(id: "call-1", name: "echo", arguments: ["text": .number(3)])
            )
            Issue.record("应当抛错")
        } catch let error as ToolExecutionError {
            guard case .invalidArguments = error else {
                Issue.record("应当是 invalidArguments，实际是 \(error)")
                return
            }
        }
    }

    @Test("schema 导出为模型可读的 JSON Schema")
    func schemaRendersAsJSONSchema() {
        let schema = ToolInputSchema(parameters: [
            ToolParameter(name: "text", type: .string, description: "Text to echo", isRequired: true),
            ToolParameter(name: "times", type: .integer, description: "Repeat count"),
        ])

        let json = schema.jsonSchema()

        #expect(json["type"]?.stringValue == "object")
        #expect(json["properties"]?["text"]?["type"]?.stringValue == "string")
        #expect(json["properties"]?["times"]?["type"]?.stringValue == "integer")
        #expect(json["required"]?.arrayValue?.compactMap(\.stringValue) == ["text"])
    }

    @Test("JSONValue 数值只在是整数时才给出 intValue")
    func jsonValueIntegerAccess() {
        #expect(JSONValue.number(3).intValue == 3)
        #expect(JSONValue.number(1.5).intValue == nil)
        #expect(JSONValue.string("3").intValue == nil)
        #expect(JSONValue.bool(true).boolValue == true)
        #expect(JSONValue.null.stringValue == nil)
    }

    @Test("JSONValue 能 Codable 往返")
    func jsonValueRoundTrips() throws {
        let value: JSONValue = .object([
            "text": .string("hi"),
            "count": .number(2),
            "flag": .bool(true),
            "list": .array([.string("a"), .null]),
        ])

        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode(JSONValue.self, from: data)

        #expect(decoded == value)
    }
}
