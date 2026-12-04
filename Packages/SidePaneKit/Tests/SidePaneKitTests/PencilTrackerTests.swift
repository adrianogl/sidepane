import Testing
@testable import SidePaneKit

struct PencilTrackerTests {
    func pencil(_ kind: InputEvent.Kind, _ flags: PencilFlags = []) -> InputEvent {
        InputEvent(kind: kind, x: 0.5, y: 0.5, timestamp: 0, pencil: PencilState(pressure: 0, tiltX: 0, tiltY: 0, rotation: 0, flags: flags))
    }

    func tracker(in state: PencilTrackerState) -> PencilTracker {
        var tracker = PencilTracker()
        switch state {
        case .outOfProximity:
            break
        case .hovering:
            _ = tracker.process(pencil(.pencilMove, .hovering))
        case .touching:
            _ = tracker.process(pencil(.pencilDown))
        }
        #expect(tracker.state == state)
        return tracker
    }

    @Test func hoverFromOutsideEntersProximity() {
        var tracker = tracker(in: .outOfProximity)
        #expect(tracker.process(pencil(.pencilMove, .hovering)) == [.enterProximity, .hover])
        #expect(tracker.state == .hovering)
    }

    @Test func downFromOutsideEntersProximity() {
        var tracker = tracker(in: .outOfProximity)
        #expect(tracker.process(pencil(.pencilDown)) == [.enterProximity, .down])
        #expect(tracker.state == .touching)
    }

    @Test func downWhileHoveringOnlyPresses() {
        var tracker = tracker(in: .hovering)
        #expect(tracker.process(pencil(.pencilDown)) == [.down])
        #expect(tracker.state == .touching)
    }

    @Test func repeatedDownDrags() {
        var tracker = tracker(in: .touching)
        #expect(tracker.process(pencil(.pencilDown)) == [.drag])
        #expect(tracker.state == .touching)
    }

    @Test func moveWhileTouchingDrags() {
        var tracker = tracker(in: .touching)
        #expect(tracker.process(pencil(.pencilMove)) == [.drag])
        #expect(tracker.state == .touching)
    }

    @Test func hoverWhileHoveringHovers() {
        var tracker = tracker(in: .hovering)
        #expect(tracker.process(pencil(.pencilMove, .hovering)) == [.hover])
        #expect(tracker.state == .hovering)
    }

    @Test func lateHoverWhileTouchingIsIgnored() {
        var tracker = tracker(in: .touching)
        #expect(tracker.process(pencil(.pencilMove, .hovering)).isEmpty)
        #expect(tracker.state == .touching)
    }

    @Test(arguments: [PencilTrackerState.outOfProximity, .hovering])
    func touchingMoveOutsideTouchIsIgnored(_ state: PencilTrackerState) {
        var tracker = tracker(in: state)
        #expect(tracker.process(pencil(.pencilMove)).isEmpty)
        #expect(tracker.state == state)
    }

    @Test func upKeepsProximity() {
        var tracker = tracker(in: .touching)
        #expect(tracker.process(pencil(.pencilUp)) == [.up])
        #expect(tracker.state == .hovering)
    }

    @Test func upLeavingProximity() {
        var tracker = tracker(in: .touching)
        #expect(tracker.process(pencil(.pencilUp, .leavesProximity)) == [.up, .leaveProximity])
        #expect(tracker.state == .outOfProximity)
    }

    @Test func hoverEndLeavesProximity() {
        var tracker = tracker(in: .hovering)
        #expect(tracker.process(pencil(.pencilUp, .leavesProximity)) == [.leaveProximity])
        #expect(tracker.state == .outOfProximity)
    }

    @Test(arguments: [InputEvent.Kind.touchDown, .touchMove, .touchUp, .scroll, .secondaryClick, .magnify, .rotate, .gestureEnd, .spaceSwipe])
    func fingerWhileTouchingIsDropped(_ kind: InputEvent.Kind) {
        var tracker = tracker(in: .touching)
        #expect(tracker.process(InputEvent(kind: kind, x: 0, y: 0, timestamp: 0)) == [.dropTouch])
        #expect(tracker.state == .touching)
    }

    @Test(arguments: [InputEvent.Kind.touchDown, .touchMove, .touchUp, .scroll, .secondaryClick, .magnify, .rotate, .gestureEnd, .spaceSwipe])
    func fingerWhileHoveringLeavesProximity(_ kind: InputEvent.Kind) {
        var tracker = tracker(in: .hovering)
        #expect(tracker.process(InputEvent(kind: kind, x: 0, y: 0, timestamp: 0)) == [.leaveProximity, .passTouch])
        #expect(tracker.state == .outOfProximity)
    }

    @Test(arguments: [InputEvent.Kind.touchDown, .touchMove, .touchUp, .scroll, .secondaryClick, .magnify, .rotate, .gestureEnd, .spaceSwipe])
    func fingerOutsideProximityPasses(_ kind: InputEvent.Kind) {
        var tracker = tracker(in: .outOfProximity)
        #expect(tracker.process(InputEvent(kind: kind, x: 0, y: 0, timestamp: 0)) == [.passTouch])
        #expect(tracker.state == .outOfProximity)
    }

    @Test func resetWhileTouchingReleasesAndLeaves() {
        var tracker = tracker(in: .touching)
        #expect(tracker.reset() == [.up, .leaveProximity])
        #expect(tracker.state == .outOfProximity)
    }

    @Test func resetWhileHoveringLeaves() {
        var tracker = tracker(in: .hovering)
        #expect(tracker.reset() == [.leaveProximity])
        #expect(tracker.state == .outOfProximity)
    }

    @Test func resetOutsideDoesNothing() {
        var tracker = tracker(in: .outOfProximity)
        #expect(tracker.reset().isEmpty)
        #expect(tracker.state == .outOfProximity)
    }

    @Test(arguments: [PencilFlags(), .leavesProximity])
    func upOutsideDoesNothing(_ flags: PencilFlags) {
        var tracker = tracker(in: .outOfProximity)
        #expect(tracker.process(pencil(.pencilUp, flags)).isEmpty)
        #expect(tracker.state == .outOfProximity)
    }
}
