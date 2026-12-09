import Foundation
import Testing
@testable import WorkbenchKit

private struct Ping: WorkbenchEvent {
    let value: Int
}

private struct Pong: WorkbenchEvent {}

@MainActor
struct EventBusTests {
    @Test("订阅者收到自己订阅的事件")
    func deliversToSubscriber() {
        let bus = EventBus()
        var received: [Int] = []
        bus.subscribe(Ping.self) { received.append($0.value) }

        bus.publish(Ping(value: 1))
        bus.publish(Ping(value: 2))

        #expect(received == [1, 2])
    }

    @Test("多个订阅者都会收到")
    func deliversToAllSubscribers() {
        let bus = EventBus()
        var first: [Int] = []
        var second: [Int] = []
        bus.subscribe(Ping.self) { first.append($0.value) }
        bus.subscribe(Ping.self) { second.append($0.value) }

        bus.publish(Ping(value: 7))

        #expect(first == [7])
        #expect(second == [7])
        #expect(bus.subscriberCount(for: Ping.self) == 2)
    }

    @Test("取消订阅后不再收到")
    func cancelStopsDelivery() {
        let bus = EventBus()
        var received: [Int] = []
        let subscription = bus.subscribe(Ping.self) { received.append($0.value) }

        bus.publish(Ping(value: 1))
        subscription.cancel()
        bus.publish(Ping(value: 2))

        #expect(received == [1])
        #expect(bus.subscriberCount(for: Ping.self) == 0)
    }

    @Test("取消订阅是幂等的")
    func cancelIsIdempotent() {
        let bus = EventBus()
        let subscription = bus.subscribe(Ping.self) { _ in }

        subscription.cancel()
        subscription.cancel()

        #expect(bus.subscriberCount(for: Ping.self) == 0)
    }

    @Test("事件按类型隔离：发布 Pong 不会触发 Ping 的订阅")
    func eventsAreIsolatedByType() {
        let bus = EventBus()
        var pings = 0
        var pongs = 0
        bus.subscribe(Ping.self) { _ in pings += 1 }
        bus.subscribe(Pong.self) { _ in pongs += 1 }

        bus.publish(Pong())

        #expect(pings == 0)
        #expect(pongs == 1)
    }

    @Test("没有订阅者时发布是安全的")
    func publishingWithoutSubscribersIsSafe() {
        let bus = EventBus()
        bus.publish(Ping(value: 1))
        #expect(bus.subscriberCount(for: Ping.self) == 0)
    }
}
