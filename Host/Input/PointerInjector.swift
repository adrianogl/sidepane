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
    private let tablet = TabletInjector()
    private var pencil = PencilTracker()
    #if DEBUG
    private var pencilSampleCount = 0
    private var pencilSampleWindowStart: UInt64 = 0
    #endif

    var modifierFlags: () -> CGEventFlags = { [] } {
        didSet { tablet.modifierFlags = modifierFlags }
    }

    init(queue: DispatchQueue) {
        gestures = GestureInjector(queue: queue)
    }

    func setDisplay(_ displayID: CGDirectDisplayID?) {
        releaseAll()
        endGestures()
        self.displayID = displayID
        didLogNoDisplay = false
        NSLog("SidePane: input display %@", displayID.map { String($0) } ?? "none")
    }

    func inject(_ event: InputEvent, confinement: PointerConfinement = .virtualDisplay) {
        guard event.x.isFinite, event.y.isFinite, event.deltaX.isFinite, event.deltaY.isFinite else { return }
        if confinement == .allDisplays {
            guard event.kind.isRelativePointer || event.kind == .scroll, hasAccessibility() else { return }
            injectRelative(event, within: Self.allDisplaysBounds())
            return
        }
        #if DEBUG
        if event.kind != .touchMove, event.kind != .pencilMove {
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
        if event.kind.isRelativePointer {
            injectRelative(event, within: CGDisplayBounds(displayID))
            return
        }
        let point = location(of: event, on: displayID)
        for action in pencil.process(event) {
            switch action {
            case .passTouch:
                injectTouch(event, at: point)
            case .dropTouch:
                return
            default:
                apply(action, pencil: event.pencil, at: point, timestamp: event.timestamp)
            }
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

    func releaseAll() {
        releaseButton()
        for action in pencil.reset() {
            apply(action, pencil: .idle, at: tablet.lastPoint, timestamp: 0)
        }
    }

    private func injectTouch(_ event: InputEvent, at point: CGPoint) {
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
        case .pencilDown, .pencilMove, .pencilUp, .pointerMove, .pointerDown, .pointerUp, .pointerSecondaryClick:
            break
        }
    }

    private func injectRelative(_ event: InputEvent, within bounds: CGRect) {
        guard !bounds.isEmpty else { return }
        let current = clamped(CGEvent(source: nil)?.location ?? CGPoint(x: bounds.midX, y: bounds.midY), to: bounds)
        switch event.kind {
        case .pointerMove:
            let point = clamped(CGPoint(x: current.x + CGFloat(event.deltaX), y: current.y + CGFloat(event.deltaY)), to: bounds)
            post(buttonDownAt == nil ? .mouseMoved : .leftMouseDragged, at: point, button: .left)
            if buttonDownAt != nil { buttonDownAt = point }
        case .pointerDown:
            let interval = UInt64(NSEvent.doubleClickInterval * InputConstants.nanosecondsPerSecond)
            clickState = Int64(clicks.register(x: current.x, y: current.y, timestamp: event.timestamp, interval: interval))
            buttonDownAt = current
            post(.leftMouseDown, at: current, button: .left)
        case .pointerUp:
            buttonDownAt = nil
            post(.leftMouseUp, at: current, button: .left)
        case .pointerSecondaryClick:
            releaseButton()
            clicks.reset()
            clickState = 1
            post(.rightMouseDown, at: current, button: .right)
            post(.rightMouseUp, at: current, button: .right)
        case .scroll:
            postScroll(deltaX: event.deltaX, deltaY: event.deltaY)
        default:
            break
        }
    }

    private func clamped(_ point: CGPoint, to bounds: CGRect) -> CGPoint {
        CGPoint(
            x: min(max(point.x, bounds.minX), bounds.maxX - InputConstants.edgeInsetPoints),
            y: min(max(point.y, bounds.minY), bounds.maxY - InputConstants.edgeInsetPoints)
        )
    }

    private static func allDisplaysBounds() -> CGRect {
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return .null }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetActiveDisplayList(count, &displays, &count) == .success else { return .null }
        return displays.prefix(Int(count)).map(CGDisplayBounds).reduce(CGRect.null) { $0.union($1) }
    }

    private func apply(_ action: PencilAction, pencil state: PencilState, at point: CGPoint, timestamp: UInt64) {
        switch action {
        case .enterProximity:
            tablet.enterProximity(at: point)
        case .leaveProximity:
            tablet.leaveProximity()
        case .down:
            releaseButton()
            let interval = UInt64(NSEvent.doubleClickInterval * InputConstants.nanosecondsPerSecond)
            clickState = Int64(clicks.register(x: point.x, y: point.y, timestamp: timestamp, interval: interval))
            postPencil(.leftMouseDown, state, at: point, isTouching: true)
        case .drag:
            postPencil(.leftMouseDragged, state, at: point, isTouching: true)
            countPencilSample()
        case .hover:
            postPencil(.mouseMoved, state, at: point, isTouching: false)
        case .up:
            postPencil(.leftMouseUp, state, at: point, isTouching: false)
        case .dropTouch, .passTouch:
            break
        }
    }

    private func postPencil(_ type: CGEventType, _ state: PencilState, at point: CGPoint, isTouching: Bool) {
        tablet.post(
            type,
            at: point,
            pressure: isTouching ? PencilConversion.pressure(state.pressure) : 0,
            tiltX: PencilConversion.tilt(state.tiltX),
            tiltY: PencilConversion.tilt(state.tiltY),
            rotation: PencilConversion.rotationDegrees(state.rotation),
            isTouching: isTouching,
            clickState: clickState
        )
    }

    private func countPencilSample() {
        #if DEBUG
        let now = DispatchTime.now().uptimeNanoseconds
        pencilSampleCount += 1
        let elapsed = now &- pencilSampleWindowStart
        guard elapsed >= InputConstants.pencilSampleLogIntervalNanoseconds else { return }
        if pencilSampleWindowStart != 0, elapsed < 2 * InputConstants.pencilSampleLogIntervalNanoseconds {
            NSLog("SidePane: pencil samples/s=%.0f", Double(pencilSampleCount) / (Double(elapsed) / InputConstants.nanosecondsPerSecond))
        }
        pencilSampleCount = 0
        pencilSampleWindowStart = now
        #endif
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
        event.flags = modifierFlags()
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
        event.flags = modifierFlags()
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
