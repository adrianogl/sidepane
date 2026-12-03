import AppKit
import AVFoundation

final class CameraWindow {
    private let displayLayer = AVSampleBufferDisplayLayer()
    private var window: NSWindow?

    var renderer: AVSampleBufferVideoRenderer { displayLayer.sampleBufferRenderer }

    init() {
        displayLayer.videoGravity = .resizeAspect
        displayLayer.backgroundColor = NSColor.black.cgColor
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        guard !window.isVisible else { return }
        let screen = NSScreen.main ?? NSScreen.screens.first
        let scale = screen?.backingScaleFactor ?? 1
        let size = NSSize(width: CameraConstants.windowPixelSize.width / scale, height: CameraConstants.windowPixelSize.height / scale)
        window.setContentSize(size)
        if let visible = screen?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2))
        }
        window.orderFrontRegardless()
    }

    func hide() {
        window?.orderOut(nil)
        renderer.flush(removingDisplayedImage: true, completionHandler: nil)
    }

    private func makeWindow() -> NSWindow {
        let view = NSView()
        view.layer = displayLayer
        view.wantsLayer = true
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: CameraConstants.windowPixelSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: true
        )
        window.title = CameraConstants.windowTitle
        window.contentView = view
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.managed, .participatesInCycle]
        return window
    }
}
