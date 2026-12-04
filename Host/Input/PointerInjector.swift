import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import SidePaneKit

final class PointerInjector {
    private var displayID: CGDirectDisplayID?
    private let source = CGEventSource(stateID: .hidSystemState)
    private var scroll = ScrollAccumulator()
    private var clicks = ClickCounter()
    private var clickState: Int64 = 1
    private var buttonDownAt: CGPoint?
    private var isTrusted = false
    private var didPrompt = false
    private var lastTrustCheck: UInt64 = 0
    private var didLogUntrusted = false
    private var didLogNoDisplay = false
    private let gestures: GestureInjector
    private let spaces = SpaceShortcutInjector()

    init(queue: DispatchQueue) {
        gestures = GestureInjector(queue: queue)
    }

    func setDisplay(_ displayID: CGDirectDisplayID?) {
        releaseButton()
        endGestures()
        self.displayID = displayID
        didLogNoDisplay = false
        NSLog("SidePane: input display %@", displayID.map { String($0) } ?? "none")
    }

    func inject(_ event: InputEvent) {
        guard event.x.isFinite, event.y.isFinite, event.deltaX.isFinite, event.deltaY.isFinite else { return }
        #if DEBUG
        if event.kind != .touchMove {
            NSLog("SidePane: input kind=%d x=%.3f y=%.3f dx=%.1f dy=%.1f", event.kind.rawValue, event.x, event.y, event.deltaX, event.deltaY)
        }
        #endif
        guard let displayID else {
            if !didLogNoDisplay {
                didLogNoDisplay = true
                NSLog("SidePane: input ignored, no virtual display to map it to")
            }
            return
        }
        guard hasAccessibility() else { return }
        let point = location(of: event, on: displayID)
        switch event.kind {
        case .touchDown:
            let interval = UInt64(NSEvent.doubleClickInterval * InputConstants.nanosecondsPerSecond)
            clickState = Int64(clicks.register(x: point.x, y: point.y, timestamp: event.timestamp, interval: interval))
            buttonDownAt = point
            post(.leftMouseDown, at: point, button: .left)
        case .touchMove:
            post(buttonDownAt == nil ? .mouseMoved : .leftMouseDragged, at: point, button: .left)
            if buttonDownAt != nil { buttonDownAt = point }
        case .touchUp:
            buttonDownAt = nil
            post(.leftMouseUp, at: point, button: .left)
        case .secondaryClick:
            releaseButton()
            clicks.reset()
            clickState = 1
            post(.rightMouseDown, at: point, button: .right)
            post(.rightMouseUp, at: point, button: .right)
        case .scroll:
            postScroll(deltaX: event.deltaX, deltaY: event.deltaY)
        case .magnify:
            gestures.magnify(event.deltaX, at: point)
        case .rotate:
            gestures.rotate(event.deltaX, at: point)
        case .gestureEnd:
            gestures.endAll()
        case .spaceSwipe:
            spaces.swipe(deltaX: event.deltaX, deltaY: event.deltaY, at: point)
        }
    }

    func endGestures() {
        gestures.endAll()
    }

    func releaseButton() {
        guard let point = buttonDownAt else { return }
        buttonDownAt = nil
        post(.leftMouseUp, at: point, button: .left)
    }

    private func location(of event: InputEvent, on displayID: CGDirectDisplayID) -> CGPoint {
        let bounds = CGDisplayBounds(displayID)
        let mapping = InputMapping(frame: DisplayFrame(
            x: bounds.origin.x,
            y: bounds.origin.y,
            width: bounds.width,
            height: bounds.height
        ))
        let mapped = mapping.point(for: event)
        return CGPoint(
            x: min(mapped.x, bounds.maxX - InputConstants.edgeInsetPoints),
            y: min(mapped.y, bounds.maxY - InputConstants.edgeInsetPoints)
        )
    }

    private func post(_ type: CGEventType, at point: CGPoint, button: CGMouseButton) {
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: button) else { return }
        event.setIntegerValueField(.mouseEventClickState, value: clickState)
        event.post(tap: .cghidEventTap)
    }

    private func postScroll(deltaX: Float, deltaY: Float) {
        let wheel = scroll.consume(deltaX: deltaX, deltaY: deltaY)
        guard wheel.x != 0 || wheel.y != 0 else { return }
        guard let event = CGEvent(
            scrollWheelEvent2Source: source,
            units: .pixel,
            wheelCount: InputConstants.scrollWheelCount,
            wheel1: wheel.y,
            wheel2: wheel.x,
            wheel3: 0
        ) else { return }
        event.post(tap: .cghidEventTap)
    }

    private func hasAccessibility() -> Bool {
        guard !isTrusted else { return true }
        let now = DispatchTime.now().uptimeNanoseconds
        guard !didPrompt || now &- lastTrustCheck >= InputConstants.accessibilityRecheckNanoseconds else { return false }
        lastTrustCheck = now
        if didPrompt {
            isTrusted = AXIsProcessTrusted()
        } else {
            didPrompt = true
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            isTrusted = AXIsProcessTrustedWithOptions(options)
        }
        if isTrusted {
            NSLog("SidePane: accessibility granted, injecting input")
        } else if !didLogUntrusted {
            didLogUntrusted = true
            NSLog("SidePane: accessibility not granted, dropping input")
        }
        return isTrusted
    }
}
