import ApplicationServices
import CoreGraphics
import Foundation

final class TabletProbe {
    private let tablet = TabletInjector()
    private var timer: DispatchSourceTimer?
    private var step = 0
    private var bounds = CGRect.zero

    private var stepCount: Int {
        Int(TabletConstants.probeDurationSeconds * TabletConstants.probeSamplesPerSecond)
    }

    func start() {
        NSLog("SidePane: tablet probe starts in %.0f s, accessibility=%d", TabletConstants.probeDelaySeconds, AXIsProcessTrusted() ? 1 : 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + TabletConstants.probeDelaySeconds) { [self] in begin() }
    }

    private func begin() {
        bounds = CGDisplayBounds(CGMainDisplayID())
        let start = point(at: 0)
        tablet.enterProximity(at: start)
        tablet.post(.mouseMoved, at: start, pressure: 0, tiltX: 0, tiltY: 0, rotation: 0, isTouching: false)
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.setEventHandler { [weak self] in self?.advance() }
        timer.schedule(deadline: .now(), repeating: 1 / TabletConstants.probeSamplesPerSecond, leeway: .milliseconds(1))
        self.timer = timer
        timer.resume()
    }

    private func advance() {
        let progress = Double(step) / Double(stepCount)
        let location = point(at: progress)
        let angle = 2 * Double.pi * progress
        let tiltX = TabletConstants.probeTiltMagnitude * cos(angle)
        let tiltY = TabletConstants.probeTiltMagnitude * sin(angle)
        let rotation = TabletConstants.degreesPerTurn * progress
        let type: CGEventType
        switch step {
        case 0: type = .leftMouseDown
        case stepCount: type = .leftMouseUp
        default: type = .leftMouseDragged
        }
        let isTouching = type != .leftMouseUp
        let pressure = isTouching ? sin(Double.pi * progress) : 0
        tablet.post(type, at: location, pressure: pressure, tiltX: tiltX, tiltY: tiltY, rotation: rotation, isTouching: isTouching)
        step += 1
        guard step > stepCount else { return }
        timer?.cancel()
        timer = nil
        tablet.leaveProximity()
        NSLog("SidePane: tablet probe finished after %d samples", stepCount + 1)
        DispatchQueue.main.asyncAfter(deadline: .now() + TabletConstants.probeExitDelaySeconds) { exit(0) }
    }

    private func point(at progress: Double) -> CGPoint {
        let width = bounds.width * TabletConstants.probeWidthFraction
        let height = bounds.height * TabletConstants.probeHeightFraction
        let top = bounds.midY - height / 2
        return CGPoint(
            x: bounds.midX - width / 2 * sin(2 * Double.pi * progress),
            y: top + height * progress
        )
    }
}
