import SidePaneKit
import UIKit

struct PencilInput {
    private var throttle = PencilThrottle()
    private var isTouching = false
    private var isHovering = false
    private var hasHover = false
    private(set) var lastLocation: (x: Float, y: Float)?

    mutating func began(_ touch: UITouch, in view: UIView, videoRect: CGRect) -> [InputEvent] {
        isTouching = true
        isHovering = false
        return emit([sample(.pencilDown, of: touch, in: view, videoRect: videoRect, flags: [])])
    }

    mutating func moved(_ touch: UITouch, with event: UIEvent?, in view: UIView, videoRect: CGRect) -> [InputEvent] {
        guard isTouching else { return [] }
        return emit(coalescedMoves(of: touch, with: event, in: view, videoRect: videoRect))
    }

    mutating func ended(_ touch: UITouch, with event: UIEvent?, in view: UIView, videoRect: CGRect) -> [InputEvent] {
        guard isTouching else { return [] }
        isTouching = false
        isHovering = hasHover
        let moves = coalescedMoves(of: touch, with: event, in: view, videoRect: videoRect)
        let up = sample(.pencilUp, of: touch, in: view, videoRect: videoRect, flags: hasHover ? [] : [.leavesProximity])
        return emit(moves + [up])
    }

    mutating func cancelled(_ touch: UITouch, in view: UIView, videoRect: CGRect) -> [InputEvent] {
        guard isTouching else { return [] }
        isTouching = false
        isHovering = false
        return emit([sample(.pencilUp, of: touch, in: view, videoRect: videoRect, flags: [.leavesProximity])])
    }

    mutating func hovered(_ recognizer: UIHoverGestureRecognizer, in view: UIView, videoRect: CGRect, timestamp: UInt64) -> [InputEvent] {
        guard !isTouching else { return [] }
        let point = Self.normalized(recognizer.location(in: view), in: videoRect)
        switch recognizer.state {
        case .began, .changed:
            hasHover = true
            isHovering = true
            let tilt = PencilConversion.tilt(altitude: Double(recognizer.altitudeAngle), azimuth: Double(recognizer.azimuthAngle(in: view)))
            let state = PencilState(
                pressure: 0,
                tiltX: tilt.x,
                tiltY: tilt.y,
                rotation: PencilConversion.rotation(radians: Double(recognizer.rollAngle)),
                flags: [.hovering]
            )
            return emit([InputEvent(kind: .pencilMove, x: point.x, y: point.y, timestamp: timestamp, pencil: state)])
        case .ended, .cancelled:
            guard isHovering else { return [] }
            isHovering = false
            return emit([Self.leavingProximity(at: point, timestamp: timestamp)])
        default:
            return []
        }
    }

    mutating func leave(timestamp: UInt64) -> [InputEvent] {
        guard isTouching || isHovering, let lastLocation else { return [] }
        isTouching = false
        isHovering = false
        return emit([Self.leavingProximity(at: lastLocation, timestamp: timestamp)])
    }

    private mutating func emit(_ events: [InputEvent]) -> [InputEvent] {
        let allowed = events.filter { throttle.allows($0) }
        if let last = allowed.last {
            lastLocation = (last.x, last.y)
        }
        return allowed
    }

    private func coalescedMoves(of touch: UITouch, with event: UIEvent?, in view: UIView, videoRect: CGRect) -> [InputEvent] {
        let samples = event?.coalescedTouches(for: touch) ?? [touch]
        return samples.map { sample(.pencilMove, of: $0, in: view, videoRect: videoRect, flags: []) }
    }

    private func sample(_ kind: InputEvent.Kind, of touch: UITouch, in view: UIView, videoRect: CGRect, flags: PencilFlags) -> InputEvent {
        let point = Self.normalized(touch.preciseLocation(in: view), in: videoRect)
        let tilt = PencilConversion.tilt(altitude: Double(touch.altitudeAngle), azimuth: Double(touch.azimuthAngle(in: view)))
        let state = PencilState(
            pressure: PencilConversion.pressure(
                force: Double(touch.force),
                maximumForce: Double(touch.maximumPossibleForce),
                isTouching: kind != .pencilUp
            ),
            tiltX: tilt.x,
            tiltY: tilt.y,
            rotation: PencilConversion.rotation(radians: Double(touch.rollAngle)),
            flags: flags
        )
        return InputEvent(
            kind: kind,
            x: point.x,
            y: point.y,
            timestamp: UInt64(touch.timestamp * InputConstants.nanosecondsPerSecond),
            pencil: state
        )
    }

    private static func leavingProximity(at point: (x: Float, y: Float), timestamp: UInt64) -> InputEvent {
        InputEvent(
            kind: .pencilUp,
            x: point.x,
            y: point.y,
            timestamp: timestamp,
            pencil: PencilState(pressure: 0, tiltX: 0, tiltY: 0, rotation: 0, flags: [.leavesProximity])
        )
    }

    private static func normalized(_ location: CGPoint, in rect: CGRect) -> (x: Float, y: Float) {
        let mapping = InputMapping(frame: DisplayFrame(
            x: Double(rect.minX),
            y: Double(rect.minY),
            width: Double(rect.width),
            height: Double(rect.height)
        ))
        return mapping.normalized(pointX: Double(location.x), pointY: Double(location.y))
    }
}
