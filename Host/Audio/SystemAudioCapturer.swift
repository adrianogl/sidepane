import CoreMedia
import Foundation
import ScreenCaptureKit
import SidePaneKit

final class SystemAudioCapturer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private let queue: DispatchQueue
    private let onSamples: (CMSampleBuffer) -> Void
    private let onInterrupted: () -> Void
    private let lock = NSLock()
    private var stream: SCStream?

    init(queue: DispatchQueue, onSamples: @escaping (CMSampleBuffer) -> Void, onInterrupted: @escaping () -> Void) {
        self.queue = queue
        self.onSamples = onSamples
        self.onInterrupted = onInterrupted
    }

    func start(preferredDisplayID: CGDirectDisplayID?) async throws {
        guard lock.withLock({ stream == nil }) else { return }
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let display = content.displays.first(where: { $0.displayID == preferredDisplayID }) ?? content.displays.first else {
            throw AudioCaptureError.noDisplay
        }
        let configuration = SCStreamConfiguration()
        configuration.capturesAudio = true
        configuration.excludesCurrentProcessAudio = true
        configuration.sampleRate = WireConstants.audioSampleRate
        configuration.channelCount = WireConstants.audioChannelCount
        configuration.width = AudioConstants.captureVideoSide
        configuration.height = AudioConstants.captureVideoSide
        configuration.minimumFrameInterval = AudioConstants.captureFrameInterval
        configuration.queueDepth = AudioConstants.captureQueueDepth
        configuration.showsCursor = false
        let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: configuration, delegate: self)
        try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        try await stream.startCapture()
        lock.withLock { self.stream = stream }
        NSLog("SidePane: system audio capture started on display %u", display.displayID)
    }

    func stop() async {
        guard let stream = lock.withLock({ () -> SCStream? in
            defer { self.stream = nil }
            return self.stream
        }) else { return }
        try? await stream.stopCapture()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid else { return }
        onSamples(sampleBuffer)
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        NSLog("SidePane: system audio capture stopped: %@", String(describing: error))
        let wasCurrent = lock.withLock { () -> Bool in
            guard self.stream === stream else { return false }
            self.stream = nil
            return true
        }
        guard wasCurrent else { return }
        queue.async { [onInterrupted] in onInterrupted() }
    }
}
