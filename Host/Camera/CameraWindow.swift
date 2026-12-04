import AppKit
import AVFoundation

final class CameraWindow {
    private let displayLayer = AVSampleBufferDisplayLayer()
    private var window: CameraStashWindow?
    private var screenObserver: NSObjectProtocol?

    var renderer: AVSampleBufferVideoRenderer { displayLayer.sampleBufferRenderer }

    init() {
        displayLayer.videoGravity = .resizeAspect
        displayLayer.backgroundColor = NSColor.black.cgColor
        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.window?.followScreenChange() }
        }
    }

    deinit {
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
    }

    var windowID: CGWindowID? {
        window.flatMap { $0.windowNumber > 0 ? CGWindowID(exactly: $0.windowNumber) : nil }
    }

    func show(deviceName: String) {
        let window = window ?? makeWindow()
        self.window = window
        window.title = CameraConstants.windowTitlePrefix + deviceName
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
