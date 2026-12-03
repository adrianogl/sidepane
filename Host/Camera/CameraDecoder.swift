import AVFoundation
import CoreMedia
import Foundation
import SidePaneKit
import VideoToolbox

final class CameraDecoder {
    var onKeyframeNeeded: ((CameraKeyframeReason) -> Void)?

    private let renderer: AVSampleBufferVideoRenderer
    private var session: VTDecompressionSession?
    private var format: CMVideoFormatDescription?
    private var parameterSets: [Data] = []
    private var outputFormat: CMVideoFormatDescription?
    private var needsKeyframe = true

    init(renderer: AVSampleBufferVideoRenderer) {
        self.renderer = renderer
    }

    deinit {
        invalidateSession()
    }

    func markReferenceBroken() {
        needsKeyframe = true
    }

    func reset() {
        needsKeyframe = true
        invalidateSession()
        parameterSets = []
        format = nil
        renderer.flush(removingDisplayedImage: true, completionHandler: nil)
    }

    func decode(_ frame: EncodedFrame) {
        if needsKeyframe, !frame.isKeyframe {
            onKeyframeNeeded?(.stillWaiting)
            return
        }
        let presentationTime = CMTime(value: Int64(frame.captureTimestamp), timescale: CameraConstants.nanosecondsPerSecond)
        let sampleBuffer = frame.data.withUnsafeBytes { bytes -> CMSampleBuffer? in
            guard let units = CameraPayload.nalUnits(in: bytes) else { return nil }
            if frame.isKeyframe, !prepareFormat(bytes: bytes, units: units) { return nil }
            guard let format else { return nil }
            return CameraPayload.makeSampleBuffer(from: bytes, units: units, format: format, presentationTime: presentationTime)
        }
        guard let sampleBuffer, let session else {
            decodeFailed()
            return
        }
        if frame.isKeyframe { needsKeyframe = false }
        var outputStatus: OSStatus = noErr
        let status = VTDecompressionSessionDecodeFrame(session, sampleBuffer: sampleBuffer, flags: [], infoFlagsOut: nil) { [weak self] status, _, imageBuffer, _, _ in
            outputStatus = status
            guard status == noErr, let imageBuffer else { return }
            self?.display(imageBuffer)
        }
        guard status == noErr, outputStatus == noErr else {
            NSLog("SidePane: camera decode failed (%d/%d)", status, outputStatus)
            decodeFailed()
            return
        }
    }

    private func prepareFormat(bytes: UnsafeRawBufferPointer, units: [Range<Int>]) -> Bool {
        let newSets = units
            .filter { CameraPayload.isParameterSet(bytes[$0.lowerBound]) }
            .map { Data(UnsafeRawBufferPointer(rebasing: bytes[$0])) }
        guard !newSets.isEmpty else { return session != nil }
        if session != nil, newSets == parameterSets { return true }
        guard let newFormat = CameraPayload.makeFormat(parameterSets: newSets) else { return false }
        parameterSets = newSets
        format = newFormat
        if let session, VTDecompressionSessionCanAcceptFormatDescription(session, formatDescription: newFormat) { return true }
        invalidateSession()
        return createSession(format: newFormat)
    }

    private func createSession(format: CMVideoFormatDescription) -> Bool {
        var newSession: VTDecompressionSession?
        let status = VTDecompressionSessionCreate(
            allocator: kCFAllocatorDefault,
            formatDescription: format,
            decoderSpecification: nil,
            imageBufferAttributes: CameraConstants.outputBufferAttributes,
            outputCallback: nil,
            decompressionSessionOut: &newSession
        )
        guard status == noErr, let newSession else {
            NSLog("SidePane: camera decompression session failed (%d)", status)
            return false
        }
        VTSessionSetProperty(newSession, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
        session = newSession
        return true
    }

    private func invalidateSession() {
        guard let session else { return }
        VTDecompressionSessionInvalidate(session)
        self.session = nil
    }

    private func decodeFailed() {
        needsKeyframe = true
        invalidateSession()
        parameterSets = []
        format = nil
        onKeyframeNeeded?(.loss)
    }

    private func display(_ imageBuffer: CVImageBuffer) {
        if outputFormat.map({ !CMVideoFormatDescriptionMatchesImageBuffer($0, imageBuffer: imageBuffer) }) ?? true {
            outputFormat = nil
            CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: imageBuffer, formatDescriptionOut: &outputFormat)
        }
        guard let outputFormat else { return }
        var timing = CMSampleTimingInfo(
            duration: .invalid,
            presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()),
            decodeTimeStamp: .invalid
        )
        var sampleBuffer: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: imageBuffer,
            formatDescription: outputFormat,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBuffer
        ) == noErr, let sampleBuffer else { return }
        Self.markDisplayImmediately(sampleBuffer)
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding {
            renderer.flush()
        }
        renderer.enqueue(sampleBuffer)
    }

    private static func markDisplayImmediately(_ sampleBuffer: CMSampleBuffer) {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: true),
              CFArrayGetCount(attachments) > 0 else { return }
        let dictionary = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
        CFDictionarySetValue(
            dictionary,
            Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
            Unmanaged.passUnretained(kCFBooleanTrue).toOpaque()
        )
    }
}
