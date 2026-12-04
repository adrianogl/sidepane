import AppKit

final class CameraStashWindow: NSWindow {
    private var isStashed = false
    private var isSettling = false
    private var waitsForMouseUp = false
    private var moveObserver: NSObjectProtocol?

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing backingStoreType: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backingStoreType, defer: flag)
        moveObserver = NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: self, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.windowMoved() }
        }
    }

    deinit {
        if let moveObserver { NotificationCenter.default.removeObserver(moveObserver) }
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        isStashed || isSettling ? frameRect : super.constrainFrameRect(frameRect, to: screen)
    }

    func ensureReachable() {
        guard NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame) }) else {
            isStashed = false
            center()
            return
        }
        if let visible = edgeScreen()?.visibleFrame, !hasScreenBeyondRightEdge(of: visible), frame.maxX > visible.maxX {
            isStashed = true
        }
    }

    func followScreenChange() {
        guard isVisible else { return }
        if isStashed, let visible = edgeScreen()?.visibleFrame {
            move(toX: visible.maxX - CameraConstants.stashVisibleWidth, within: visible)
            return
        }
        guard !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame) }) else { return }
        isStashed = false
        center()
    }

    func attachRevealGesture(to view: NSView) {
        view.addGestureRecognizer(NSClickGestureRecognizer(target: self, action: #selector(revealClicked)))
    }

    @objc private func revealClicked() {
        guard isStashed, let visible = edgeScreen()?.visibleFrame else { return }
        isStashed = false
        move(toX: visible.maxX - frame.width - CameraConstants.stashEdgeMargin, within: visible)
    }

    private func windowMoved() {
        guard !isSettling, !waitsForMouseUp else { return }
        waitsForMouseUp = true
        waitForMouseUp()
    }

    private func waitForMouseUp() {
        guard NSEvent.pressedMouseButtons == 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + CameraConstants.stashMousePollInterval) { [weak self] in
                self?.waitForMouseUp()
            }
            return
        }
        waitsForMouseUp = false
        settle()
    }

    private func settle() {
        guard let visible = edgeScreen()?.visibleFrame, !hasScreenBeyondRightEdge(of: visible) else {
            isStashed = false
            return
        }
        let overflow = frame.maxX - visible.maxX
        if overflow > frame.width * CameraConstants.stashOverflowFraction {
            isStashed = true
            move(toX: visible.maxX - CameraConstants.stashVisibleWidth, within: visible)
        } else if overflow > 0 {
            isStashed = false
            move(toX: visible.maxX - frame.width, within: visible)
        } else {
            isStashed = false
        }
    }

    private func move(toX x: CGFloat, within visible: NSRect) {
        let y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
        isSettling = true
        setFrame(NSRect(x: x, y: y, width: frame.width, height: frame.height), display: true, animate: true)
        isSettling = false
    }

    private func edgeScreen() -> NSScreen? {
        let probe = NSPoint(x: min(frame.minX + CameraConstants.stashVisibleWidth / 2, frame.maxX), y: frame.midY)
        return NSScreen.screens.first { $0.frame.contains(probe) } ?? screen ?? NSScreen.main
    }

    private func hasScreenBeyondRightEdge(of visible: NSRect) -> Bool {
        let probe = NSPoint(x: visible.maxX + 1, y: min(max(frame.midY, visible.minY), visible.maxY - 1))
        return NSScreen.screens.contains { $0.frame.contains(probe) }
    }
}
