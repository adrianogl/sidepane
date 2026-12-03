import CoreMedia
import Foundation
import ScreenCaptureKit

enum DisplayCapturerError: Error {
    case displayNotFound(CGDirectDisplayID)
}

final class DisplayCapturer: NSObject, VideoSource, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    let pixelWidth: Int
    let pixelHeight: Int
    private let displayID: CGDirectDisplayID
    private let queue = DispatchQueue(label: "dev.aglv.sidepane.capture", qos: .userInteractive)
    private var stream: SCStream?
    private var configuration: SCStreamConfiguration?
    private var onFrame: (@Sendable (CVPixelBuffer, UInt64) -> Void)?

    init(displayID: CGDirectDisplayID, pixelWidth: Int, pixelHeight: Int) {
        self.displayID = displayID
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }

    func start(onFrame: @escaping @Sendable (CVPixelBuffer, UInt64) -> Void) async throws {
        guard stream == nil else { return }
        let display = try await findDisplay()
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let configuration = SCStreamConfiguration()
        configuration.width = pixelWidth
        configuration.height = pixelHeight
        configuration.pixelFormat = EncoderConstants.pixelFormat
        configuration.minimumFrameInterval = Self.minimumFrameInterval(for: EncoderConstants.frameRate)
        configuration.queueDepth = EncoderConstants.captureQueueDepth
        configuration.showsCursor = true
        configuration.capturesAudio = false
        configuration.colorSpaceName = CGColorSpace.sRGB

        self.onFrame = onFrame
        self.configuration = configuration
        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        try await stream.startCapture()
        self.stream = stream
    }

    private func findDisplay() async throws -> SCDisplay {
        for attempt in 1...EncoderConstants.displayLookupAttempts {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
            if let display = content.displays.first(where: { $0.displayID == displayID }) {
                return display
            }
            guard attempt < EncoderConstants.displayLookupAttempts else { break }
            try await Task.sleep(for: EncoderConstants.displayLookupInterval)
        }
        throw DisplayCapturerError.displayNotFound(displayID)
    }

    func stop() async {
        try? await stream?.stopCapture()
        stream = nil
        configuration = nil
    }

    func setFrameRate(_ frameRate: Int32) async {
        guard let stream, let configuration else { return }
        configuration.minimumFrameInterval = Self.minimumFrameInterval(for: frameRate)
        do {
            try await stream.updateConfiguration(configuration)
        } catch {
            NSLog("SidePane: capture frame rate update failed: %@", String(describing: error))
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              sampleBuffer.isValid,
              Self.isCompleteFrame(sampleBuffer),
              let onFrame,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        onFrame(pixelBuffer, UInt64(max(0, presentationTime.seconds) * 1_000_000_000))
    }

    func stream(_ stream: SCStream, didStopWithError error: any Error) {
        NSLog("SidePane: capture stopped: %@", String(describing: error))
    }

    private static func isCompleteFrame(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let rawStatus = attachments.first?[.status] as? Int,
              let status = SCFrameStatus(rawValue: rawStatus) else { return false }
        return status == .complete
    }

    private static func minimumFrameInterval(for frameRate: Int32) -> CMTime {
        CMTime(value: CMTimeValue(EncoderConstants.captureIntervalPercentOfFrame), timescale: frameRate * 100)
    }
}
