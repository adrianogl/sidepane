import CoreGraphics
import Foundation

final class TabletInjector {
    private let source = CGEventSource(stateID: .hidSystemState)
    private(set) var lastPoint = CGPoint.zero
    var modifierFlags: () -> CGEventFlags = { [] }

    func enterProximity(at point: CGPoint) {
        lastPoint = point
        postProximity(entering: true)
    }

    func leaveProximity() {
        postProximity(entering: false)
    }

    func post(
        _ type: CGEventType,
        at point: CGPoint,
        pressure: Double,
        tiltX: Double,
        tiltY: Double,
        rotation: Double,
        isTouching: Bool,
        clickState: Int64 = 1
    ) {
        lastPoint = point
        guard let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left) else { return }
        event.setIntegerValueField(.mouseEventClickState, value: clickState)
        event.setIntegerValueField(.mouseEventSubtype, value: Int64(CGEventMouseSubtype.tabletPoint.rawValue))
        event.setDoubleValueField(.mouseEventPressure, value: pressure)
        event.setIntegerValueField(.tabletEventPointX, value: Int64(point.x.rounded()))
        event.setIntegerValueField(.tabletEventPointY, value: Int64(point.y.rounded()))
        event.setIntegerValueField(.tabletEventDeviceID, value: TabletConstants.deviceID)
        event.setIntegerValueField(.tabletEventPointButtons, value: isTouching ? TabletConstants.tipButtonMask : 0)
        event.setDoubleValueField(.tabletEventPointPressure, value: pressure)
        event.setDoubleValueField(.tabletEventTiltX, value: tiltX)
        event.setDoubleValueField(.tabletEventTiltY, value: tiltY)
        event.setDoubleValueField(.tabletEventRotation, value: rotation)
        event.flags = modifierFlags()
        event.post(tap: .cghidEventTap)
    }

    private func postProximity(entering: Bool) {
        guard let event = CGEvent(source: source) else { return }
        event.type = .tabletProximity
        event.location = lastPoint
        event.setIntegerValueField(.tabletProximityEventVendorID, value: TabletConstants.vendorID)
        event.setIntegerValueField(.tabletProximityEventTabletID, value: TabletConstants.tabletID)
        event.setIntegerValueField(.tabletProximityEventPointerID, value: TabletConstants.pointerID)
        event.setIntegerValueField(.tabletProximityEventDeviceID, value: TabletConstants.deviceID)
        event.setIntegerValueField(.tabletProximityEventSystemTabletID, value: TabletConstants.systemTabletID)
        event.setIntegerValueField(.tabletProximityEventVendorPointerType, value: TabletConstants.vendorPointerType)
        event.setIntegerValueField(.tabletProximityEventVendorPointerSerialNumber, value: TabletConstants.vendorPointerSerialNumber)
        event.setIntegerValueField(.tabletProximityEventVendorUniqueID, value: TabletConstants.vendorUniqueID)
        event.setIntegerValueField(.tabletProximityEventCapabilityMask, value: TabletConstants.capabilityMask)
        event.setIntegerValueField(.tabletProximityEventPointerType, value: TabletConstants.penPointerType)
        event.setIntegerValueField(.tabletProximityEventEnterProximity, value: entering ? 1 : 0)
        event.post(tap: .cghidEventTap)
    }
}
