import Testing
@testable import SidePaneKit

struct PencilThrottleTests {
    let millisecond: UInt64 = 1_000_000

    func passes(_ events: [(InputEvent.Kind, UInt64)]) -> [Bool] {
        var throttle = PencilThrottle()
        return events.map { throttle.allows(InputEvent(kind: $0.0, x: 0.5, y: 0.5, timestamp: $0.1)) }
    }

    @Test func movesCloserThanThreeMillisecondsAreDropped() {
        let result = passes([
            (.pencilDown, 0),
            (.pencilMove, 2 * millisecond),
            (.pencilMove, 3 * millisecond),
            (.pencilMove, 5 * millisecond),
            (.pencilMove, 7 * millisecond),
        ])
        #expect(result == [true, false, true, false, true])
    }

    @Test func downAndUpAlwaysPass() {
        let result = passes([(.pencilMove, 0), (.pencilDown, 1), (.pencilUp, 2), (.pencilDown, 3)])
        #expect(result == [true, true, true, true])
    }

    @Test func firstMoveAfterUpPasses() {
        let result = passes([(.pencilMove, 0), (.pencilUp, 1), (.pencilMove, 2)])
        #expect(result == [true, true, true])
    }

    @Test func samplesAt240HertzMostlyPass() {
        let interval = 1_000_000_000 / 240 as UInt64
        let result = passes((0..<240).map { (.pencilMove, UInt64($0) * interval) })
        #expect(result.allSatisfy { $0 })
    }

    @Test func samplesAt1000HertzPassEveryThird() {
        let result = passes((0..<9).map { (.pencilMove, UInt64($0) * millisecond) })
        #expect(result == [true, false, false, true, false, false, true, false, false])
    }

    @Test func timestampGoingBackwardsPasses() {
        let result = passes([(.pencilMove, 10 * millisecond), (.pencilMove, 9 * millisecond)])
        #expect(result == [true, true])
    }
}
