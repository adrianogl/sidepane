import Testing
@testable import SidePaneKit

struct InputMappingTests {
    let mapping = InputMapping(frame: DisplayFrame(x: -1366, y: 0, width: 1366, height: 1024))

    @Test func cornersAndCenter() {
        #expect(mapping.point(x: 0, y: 0) == (-1366, 0))
        #expect(mapping.point(x: 1, y: 1) == (0, 1024))
        #expect(mapping.point(x: 0.5, y: 0.5) == (-683, 512))
    }

    @Test func clampsOutOfRange() {
        #expect(mapping.point(x: -3, y: 9) == (-1366, 1024))
        let n = mapping.normalized(pointX: 500, pointY: -20)
        #expect(n.x == 1 && n.y == 0)
    }

    @Test func roundTripWithinHalfPoint() {
        var px = -1366.0
        while px <= 0 {
            var py = 0.0
            while py <= 1024 {
                let n = mapping.normalized(pointX: px, pointY: py)
                let back = mapping.point(x: n.x, y: n.y)
                #expect(abs(back.x - px) < 0.5)
                #expect(abs(back.y - py) < 0.5)
                py += 37
            }
            px += 41
        }
    }

    @Test func pointForEvent() {
        let event = InputEvent(kind: .touchDown, x: 0.25, y: 0.5, timestamp: 0)
        #expect(mapping.point(for: event) == (-1366 + 341.5, 512))
    }
}
