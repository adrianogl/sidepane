import AVFoundation
import QuartzCore
import SidePaneKit
import UIKit

final class TouchInputView: UIView, UIPointerInteractionDelegate, UIGestureRecognizerDelegate {
    var onInput: ((InputEvent) -> Void)?
    var onInputs: (([InputEvent]) -> Void)?
    var onKey: ((UInt16, Bool) -> Void)?
    var onOrientationChange: ((DisplayOrientation) -> Void)?
    var displaySize = CGSize.zero
    var isInputSuspended = false {
        didSet {
            guard isInputSuspended, !oldValue else { return }
            cancelPointerInput()
        }
    }
    var swapsCommandAndOption = false {
        didSet {
            guard swapsCommandAndOption != oldValue else { return }
            releaseAllKeys()
            remapper.swapsCommandAndOption = swapsCommandAndOption
        }
    }
    private(set) var didSwipeWithThreeFingers = false
    var isTwoFingerGestureActive: Bool { classifier.isTwoFingerGestureActive }

    private var classifier = TouchGestureClassifier(viewWidth: 0, viewHeight: 0)
    private var momentum = ScrollMomentum()
    private var activeTouches = Set<UITouch>()
    private var touchOrder: [UITouch] = []
    private var trackpadTransform = TrackpadTransform()
    private var pointerTouches = Set<UITouch>()
    private var secondaryPointerTouches = Set<UITouch>()
    private var pressedKeys = Set<UInt16>()
    private var remapper = KeyRemapper()
    private var lastScrollTranslation = CGPoint.zero
    private var displayLink: CADisplayLink?
    private var pencilInput = PencilInput()
    private var pencilTouch: UITouch?
    private var ignoredTouches = Set<UITouch>()
    private let pencilTapHandler = PencilTapHandler()
    private var lastOrientation: DisplayOrientation?
    private var isIgnoringUntilLift = false
    private var directTransformKind: InputEvent.Kind?

    private var videoRect: CGRect {
        guard displaySize.width > 0, displaySize.height > 0 else { return bounds }
        return AVMakeRect(aspectRatio: displaySize, insideRect: bounds)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        addInteraction(UIPointerInteraction(delegate: self))
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(hovered(_:)))
        hover.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
        addGestureRecognizer(hover)
        let pencilHover = UIHoverGestureRecognizer(target: self, action: #selector(pencilHovered(_:)))
        pencilHover.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
        addGestureRecognizer(pencilHover)
        pencilTapHandler.onSecondaryClick = { [weak self] location in self?.pencilSecondaryClick(at: location) }
        addInteraction(UIPencilInteraction(delegate: pencilTapHandler))
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(scrolled(_:)))
        scroll.allowedScrollTypesMask = .all
        scroll.allowedTouchTypes = []
        scroll.delegate = self
        addGestureRecognizer(scroll)
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
        let rotation = UIRotationGestureRecognizer(target: self, action: #selector(rotated(_:)))
        for recognizer in [pinch, rotation] as [UIGestureRecognizer] {
            recognizer.allowedTouchTypes = [
                NSNumber(value: UITouch.TouchType.indirectPointer.rawValue),
                NSNumber(value: UITouch.TouchType.direct.rawValue)
            ]
            recognizer.cancelsTouchesInView = false
            recognizer.delegate = self
            addGestureRecognizer(recognizer)
        }
    }

    override var canBecomeFirstResponder: Bool { true }

    override func layoutSubviews() {
        super.layoutSubviews()
        let screen = window?.bounds ?? bounds
        guard screen.width > 0, screen.height > 0 else { return }
        let orientation = DisplayOrientation(width: Double(screen.width), height: Double(screen.height))
        guard orientation != lastOrientation else { return }
        lastOrientation = orientation
        onOrientationChange?(orientation)
    }

    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }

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
        guard !isInputSuspended else {
            ignoredTouches.formUnion(touches)
            return
        }
        let pencil = touches.filter { $0.type == .pencil }
        if let touch = pencil.first, pencilTouch == nil {
            beginPencil(touch)
        }
        let pointer = touches.filter { $0.type == .indirectPointer }
        if !pointer.isEmpty {
            momentum.stop()
            beginPointer(pointer, isSecondary: event?.buttonMask.contains(.secondary) ?? false)
        }
        let touches = touches.subtracting(pointer).subtracting(pencil)
        guard !touches.isEmpty else { return }
        guard pencilTouch == nil, !isIgnoringUntilLift else {
            ignoredTouches.formUnion(touches)
            return
        }
        if activeTouches.isEmpty {
            momentum.stop()
            didSwipeWithThreeFingers = false
            resetClassifierIfResized()
        }
        activeTouches.formUnion(touches)
        touchOrder.append(contentsOf: touches.filter { !touchOrder.contains($0) }.sorted { $0.timestamp < $1.timestamp })
        feed(.began, timestamp: timestamp(of: touches))
        startDisplayLink()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let pencilTouch, touches.contains(pencilTouch) {
            sendPencil(pencilInput.moved(pencilTouch, with: event, in: self, videoRect: videoRect))
        }
        movePointer(touches.intersection(pointerTouches))
        let touches = directTouches(in: touches)
        guard !touches.isEmpty else { return }
        feed(.moved, timestamp: timestamp(of: touches))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let pencilTouch, touches.contains(pencilTouch) {
            self.pencilTouch = nil
            sendPencil(pencilInput.ended(pencilTouch, with: event, in: self, videoRect: videoRect))
        }
        endPointer(touches)
        let direct = directTouches(in: touches)
        ignoredTouches.subtract(touches)
        finishIgnoringIfLifted()
        let touches = direct
        guard !touches.isEmpty else { return }
        let timestamp = timestamp(of: touches)
        feed(.ended, timestamp: timestamp)
        removeTouches(touches)
        guard activeTouches.isEmpty else { return }
        momentum.release(timestamp: timestamp)
        stopDisplayLinkIfIdle()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let pencilTouch, touches.contains(pencilTouch) {
            self.pencilTouch = nil
            sendPencil(pencilInput.cancelled(pencilTouch, in: self, videoRect: videoRect))
        }
        endPointer(touches)
        let direct = directTouches(in: touches)
        ignoredTouches.subtract(touches)
        finishIgnoringIfLifted()
        let touches = direct
        guard !touches.isEmpty else { return }
        feed(.cancelled, timestamp: timestamp(of: touches))
        removeTouches(touches)
        momentum.stop()
        stopDisplayLinkIfIdle()
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        guard newWindow == nil else { return }
        cancelPointerInput()
        ignoredTouches.removeAll()
        isIgnoringUntilLift = false
        releaseAllKeys()
        lastOrientation = nil
    }

    func ignoreUntilLift() {
        guard !activeTouches.isEmpty else { return }
        isIgnoringUntilLift = true
        feed(.cancelled, timestamp: uptimeNanoseconds())
        ignoredTouches.formUnion(activeTouches)
        activeTouches.removeAll()
        touchOrder.removeAll()
        momentum.stop()
        stopDisplayLinkIfIdle()
    }

    private func finishIgnoringIfLifted() {
        guard isIgnoringUntilLift, activeTouches.isEmpty, ignoredTouches.allSatisfy({ $0.phase == .ended || $0.phase == .cancelled }) else { return }
        isIgnoringUntilLift = false
    }

    private func cancelPointerInput() {
        feed(.cancelled, timestamp: uptimeNanoseconds())
        endPointer(pointerTouches.union(secondaryPointerTouches))
        sendPencil(pencilInput.leave(timestamp: uptimeNanoseconds()))
        pencilTouch = nil
        ignoredTouches.formUnion(activeTouches)
        activeTouches.removeAll()
        touchOrder.removeAll()
        momentum.stop()
        displayLink?.invalidate()
        displayLink = nil
    }

    private func directTouches(in touches: Set<UITouch>) -> Set<UITouch> {
        touches.filter { $0.type != .indirectPointer && $0.type != .pencil && !ignoredTouches.contains($0) }
    }

    private func beginPencil(_ touch: UITouch) {
        pencilTouch = touch
        if !activeTouches.isEmpty {
            feed(.cancelled, timestamp: uptimeNanoseconds())
            ignoredTouches.formUnion(activeTouches)
            activeTouches.removeAll()
            touchOrder.removeAll()
            momentum.stop()
            stopDisplayLinkIfIdle()
        }
        sendPencil(pencilInput.began(touch, in: self, videoRect: videoRect))
    }

    private func sendPencil(_ events: [InputEvent]) {
        guard !events.isEmpty else { return }
        onInputs?(events)
    }

    private func pencilSecondaryClick(at location: CGPoint?) {
        guard let point = location.map(normalized) ?? pencilInput.lastLocation else { return }
        onInput?(InputEvent(kind: .secondaryClick, x: point.x, y: point.y, timestamp: uptimeNanoseconds()))
    }

    private func removeTouches(_ touches: Set<UITouch>) {
        activeTouches.subtract(touches)
        touchOrder.removeAll { touches.contains($0) }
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
        guard !isInputSuspended, recognizer.state == .began || recognizer.state == .changed, pointerTouches.isEmpty else { return }
        let point = normalized(recognizer.location(in: self))
        onInput?(InputEvent(kind: .touchMove, x: point.x, y: point.y, timestamp: uptimeNanoseconds()))
    }

    @objc private func pencilHovered(_ recognizer: UIHoverGestureRecognizer) {
        guard !isInputSuspended else { return }
        sendPencil(pencilInput.hovered(recognizer, in: self, videoRect: videoRect, timestamp: uptimeNanoseconds()))
    }

    @objc private func scrolled(_ recognizer: UIPanGestureRecognizer) {
        guard !isInputSuspended else {
            momentum.stop()
            return
        }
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

    @objc private func pinched(_ recognizer: UIPinchGestureRecognizer) {
        guard let phase = Self.phase(of: recognizer) else { return }
        guard claimDirectTransform(.magnify, phase: phase) else { return }
        let point = normalized(recognizer.location(in: self))
        let event = trackpadTransform.pinch(phase, scale: Double(recognizer.scale), x: point.x, y: point.y, timestamp: uptimeNanoseconds())
        sendTrackpad(event)
        releaseDirectTransform(.magnify, phase: phase)
    }

    @objc private func rotated(_ recognizer: UIRotationGestureRecognizer) {
        guard let phase = Self.phase(of: recognizer) else { return }
        guard claimDirectTransform(.rotate, phase: phase) else { return }
        let point = normalized(recognizer.location(in: self))
        let event = trackpadTransform.rotation(phase, radians: Double(recognizer.rotation), x: point.x, y: point.y, timestamp: uptimeNanoseconds())
        sendTrackpad(event)
        releaseDirectTransform(.rotate, phase: phase)
    }

    private func claimDirectTransform(_ kind: InputEvent.Kind, phase: TouchPhase) -> Bool {
        if let directTransformKind {
            return directTransformKind == kind
        }
        guard !isIgnoringUntilLift else { return false }
        guard activeTouches.count >= 2 else { return true }
        guard phase == .began || phase == .moved else { return false }
        directTransformKind = kind
        ignoreUntilLift()
        return true
    }

    private func releaseDirectTransform(_ kind: InputEvent.Kind, phase: TouchPhase) {
        guard directTransformKind == kind, phase == .ended || phase == .cancelled else { return }
        directTransformKind = nil
    }

    private func sendTrackpad(_ event: InputEvent?) {
        guard !isInputSuspended, let event else { return }
        momentum.stop()
        onInput?(event)
    }

    private static func phase(of recognizer: UIGestureRecognizer) -> TouchPhase? {
        switch recognizer.state {
        case .began: .began
        case .changed: .moved
        case .ended: .ended
        case .cancelled, .failed: .cancelled
        default: nil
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
        let center = CGPoint(x: sum.x / count, y: sum.y / count)
        let span = activeTouches.reduce(0.0) { partial, touch in
            let location = touch.location(in: self)
            return partial + Double(hypot(location.x - center.x, location.y - center.y))
        } / Double(count)
        let sample = TouchSample(
            phase: phase,
            timestamp: timestamp,
            x: Double(center.x - rect.minX),
            y: Double(center.y - rect.minY),
            touchCount: activeTouches.count,
            span: span,
            angle: firstPairAngle()
        )
        send(classifier.process(sample))
    }

    private func firstPairAngle() -> Double {
        let pair = touchOrder.prefix(2).map { $0.location(in: self) }
        guard pair.count == 2 else { return 0 }
        return Double(atan2(pair[1].y - pair[0].y, pair[1].x - pair[0].x))
    }

    private func send(_ output: GestureOutput) {
        for event in output.events {
            switch event.kind {
            case .magnify, .rotate, .gestureEnd:
                continue
            case .spaceSwipe:
                didSwipeWithThreeFingers = true
            default:
                momentum.track(event)
            }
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
