import AVFoundation
import QuartzCore
import SidePaneKit
import UIKit

final class TouchInputView: UIView {
    var onInput: ((InputEvent) -> Void)?
    var videoSize = CGSize.zero

    private var classifier = TouchGestureClassifier(viewWidth: 0, viewHeight: 0)
    private var momentum = ScrollMomentum()
    private var activeTouches = Set<UITouch>()
    private var displayLink: CADisplayLink?

    private var videoRect: CGRect {
        guard videoSize.width > 0, videoSize.height > 0 else { return bounds }
        return AVMakeRect(aspectRatio: videoSize, insideRect: bounds)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
    }

    required init?(coder: NSCoder) { nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if activeTouches.isEmpty {
            momentum.stop()
            resetClassifierIfResized()
        }
        activeTouches.formUnion(touches)
        feed(.began, timestamp: timestamp(of: touches))
        startDisplayLink()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        feed(.moved, timestamp: timestamp(of: touches))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        let timestamp = timestamp(of: touches)
        feed(.ended, timestamp: timestamp)
        activeTouches.subtract(touches)
        guard activeTouches.isEmpty else { return }
        momentum.release(timestamp: timestamp)
        stopDisplayLinkIfIdle()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        feed(.cancelled, timestamp: timestamp(of: touches))
        activeTouches.subtract(touches)
        momentum.stop()
        stopDisplayLinkIfIdle()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        guard newWindow == nil else { return }
        feed(.cancelled, timestamp: uptimeNanoseconds())
        activeTouches.removeAll()
        momentum.stop()
        displayLink?.invalidate()
        displayLink = nil
    }

    private func resetClassifierIfResized() {
        let size = videoRect.size
        guard Double(size.width) != classifier.viewWidth || Double(size.height) != classifier.viewHeight else { return }
        classifier = TouchGestureClassifier(viewWidth: Double(size.width), viewHeight: Double(size.height))
    }

    private func feed(_ phase: TouchPhase, timestamp: UInt64) {
        guard !activeTouches.isEmpty else { return }
        let rect = videoRect
        let count = CGFloat(activeTouches.count)
        let sum = activeTouches.reduce(CGPoint.zero) { partial, touch in
            let location = touch.location(in: self)
            return CGPoint(x: partial.x + location.x, y: partial.y + location.y)
        }
        let sample = TouchSample(
            phase: phase,
            timestamp: timestamp,
            x: Double(sum.x / count - rect.minX),
            y: Double(sum.y / count - rect.minY),
            touchCount: activeTouches.count
        )
        send(classifier.process(sample))
    }

    private func send(_ output: GestureOutput) {
        for event in output.events {
            momentum.track(event)
            onInput?(event)
        }
    }

    private func timestamp(of touches: Set<UITouch>) -> UInt64 {
        guard let seconds = touches.map(\.timestamp).max() else { return uptimeNanoseconds() }
        return UInt64(seconds * InputConstants.nanosecondsPerSecond)
    }

    private func uptimeNanoseconds() -> UInt64 {
        UInt64(ProcessInfo.processInfo.systemUptime * InputConstants.nanosecondsPerSecond)
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(displayLinkFired))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopDisplayLinkIfIdle() {
        guard activeTouches.isEmpty, !momentum.isActive else { return }
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func displayLinkFired() {
        let now = uptimeNanoseconds()
        send(classifier.tick(timestamp: now))
        if let event = momentum.step(timestamp: now) {
            onInput?(event)
        }
        stopDisplayLinkIfIdle()
    }
}
