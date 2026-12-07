import Foundation
import Testing
@testable import TranscribeKit

@Suite struct ConcurrencyLimiterTests {
    /// How many pieces of work are inside the limiter, and the most there ever were.
    actor Gauge {
        var now = 0, most = 0, ran = 0
        func enter() { now += 1; ran += 1; most = max(most, now) }
        func leave() { now -= 1 }
    }

    @Test func runsEverythingWithinTheLimit() async {
        let limiter = ConcurrencyLimiter(limit: 4)
        let gauge = Gauge()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<40 {
                group.addTask {
                    _ = await limiter.run {
                        await gauge.enter()
                        try? await Task.sleep(for: .milliseconds(5))
                        await gauge.leave()
                    }
                }
            }
        }
        #expect(await gauge.ran == 40)
        #expect(await gauge.most <= 4)
    }

    @Test func cancelledWaitersNeverRunAndDontHoldASlot() async {
        let limiter = ConcurrencyLimiter(limit: 1)
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let (started, didStart) = AsyncStream.makeStream(of: Void.self)
        let first = Task { await limiter.run { didStart.finish(); for await _ in gate {} } != nil }
        for await _ in started {}
        let waiter = Task { await limiter.run { true } }
        waiter.cancel()
        #expect(await waiter.value == nil)
        open.finish()
        #expect(await first.value)
        #expect(await limiter.run { 7 } == 7)
    }
}
