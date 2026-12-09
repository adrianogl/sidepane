import CoreGraphics
import Foundation
import SidePaneKit

final class ScrollEmitter {
    private let queue = DispatchQueue(label: InputConstants.scrollQueueLabel, qos: .userInteractive)
    private let source = CGEventSource(stateID: .hidSystemState)
    private var pacer = ScrollPacer()
    private var flags: CGEventFlags = []
    private var timer: DispatchSourceTimer?
    private var lastTick: UInt64 = 0

    deinit {
        timer?.cancel()
    }

    func add(deltaX: Float, deltaY: Float, flags: CGEventFlags) {
        queue.async { [self] in
            pacer.add(deltaX: deltaX, deltaY: deltaY)
            self.flags = flags
            startIfNeeded()
        }
    }

    private func startIfNeeded() {
        guard timer == nil, !pacer.isIdle else { return }
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.schedule(deadline: .now(), repeating: .nanoseconds(Int(InputConstants.scrollTickNanoseconds)), leeway: .nanoseconds(0))
        lastTick = DispatchTime.now().uptimeNanoseconds &- InputConstants.scrollTickNanoseconds
        self.timer = timer
        timer.resume()
    }

    private func tick() {
        let now = DispatchTime.now().uptimeNanoseconds
        let wheel = pacer.tick(elapsedNanoseconds: now &- lastTick)
        lastTick = now
        if wheel.x != 0 || wheel.y != 0 {
            post(wheel)
        }
        guard pacer.isIdle else { return }
        timer?.cancel()
        timer = nil
    }

    private func post(_ wheel: (x: Int32, y: Int32)) {
        guard let event = CGEvent(
            scrollWheelEvent2Source: source,
            units: .pixel,
            wheelCount: InputConstants.scrollWheelCount,
            wheel1: wheel.y,
            wheel2: wheel.x,
            wheel3: 0
        ) else { return }
        event.flags = flags
        event.post(tap: .cghidEventTap)
    }
}
