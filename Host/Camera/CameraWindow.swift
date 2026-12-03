import AppKit
import AVFoundation

final class CameraWindow {
    private let displayLayer = AVSampleBufferDisplayLayer()
    private var window: CameraStashWindow?

    var renderer: AVSampleBufferVideoRenderer { displayLayer.sampleBufferRenderer }

    init() {
        displayLayer.videoGravity = .resizeAspect
        displayLayer.backgroundColor = NSColor.black.cgColor
    }

    var windowID: CGWindowID? {
        window.flatMap { $0.windowNumber > 0 ? CGWindowID(exactly: $0.windowNumber) : nil }
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        window.ensureReachable()
        window.orderFrontRegardless()
    }

    func hide() {
        window?.orderOut(nil)
        renderer.flush(removingDisplayedImage: true, completionHandler: nil)
    }

    private func makeWindow() -> CameraStashWindow {
        let view = NSView()
        view.layer = displayLayer
        view.wantsLayer = true
        let window = CameraStashWindow(
            contentRect: NSRect(origin: .zero, size: CameraConstants.windowDefaultSize),
            styleMask: [.titled, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )
        window.title = CameraConstants.windowTitle
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].forEach { window.standardWindowButton($0)?.isHidden = true }
        window.contentView = view
        window.attachRevealGesture(to: view)
        window.backgroundColor = .black
        window.contentAspectRatio = CameraConstants.windowAspectRatio
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.managed, .participatesInCycle]
        window.center()
        window.setFrameAutosaveName(CameraConstants.windowAutosaveName)
        return window
    }
}
