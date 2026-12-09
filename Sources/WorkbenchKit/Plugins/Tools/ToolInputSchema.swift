import Foundation

/// 工具参数的类型。
public enum ToolParameterType: String, Sendable, CaseIterable {
    case string
    case integer
    case number
    case boolean
}

/// 工具的一个入参声明。
public struct ToolParameter: Sendable, Equatable {
    public let name: String
    public let type: ToolParameterType
    public let description: String
    public let isRequired: Bool

    public init(name: String, type: ToolParameterType, description: String, isRequired: Bool = false) {
        self.name = name
        self.type = type
        self.description = description
        self.isRequired = isRequired
    }
}

/// 工具入参的简化 JSON Schema。
///
/// 课程要点：`inputSchema` 既是给模型看的说明书，也是宿主做参数校验的依据。
/// 两边必须是同一份声明——schema 写了 `integer`，宿主就按整数校验，
/// 这样模型的非法参数在进入工具实现之前就被拒绝，而不是在工具内部炸掉。
public struct ToolInputSchema: Sendable, Equatable {
    public let parameters: [ToolParameter]

    public init(parameters: [ToolParameter] = []) {
        self.parameters = parameters
    }

    public var requiredNames: [String] {
        parameters.filter(\.isRequired).map(\.name)
    }

    /// 交给模型的 JSON Schema（`object` 形态）。
    public func jsonSchema() -> JSONValue {
        var properties: [String: JSONValue] = [:]
        for parameter in parameters {
            properties[parameter.name] = .object([
                "type": .string(parameter.type.rawValue),
                "description": .string(parameter.description),
            ])
        }
        return .object([
            "type": .string("object"),
            "properties": .object(properties),
            "required": .array(requiredNames.map { .string($0) }),
        ])
    }

    /// 校验模型给出的参数。缺必填、类型不符都抛 `ToolExecutionError.invalidArguments`。
    public func validate(_ arguments: [String: JSONValue], toolName: String) throws {
        for parameter in parameters where parameter.isRequired {
            guard let value = arguments[parameter.name], value != .null else {
                throw ToolExecutionError.invalidArguments(
                    toolName: toolName,
                    reason: "Missing required parameter '\(parameter.name)'."
                )
            }
        }
        for (name, value) in arguments {
            guard let parameter = parameters.first(where: { $0.name == name }) else {
                continue  // 未知参数交给工具自己决定是否忽略
            }
            let matches: Bool
            switch (parameter.type, value) {
            case (.string, .string), (.number, .number), (.boolean, .bool):
                matches = true
            case (.integer, .number(let number)):
                matches = number == number.rounded()
            default:
                matches = false
            }
            guard matches else {
                throw ToolExecutionError.invalidArguments(
                    toolName: toolName,
                    reason: "Parameter '\(name)' must be of type \(parameter.type.rawValue)."
                )
            }
        }
    }
}
