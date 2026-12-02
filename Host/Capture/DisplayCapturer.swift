import CoreMedia
import Foundation
import ScreenCaptureKit

enum DisplayCapturerError: Error {
    case displayNotFound(CGDirectDisplayID)
}

final class DisplayCapturer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.aglv.sidepane.capture", qos: .userInteractive)
    private var stream: SCStream?
    private let onFrame: @Sendable (CVPixelBuffer, CMTime, UInt64) -> Void

    init(onFrame: @escaping @Sendable (CVPixelBuffer, CMTime, UInt64) -> Void) {
        self.onFrame = onFrame
    }

    func start(displayID: CGDirectDisplayID, pixelWidth: Int, pixelHeight: Int) async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw DisplayCapturerError.displayNotFound(displayID)
        }
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let configuration = SCStreamConfiguration()
        configuration.width = pixelWidth
        configuration.height = pixelHeight
        configuration.pixelFormat = EncoderConstants.pixelFormat
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: EncoderConstants.frameRate)
        configuration.queueDepth = EncoderConstants.captureQueueDepth
        configuration.showsCursor = true
        configuration.capturesAudio = false
        configuration.colorSpaceName = CGColorSpace.sRGB

        let stream = SCStream(filter: filter, configuration: configuration, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        try await stream.startCapture()
        self.stream = stream
    }

    func stop() async {
        try? await stream?.stopCapture()
        stream = nil
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              sampleBuffer.isValid,
              Self.isCompleteFrame(sampleBuffer),
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let captureTimestamp = UInt64(max(0, presentationTime.seconds) * 1_000_000_000)
        onFrame(pixelBuffer, presentationTime, captureTimestamp)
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
}
