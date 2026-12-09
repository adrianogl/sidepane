import AVFoundation
import CoreMedia
import Foundation
import SidePaneKit
import VideoToolbox

final class VideoDecoder {
    var onKeyframeNeeded: ((KeyframeRequestReason) -> Void)?
    var onDisplayed: ((FrameTiming) -> Void)?
    var onDropped: (() -> Void)?
    var onDiscardedForKeyframe: (() -> Void)?

    private let queue: DispatchQueue
    private let renderer: AVSampleBufferVideoRenderer
    private var session: VTDecompressionSession?
    private var inputFormat: CMVideoFormatDescription?
    private var codec: VideoCodec?
    private var parameterSets: [Data] = []
    private var outputFormat: CMVideoFormatDescription?
    private var needsKeyframe = true
    private var isDecoding = false
    private var decodeSequence = 0
    private var pending: [PendingFrame] = []

    init(queue: DispatchQueue, renderer: AVSampleBufferVideoRenderer) {
        self.queue = queue
        self.renderer = renderer
    }

    deinit {
        guard let session else { return }
        VTDecompressionSessionInvalidate(session)
    }

    func prepareForNewStream() {
        needsKeyframe = true
        pending.removeAll()
    }

    func markReferenceBroken() {
        needsKeyframe = true
        keepPendingOnlyIfKeyframe()
    }

    func reset() {
        prepareForNewStream()
        invalidateSession()
        parameterSets = []
        inputFormat = nil
        codec = nil
        renderer.flush(removingDisplayedImage: true, completionHandler: nil)
    }

    func submit(_ frame: EncodedFrame, receivedAt: UInt64) {
        if needsKeyframe, !frame.isKeyframe {
            onDiscardedForKeyframe?()
            onKeyframeNeeded?(.stillWaiting)
            return
        }
        let incoming = PendingFrame(frame: frame, receivedAt: receivedAt)
        guard isDecoding else {
            decode(incoming)
            return
        }
        if frame.isKeyframe {
            pending.forEach { _ in onDiscardedForKeyframe?() }
            pending = [incoming]
            return
        }
        guard pending.count < VideoConstants.maxQueuedFrames else {
            for _ in 0...pending.count {
                onDropped?()
            }
            pending.removeAll()
            needsKeyframe = true
            onKeyframeNeeded?(.loss)
            return
        }
        pending.append(incoming)
    }

    private func decode(_ item: PendingFrame) {
        let frame = item.frame
        let presentationTime = CMTime(value: Int64(frame.captureTimestamp), timescale: VideoConstants.nanosecondsPerSecond)
        let sampleBuffer = frame.data.withUnsafeBytes { bytes -> CMSampleBuffer? in
            let units = AnnexB.nalUnits(in: bytes)
            if frame.isKeyframe, !prepareFormat(bytes: bytes, units: units) { return nil }
            guard let codec, let inputFormat else { return nil }
            return AnnexB.makeSampleBuffer(from: bytes, units: units, codec: codec, format: inputFormat, presentationTime: presentationTime)
        }
        guard let sampleBuffer, let session else {
            decodeFailed()
            return
        }
        if frame.isKeyframe { needsKeyframe = false }
        isDecoding = true
        decodeSequence += 1
        let sequence = decodeSequence
        let startedAt = DispatchTime.now().uptimeNanoseconds
        let status = VTDecompressionSessionDecodeFrame(
            session,
            sampleBuffer: sampleBuffer,
            flags: VideoConstants.decodeFlags,
            infoFlagsOut: nil
        ) { [weak self] status, _, imageBuffer, _, _ in
            self?.didDecode(status: status, imageBuffer: imageBuffer, item: item, startedAt: startedAt, sequence: sequence)
        }
        guard status != noErr else { return }
        NSLog("SidePane: decode submit failed (%d)", status)
        isDecoding = false
        decodeSequence += 1
        decodeFailed()
    }

    private func didDecode(status: OSStatus, imageBuffer: CVImageBuffer?, item: PendingFrame, startedAt: UInt64, sequence: Int) {
        let decodedAt = DispatchTime.now().uptimeNanoseconds
        let enqueuedAt = status == noErr ? imageBuffer.flatMap(display) : nil
        let pixelWidth = imageBuffer.map(CVPixelBufferGetWidth) ?? 0
        let pixelHeight = imageBuffer.map(CVPixelBufferGetHeight) ?? 0
        queue.async { [weak self] in
            guard let self, sequence == self.decodeSequence else { return }
            self.isDecoding = false
            if status != noErr {
                NSLog("SidePane: decode failed (%d)", status)
                self.decodeFailed()
            } else if let enqueuedAt {
                self.onDisplayed?(FrameTiming(
                    captureTimestamp: item.frame.captureTimestamp,
                    receivedAt: item.receivedAt,
                    decodeStartedAt: startedAt,
                    decodedAt: decodedAt,
                    enqueuedAt: enqueuedAt,
                    pixelWidth: pixelWidth,
                    pixelHeight: pixelHeight
                ))
            }
            guard !self.pending.isEmpty else { return }
            self.decode(self.pending.removeFirst())
        }
    }

    private func display(_ imageBuffer: CVImageBuffer) -> UInt64? {
        if outputFormat.map({ !CMVideoFormatDescriptionMatchesImageBuffer($0, imageBuffer: imageBuffer) }) ?? true {
            outputFormat = nil
            CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: imageBuffer, formatDescriptionOut: &outputFormat)
        }
        guard let outputFormat else { return nil }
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
        ) == noErr, let sampleBuffer else { return nil }
        Self.markDisplayImmediately(sampleBuffer)
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding {
            renderer.flush()
        }
        renderer.enqueue(sampleBuffer)
        return DispatchTime.now().uptimeNanoseconds
    }

    private func prepareFormat(bytes: UnsafeRawBufferPointer, units: [Range<Int>]) -> Bool {
        let detected = VideoCodec.detect(in: bytes, units: units)
        let setUnits = units.filter { detected.isParameterSet(bytes[$0.lowerBound]) }
        guard !setUnits.isEmpty else { return session != nil && codec == detected }
        if session != nil, codec == detected, matchesStoredParameterSets(setUnits, in: bytes) { return true }

        let newSets = setUnits.map { Data(UnsafeRawBufferPointer(rebasing: bytes[$0])) }
        guard let format = CMFormatDescription.makeVideo(codec: detected, parameterSets: newSets) else { return false }
        codec = detected
        parameterSets = newSets
        inputFormat = format
        renderer.flush()
        if let session, VTDecompressionSessionCanAcceptFormatDescription(session, formatDescription: format) { return true }
        invalidateSession()
        return createSession(format: format)
    }

    private func matchesStoredParameterSets(_ setUnits: [Range<Int>], in bytes: UnsafeRawBufferPointer) -> Bool {
        guard setUnits.count == parameterSets.count else { return false }
        return zip(parameterSets, setUnits).allSatisfy { stored, unit in
            stored.elementsEqual(UnsafeRawBufferPointer(rebasing: bytes[unit]))
        }
    }

    private func createSession(format: CMVideoFormatDescription) -> Bool {
        var newSession: VTDecompressionSession?
        let status = VTDecompressionSessionCreate(
            allocator: kCFAllocatorDefault,
            formatDescription: format,
            decoderSpecification: nil,
            imageBufferAttributes: VideoConstants.outputBufferAttributes,
            outputCallback: nil,
            decompressionSessionOut: &newSession
        )
        guard status == noErr, let newSession else {
            NSLog("SidePane: decompression session failed (%d)", status)
            return false
        }
        VTSessionSetProperty(newSession, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
        session = newSession
        return true
    }

    private func invalidateSession() {
        if let session {
            VTDecompressionSessionWaitForAsynchronousFrames(session)
            VTDecompressionSessionInvalidate(session)
        }
        session = nil
        isDecoding = false
        decodeSequence += 1
    }

    private func decodeFailed() {
        needsKeyframe = true
        keepPendingOnlyIfKeyframe()
        invalidateSession()
        parameterSets = []
        renderer.flush()
        onKeyframeNeeded?(.loss)
    }

    private func keepPendingOnlyIfKeyframe() {
        guard let keyframeIndex = pending.lastIndex(where: { $0.frame.isKeyframe }) else {
            pending.removeAll()
            return
        }
        pending.removeFirst(keyframeIndex)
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
