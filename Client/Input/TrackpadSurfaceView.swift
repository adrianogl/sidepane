import SidePaneKit
import UIKit

final class TrackpadSurfaceView: UIView {
    var onInputs: (([InputEvent]) -> Void)?
    var onThreeFingerTap: (() -> Void)?
    private var recognizer = TrackpadGestureRecognizer()
    private var activeTouches: [UITouch] = []
    private var peakTouchCount = 0
    private var gestureStartedAt: TimeInterval = 0
    private var gestureStartCenter = CGPoint.zero
    private var maxTravel: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let direct = touches.filter { $0.type == .direct }
        guard !direct.isEmpty else { return }
        if activeTouches.isEmpty {
            peakTouchCount = 0
            maxTravel = 0
            gestureStartedAt = direct.map(\.timestamp).min() ?? 0
        }
        activeTouches.append(contentsOf: direct.filter { !activeTouches.contains($0) })
        if activeTouches.count > peakTouchCount {
            peakTouchCount = activeTouches.count
            gestureStartCenter = center(of: activeTouches)
        }
        feed(.began, touches: direct)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        let tracked = touches.filter(activeTouches.contains)
        guard !tracked.isEmpty else { return }
        if activeTouches.count == peakTouchCount {
            let current = center(of: activeTouches)
            maxTravel = max(maxTravel, hypot(current.x - gestureStartCenter.x, current.y - gestureStartCenter.y))
        }
        feed(.moved, touches: tracked)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, phase: .ended)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, phase: .cancelled)
    }

    func reset() {
        let release = recognizer.cancel(timestamp: DispatchTime.now().uptimeNanoseconds)
        activeTouches.removeAll()
        guard !release.isEmpty else { return }
        onInputs?(release)
    }

    private func finish(_ touches: Set<UITouch>, phase: TouchPhase) {
        let tracked = touches.filter(activeTouches.contains)
        guard !tracked.isEmpty else { return }
        feed(phase, touches: tracked)
        activeTouches.removeAll { tracked.contains($0) }
        guard activeTouches.isEmpty, phase == .ended else { return }
        let duration = (tracked.map(\.timestamp).max() ?? gestureStartedAt) - gestureStartedAt
        guard peakTouchCount == TrackpadUIConstants.threeFingerTapCount,
              duration <= TrackpadUIConstants.threeFingerTapMaxSeconds,
              maxTravel <= TrackpadUIConstants.threeFingerTapMaxTravel else { return }
        onThreeFingerTap?()
    }

    private func feed(_ phase: TouchPhase, touches: Set<UITouch>) {
        guard !activeTouches.isEmpty else { return }
        let point = center(of: activeTouches)
        let seconds = touches.map(\.timestamp).max() ?? 0
        let sample = TouchSample(
            phase: phase,
            timestamp: UInt64(seconds * InputConstants.nanosecondsPerSecond),
            x: Double(point.x),
            y: Double(point.y),
            touchCount: activeTouches.count
        )
        let events = recognizer.process(sample)
        guard !events.isEmpty else { return }
        onInputs?(events)
    }

    private func center(of touches: [UITouch]) -> CGPoint {
        let sum = touches.reduce(CGPoint.zero) { partial, touch in
            let location = touch.location(in: self)
            return CGPoint(x: partial.x + location.x, y: partial.y + location.y)
        }
        let count = CGFloat(max(touches.count, 1))
        return CGPoint(x: sum.x / count, y: sum.y / count)
    }
}
