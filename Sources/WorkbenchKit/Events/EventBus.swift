import Foundation

/// 事件总线上允许流通的事件。
///
/// 课程要点：事件类型本身就是契约的一部分。跨插件协作不要传 `String`、
/// 不要用 NotificationCenter 的字符串名字，而是每种事件一个类型——
/// 订阅方拼错类型就编译不过。
public protocol WorkbenchEvent: Sendable {}

/// 订阅句柄：持有它才能取消订阅。
@MainActor
public final class EventSubscription {
    private weak var bus: EventBus?
    private let key: ObjectIdentifier
    public let id: UUID

    init(bus: EventBus, key: ObjectIdentifier, id: UUID) {
        self.bus = bus
        self.key = key
        self.id = id
    }

    /// 取消订阅，幂等。
    public func cancel() {
        bus?.unsubscribe(key: key, id: id)
    }
}

/// 类型化事件总线。
///
/// 课程要点：按事件类型分桶，发布方和订阅方都不需要知道彼此是谁。
/// 全部分发都在主线程同步完成，订阅回调里可以直接改界面状态；
/// 代价是回调里不要做重活。
@MainActor
public final class EventBus {
    private var handlers: [ObjectIdentifier: [UUID: @MainActor (Any) -> Void]] = [:]

    public init() {}

    /// 订阅某种事件。返回的句柄必须被保存，否则无法取消。
    @discardableResult
    public func subscribe<E: WorkbenchEvent>(
        _ type: E.Type,
        handler: @escaping @MainActor (E) -> Void
    ) -> EventSubscription {
        let key = ObjectIdentifier(E.self)
        let id = UUID()
        handlers[key, default: [:]][id] = { any in
            guard let event = any as? E else { return }
            handler(event)
        }
        return EventSubscription(bus: self, key: key, id: id)
    }

    /// 发布事件，同步调用当前全部订阅者。
    public func publish<E: WorkbenchEvent>(_ event: E) {
        guard let entries = handlers[ObjectIdentifier(E.self)] else { return }
        for handler in entries.values {
            handler(event)
        }
    }

    /// 某类事件当前的订阅数量，便于诊断与测试。
    public func subscriberCount<E: WorkbenchEvent>(for type: E.Type) -> Int {
        handlers[ObjectIdentifier(E.self)]?.count ?? 0
    }

    fileprivate func unsubscribe(key: ObjectIdentifier, id: UUID) {
        handlers[key]?.removeValue(forKey: id)
        if handlers[key]?.isEmpty == true {
            handlers.removeValue(forKey: key)
        }
    }
}
