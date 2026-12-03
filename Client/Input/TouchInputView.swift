import AVFoundation
import QuartzCore
import SidePaneKit
import UIKit

final class TouchInputView: UIView, UIPointerInteractionDelegate {
    var onInput: ((InputEvent) -> Void)?
    var onKey: ((UInt16, Bool) -> Void)?
    var videoSize = CGSize.zero
    var swapsCommandAndOption = false {
        didSet {
            guard swapsCommandAndOption != oldValue else { return }
            releaseAllKeys()
            remapper.swapsCommandAndOption = swapsCommandAndOption
        }
    }

    private var classifier = TouchGestureClassifier(viewWidth: 0, viewHeight: 0)
    private var momentum = ScrollMomentum()
    private var activeTouches = Set<UITouch>()
    private var pointerTouches = Set<UITouch>()
    private var secondaryPointerTouches = Set<UITouch>()
    private var pressedKeys = Set<UInt16>()
    private var remapper = KeyRemapper()
    private var lastScrollTranslation = CGPoint.zero
    private var displayLink: CADisplayLink?

    private var videoRect: CGRect {
        guard videoSize.width > 0, videoSize.height > 0 else { return bounds }
        return AVMakeRect(aspectRatio: videoSize, insideRect: bounds)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        addInteraction(UIPointerInteraction(delegate: self))
        addGestureRecognizer(UIHoverGestureRecognizer(target: self, action: #selector(hovered(_:))))
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(scrolled(_:)))
        scroll.allowedScrollTypesMask = .all
        scroll.allowedTouchTypes = []
        addGestureRecognizer(scroll)
    }

    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        becomeFirstResponder()
    }

    func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
        .hidden()
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let unhandled = presses.filter { press in
            guard let usage = Self.usage(of: press) else { return true }
            if pressedKeys.insert(usage).inserted {
                send(usage: usage, isDown: true)
            }
            return false
        }
        if !unhandled.isEmpty {
            super.pressesBegan(unhandled, with: event)
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        releaseKeys(presses, with: event)
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        releaseKeys(presses, with: event)
    }

    required init?(coder: NSCoder) { nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let pointer = touches.filter { $0.type == .indirectPointer }
        if !pointer.isEmpty {
            momentum.stop()
            beginPointer(pointer, isSecondary: event?.buttonMask.contains(.secondary) ?? false)
        }
        let touches = touches.subtracting(pointer)
        guard !touches.isEmpty else { return }
        if activeTouches.isEmpty {
            momentum.stop()
            resetClassifierIfResized()
        }
        activeTouches.formUnion(touches)
        feed(.began, timestamp: timestamp(of: touches))
        startDisplayLink()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        movePointer(touches.intersection(pointerTouches))
        let touches = touches.filter { $0.type != .indirectPointer }
        guard !touches.isEmpty else { return }
        feed(.moved, timestamp: timestamp(of: touches))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endPointer(touches)
        let touches = touches.filter { $0.type != .indirectPointer }
        guard !touches.isEmpty else { return }
        let timestamp = timestamp(of: touches)
        feed(.ended, timestamp: timestamp)
        activeTouches.subtract(touches)
        guard activeTouches.isEmpty else { return }
        momentum.release(timestamp: timestamp)
        stopDisplayLinkIfIdle()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endPointer(touches)
        let touches = touches.filter { $0.type != .indirectPointer }
        guard !touches.isEmpty else { return }
        feed(.cancelled, timestamp: timestamp(of: touches))
        activeTouches.subtract(touches)
        momentum.stop()
        stopDisplayLinkIfIdle()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        guard newWindow == nil else { return }
        feed(.cancelled, timestamp: uptimeNanoseconds())
        endPointer(pointerTouches.union(secondaryPointerTouches))
        releaseAllKeys()
        activeTouches.removeAll()
        momentum.stop()
        displayLink?.invalidate()
        displayLink = nil
    }

    private func releaseKeys(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let unhandled = presses.filter { press in
            guard let usage = Self.usage(of: press) else { return true }
            if pressedKeys.remove(usage) != nil {
                send(usage: usage, isDown: false)
            }
            return false
        }
        if !unhandled.isEmpty {
            super.pressesEnded(unhandled, with: event)
        }
    }

    private func releaseAllKeys() {
        for usage in pressedKeys {
            send(usage: usage, isDown: false)
        }
        pressedKeys.removeAll()
        remapper.reset()
    }

    private func send(usage: UInt16, isDown: Bool) {
        for stroke in remapper.translate(usage: usage, isDown: isDown) {
            onKey?(stroke.usage, stroke.isDown)
        }
    }

    private static func usage(of press: UIPress) -> UInt16? {
        guard let key = press.key, let usage = UInt16(exactly: key.keyCode.rawValue) else { return nil }
        return usage
    }

    private func beginPointer(_ touches: Set<UITouch>, isSecondary: Bool) {
        guard let touch = touches.first else { return }
        let point = normalized(touch.location(in: self))
        if isSecondary {
            secondaryPointerTouches.formUnion(touches)
            onInput?(InputEvent(kind: .secondaryClick, x: point.x, y: point.y, timestamp: timestamp(of: touches)))
            return
        }
        guard pointerTouches.isEmpty else { return }
        pointerTouches.insert(touch)
        onInput?(InputEvent(kind: .touchDown, x: point.x, y: point.y, timestamp: timestamp(of: touches)))
    }

    private func movePointer(_ touches: Set<UITouch>) {
        guard let touch = touches.first else { return }
        let point = normalized(touch.location(in: self))
        onInput?(InputEvent(kind: .touchMove, x: point.x, y: point.y, timestamp: timestamp(of: touches)))
    }

    private func endPointer(_ touches: Set<UITouch>) {
        secondaryPointerTouches.subtract(touches)
        let ended = touches.intersection(pointerTouches)
        guard let touch = ended.first else { return }
        pointerTouches.subtract(ended)
        let point = normalized(touch.location(in: self))
        onInput?(InputEvent(kind: .touchUp, x: point.x, y: point.y, timestamp: timestamp(of: ended)))
    }

    @objc private func hovered(_ recognizer: UIHoverGestureRecognizer) {
        guard recognizer.state == .began || recognizer.state == .changed, pointerTouches.isEmpty else { return }
        let point = normalized(recognizer.location(in: self))
        onInput?(InputEvent(kind: .touchMove, x: point.x, y: point.y, timestamp: uptimeNanoseconds()))
    }

    @objc private func scrolled(_ recognizer: UIPanGestureRecognizer) {
        let now = uptimeNanoseconds()
        switch recognizer.state {
        case .began:
            momentum.stop()
            lastScrollTranslation = .zero
        case .changed:
            let translation = recognizer.translation(in: self)
            let deltaX = translation.x - lastScrollTranslation.x
            let deltaY = translation.y - lastScrollTranslation.y
            lastScrollTranslation = translation
            let point = normalized(recognizer.location(in: self))
            let event = InputEvent(kind: .scroll, x: point.x, y: point.y, deltaX: Float(deltaX), deltaY: Float(deltaY), timestamp: now)
            momentum.track(event)
            onInput?(event)
        case .ended:
            momentum.release(timestamp: now)
            startDisplayLink()
        default:
            momentum.stop()
        }
    }

    private func normalized(_ location: CGPoint) -> (x: Float, y: Float) {
        let rect = videoRect
        guard rect.width > 0, rect.height > 0 else { return (0, 0) }
        let x = min(max((location.x - rect.minX) / rect.width, 0), 1)
        let y = min(max((location.y - rect.minY) / rect.height, 0), 1)
        return (Float(x), Float(y))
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
