import CoreMedia
import Foundation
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

    init(width: Int32, height: Int32, bitRate: Int, onFrame: @escaping @Sendable (HostEncodedFrame) -> Void) throws {
        self.onFrame = onFrame
        var created: (VTCompressionSession, VideoCodec)?
        var lastStatus: OSStatus = noErr
        for codec in [VideoCodec.hevc, .h264] {
            let specification: [CFString: Any] = [
                kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
                kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true
            ]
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
        configure(bitRate: bitRate)
        VTCompressionSessionPrepareToEncodeFrames(session)
    }

    deinit {
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        VTCompressionSessionInvalidate(session)
    }

    func requestKeyframe() {
        lock.withLock { keyframeRequested = true }
    }

    func setBitRate(_ bitRate: Int) {
        VTSessionSetProperty(session, key: kVTCompressionPropertyKey_AverageBitRate, value: bitRate as CFNumber)
    }

    func encode(_ pixelBuffer: CVPixelBuffer, presentationTime: CMTime, captureTimestamp: UInt64) {
        let forceKeyframe: Bool? = lock.withLock {
            guard inFlight == 0 else { return nil }
            inFlight += 1
            defer { keyframeRequested = false }
            return keyframeRequested
        }
        guard let forceKeyframe else { return }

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
    }

    private func configure(bitRate: Int) {
        let properties: [CFString: Any] = [
            kVTCompressionPropertyKey_RealTime: true,
            kVTCompressionPropertyKey_AllowFrameReordering: false,
            kVTCompressionPropertyKey_ExpectedFrameRate: EncoderConstants.frameRate,
            kVTCompressionPropertyKey_AverageBitRate: bitRate,
            kVTCompressionPropertyKey_MaxKeyFrameInterval: EncoderConstants.keyFrameIntervalFrames,
            kVTCompressionPropertyKey_MaximizePowerEfficiency: false,
            kVTCompressionPropertyKey_ProfileLevel: codec == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel
        ]
        for (key, value) in properties {
            let status = VTSessionSetProperty(session, key: key, value: value as CFTypeRef)
            if status != noErr {
                NSLog("SidePane: encoder property %@ rejected (%d)", key as String, status)
            }
        }
    }

    private static func isKeyframe(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[CFString: Any]],
              let first = attachments.first else { return true }
        return !(first[kCMSampleAttachmentKey_NotSync] as? Bool ?? false)
    }
}
