import CoreGraphics
import Foundation

final class GestureInjector {
    private let queue: DispatchQueue
    private let source = CGEventSource(stateID: .hidSystemState)
    private var openTypes: [GestureHIDType] = []
    private var lastPoint = CGPoint.zero
    private var idleTimer: DispatchSourceTimer?

    init(queue: DispatchQueue) {
        self.queue = queue
    }

    func magnify(_ magnification: Float, at point: CGPoint) {
        guard abs(magnification) <= InputConstants.maxMagnification else { return }
        update(.zoom, value: Double(magnification), at: point)
    }

    func rotate(_ degrees: Float, at point: CGPoint) {
        guard abs(degrees) <= InputConstants.maxRotationDegrees else { return }
        update(.rotation, value: Double(degrees), at: point)
    }

    func endAll() {
        idleTimer?.cancel()
        idleTimer = nil
        guard !openTypes.isEmpty else { return }
        #if DEBUG
        NSLog("SidePane: gesture ended open=%d", openTypes.count)
        #endif
        for type in openTypes {
            post(type, phase: .ended, value: 0, at: lastPoint)
        }
        openTypes.removeAll()
    }

    private func update(_ type: GestureHIDType, value: Double, at point: CGPoint) {
        if !openTypes.contains(type) {
            if openTypes.isEmpty {
                CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left)?
                    .post(tap: .cghidEventTap)
            }
            openTypes.append(type)
            post(type, phase: .began, value: 0, at: point)
        }
        lastPoint = point
        post(type, phase: .changed, value: value, at: point)
        restartIdleTimer()
    }

    private func restartIdleTimer() {
        if idleTimer == nil {
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.setEventHandler { [weak self] in self?.endAll() }
            timer.schedule(deadline: .now() + InputConstants.gestureIdleTimeout)
            timer.resume()
            idleTimer = timer
        } else {
            idleTimer?.schedule(deadline: .now() + InputConstants.gestureIdleTimeout)
        }
    }

    private func post(_ type: GestureHIDType, phase: GesturePhase, value: Double, at point: CGPoint) {
        guard let event = CGEvent(source: source) else { return }
        event.setIntegerValueField(GestureEventField.eventType, value: InputConstants.gestureEventType)
        event.setIntegerValueField(GestureEventField.hidType, value: type.rawValue)
        event.setIntegerValueField(GestureEventField.phase, value: phase.rawValue)
        event.setDoubleValueField(type == .zoom ? GestureEventField.zoomValue : GestureEventField.rotationValue, value: value)
        event.location = point
        event.post(tap: .cghidEventTap)
    }
}
