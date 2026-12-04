import CoreGraphics
import Foundation

final class SpaceShortcutInjector {
    private let source = CGEventSource(stateID: .privateState)
    private var lastSwipeAt: UInt64?

    func swipe(deltaX: Float, deltaY: Float, at point: CGPoint) {
        guard let keyCode = Self.keyCode(deltaX: deltaX, deltaY: deltaY) else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        if let lastSwipeAt, now &- lastSwipeAt < InputConstants.spaceSwipeMinIntervalNanoseconds { return }
        lastSwipeAt = now
        CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)?
            .post(tap: .cghidEventTap)
        postFlags(.maskControl)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isDown) else { continue }
            event.flags = [.maskControl, .maskNumericPad, .maskSecondaryFn]
            event.post(tap: .cghidEventTap)
        }
        postFlags([])
    }

    private func postFlags(_ flags: CGEventFlags) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: InputConstants.controlKeyCode, keyDown: !flags.isEmpty) else { return }
        event.type = .flagsChanged
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }

    private static func keyCode(deltaX: Float, deltaY: Float) -> CGKeyCode? {
        switch (deltaX, deltaY) {
        case (-1, 0): InputConstants.rightArrowKeyCode
        case (1, 0): InputConstants.leftArrowKeyCode
        case (0, -1): InputConstants.upArrowKeyCode
        case (0, 1): InputConstants.downArrowKeyCode
        default: nil
        }
    }
}
