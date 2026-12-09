import CoreMedia
import Foundation
import SidePaneKit
import VideoToolbox

enum VideoEncoderError: Error {
    case sessionCreationFailed(OSStatus)
}

final class VideoEncoder: @unchecked Sendable {
    let codec: VideoCodec
    private let session: VTCompressionSession
    private let onFrame: @Sendable (HostEncodedFrame) -> Void
    private let lock = NSLock()
    private var keyframeRequested = true
    private var inFlight = 0
    private var skippedFrames = 0
    private var timeline = PresentationTimeline()
    private var lastPixelBuffer: CVPixelBuffer?
    private var keyframeRequestGeneration = 0
    private let refreshQueue = DispatchQueue(label: EncoderConstants.keyframeRefreshQueueLabel, qos: .userInteractive)

    let usesLowLatencyRateControl: Bool
    private let usesAverageBitRate: Bool
    private let limitsDataRate: Bool
    private let maxFramesInFlight: Int

    init(
        width: Int32,
        height: Int32,
        bitRate: Int,
        options: VideoEncoderOptions = .standard,
        onFrame: @escaping @Sendable (HostEncodedFrame) -> Void
    ) throws {
        self.onFrame = onFrame
        maxFramesInFlight = options.maxFramesInFlight
        var created: (VTCompressionSession, VideoCodec)?
        var lastStatus: OSStatus = noErr
        for codec in options.codecs {
            var specification: [CFString: Any] = [
                kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true
            ]
            if options.lowLatencyCodecs.contains(codec) {
                specification[kVTVideoEncoderSpecification_EnableLowLatencyRateControl] = true
            }
            var session: VTCompressionSession?
            lastStatus = VTCompressionSessionCreate(
                allocator: nil,
                width: width,
                height: height,
                codecType: codec.codecType,
                encoderSpecification: specification as CFDictionary,
                imageBufferAttributes: nil,
                compressedDataAllocator: nil,
                outputCallback: nil,
                refcon: nil,
                compressionSessionOut: &session
            )
            if lastStatus == noErr, let session {
                created = (session, codec)
                break
            }
        }
        guard let created else { throw VideoEncoderError.sessionCreationFailed(lastStatus) }
        session = created.0
        codec = created.1
        usesLowLatencyRateControl = options.lowLatencyCodecs.contains(created.1)
        usesAverageBitRate = usesLowLatencyRateControl || options.averageBitRateCodecs.contains(created.1)
        limitsDataRate = options.limitsDataRate
        configure(bitRate: bitRate)
        VTCompressionSessionPrepareToEncodeFrames(session)
    }

    deinit {
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        VTCompressionSessionInvalidate(session)
    }

    func requestKeyframe() {
        let generation = lock.withLock {
            keyframeRequested = true
            keyframeRequestGeneration += 1
            return keyframeRequestGeneration
        }
        scheduleKeyframeRefresh(generation: generation, attempt: 1)
    }

    var skippedFrameCount: Int {
        lock.withLock { skippedFrames }
    }

    func forgetLastFrame() {
        lock.withLock { lastPixelBuffer = nil }
    }

    private func scheduleKeyframeRefresh(generation: Int, attempt: Int) {
        refreshQueue.asyncAfter(deadline: .now() + EncoderConstants.keyframeRefreshDelay) { [weak self] in
            self?.refreshKeyframeIfIdle(generation: generation, attempt: attempt)
        }
    }

    private func refreshKeyframeIfIdle(generation: Int, attempt: Int) {
        let pixelBuffer: CVPixelBuffer? = lock.withLock {
            guard keyframeRequested, generation == keyframeRequestGeneration else { return nil }
            return lastPixelBuffer
        }
        guard let pixelBuffer else { return }
        guard !encode(pixelBuffer, captureTimestamp: DispatchTime.now().uptimeNanoseconds),
              attempt < EncoderConstants.keyframeRefreshAttempts else { return }
        scheduleKeyframeRefresh(generation: generation, attempt: attempt + 1)
    }

    func setBitRate(_ bitRate: Int) {
        VTSessionSetProperty(session, key: bitRateKey, value: bitRate as CFNumber)
        if limitsDataRate {
            VTSessionSetProperty(session, key: kVTCompressionPropertyKey_DataRateLimits, value: Self.dataRateLimits(bitRate: bitRate))
        }
    }

    func setFrameRate(_ frameRate: Int32) {
        VTSessionSetProperty(session, key: kVTCompressionPropertyKey_ExpectedFrameRate, value: frameRate as CFNumber)
    }

    @discardableResult
    func encode(_ pixelBuffer: CVPixelBuffer, captureTimestamp: UInt64) -> Bool {
        let accepted: (forceKeyframe: Bool, presentationTime: CMTime)? = lock.withLock {
            guard inFlight < maxFramesInFlight else {
                skippedFrames += 1
                return nil
            }
            inFlight += 1
            lastPixelBuffer = pixelBuffer
            defer { keyframeRequested = false }
            let presentation = timeline.presentationTime(forCapture: captureTimestamp)
            return (keyframeRequested, CMTime(value: CMTimeValue(presentation), timescale: EncoderConstants.presentationTimescale))
        }
        guard let (forceKeyframe, presentationTime) = accepted else { return false }

        let options: CFDictionary? = forceKeyframe ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
        let startedAt = DispatchTime.now().uptimeNanoseconds
        let codec = codec
        let status = VTCompressionSessionEncodeFrame(
            session,
            imageBuffer: pixelBuffer,
            presentationTimeStamp: presentationTime,
            duration: .invalid,
            frameProperties: options,
            infoFlagsOut: nil
        ) { [weak self] status, _, sampleBuffer in
            guard let self else { return }
            self.lock.withLock { self.inFlight -= 1 }
            guard status == noErr, let sampleBuffer else {
                if forceKeyframe { self.requestKeyframe() }
                return
            }
            let isKeyframe = Self.isKeyframe(sampleBuffer)
            guard let data = AnnexBConverter.convert(sampleBuffer, codec: codec, isKeyframe: isKeyframe) else { return }
            self.onFrame(HostEncodedFrame(
                data: data,
                isKeyframe: isKeyframe,
                captureTimestamp: captureTimestamp,
                encodeDuration: DispatchTime.now().uptimeNanoseconds - startedAt
            ))
        }
        if status != noErr {
            lock.withLock { inFlight -= 1 }
        }
        return status == noErr
    }

    private func configure(bitRate: Int) {
        var properties: [CFString: Any] = [
            kVTCompressionPropertyKey_RealTime: true,
            kVTCompressionPropertyKey_AllowFrameReordering: false,
            kVTCompressionPropertyKey_ExpectedFrameRate: EncoderConstants.frameRate,
            bitRateKey: bitRate,
            kVTCompressionPropertyKey_MaxKeyFrameInterval: EncoderConstants.keyFrameIntervalFrames,
            kVTCompressionPropertyKey_MaximizePowerEfficiency: false,
            kVTCompressionPropertyKey_ProfileLevel: codec.profileLevel
        ]
        if limitsDataRate {
            properties[kVTCompressionPropertyKey_DataRateLimits] = Self.dataRateLimits(bitRate: bitRate)
        }
        for (key, value) in properties {
            let status = VTSessionSetProperty(session, key: key, value: value as CFTypeRef)
            if status != noErr {
                NSLog("SidePane: encoder property %@ rejected (%d)", key as String, status)
            }
        }
    }

    private static func dataRateLimits(bitRate: Int) -> CFArray {
        let bytesPerWindow = Double(bitRate) / 8 * EncoderConstants.dataRateLimitWindow * EncoderConstants.dataRateLimitHeadroom
        return [bytesPerWindow, EncoderConstants.dataRateLimitWindow] as CFArray
    }

    private var bitRateKey: CFString {
        usesAverageBitRate ? kVTCompressionPropertyKey_AverageBitRate : kVTCompressionPropertyKey_ConstantBitRate
    }

    private static func isKeyframe(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[CFString: Any]],
              let first = attachments.first else { return true }
        return !(first[kCMSampleAttachmentKey_NotSync] as? Bool ?? false)
    }
}
