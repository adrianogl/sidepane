import CoreMedia
import Foundation
import VideoToolbox

final class CameraEncoder: @unchecked Sendable {
    private let onFrame: @Sendable (CameraEncodedFrame) -> Void
    private let onFailure: @Sendable () -> Void
    private let lock = NSLock()
    private let cropper = CameraCropper()
    private var session: VTCompressionSession?
    private var width: Int32
    private var height: Int32
    private var keyframeRequested = true
    private var inFlight = 0

    init(onFrame: @escaping @Sendable (CameraEncodedFrame) -> Void, onFailure: @escaping @Sendable () -> Void) throws {
        self.onFrame = onFrame
        self.onFailure = onFailure
        width = CameraConstants.width
        height = CameraConstants.height
        session = try Self.makeSession(width: width, height: height)
    }

    deinit {
        invalidate()
    }

    func requestKeyframe() {
        lock.withLock { keyframeRequested = true }
    }

    func invalidate() {
        guard let session else { return }
        VTCompressionSessionCompleteFrames(session, untilPresentationTimeStamp: .invalid)
        VTCompressionSessionInvalidate(session)
        self.session = nil
    }

    func encode(_ sampleBuffer: CMSampleBuffer) {
        guard let captured = CMSampleBufferGetImageBuffer(sampleBuffer), let pixelBuffer = cropper.landscape(captured) else { return }
        let bufferWidth = Int32(CVPixelBufferGetWidth(pixelBuffer))
        let bufferHeight = Int32(CVPixelBufferGetHeight(pixelBuffer))
        if bufferWidth != width || bufferHeight != height {
            invalidate()
            width = bufferWidth
            height = bufferHeight
            requestKeyframe()
        }
        if session == nil {
            do {
                session = try Self.makeSession(width: width, height: height)
            } catch {
                NSLog("SidePane: camera encoder failed: %@", String(describing: error))
                onFailure()
                return
            }
        }
        guard let session else { return }
        let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let captureTimestamp = presentationTime.isNumeric
            ? UInt64(max(presentationTime.seconds, 0) * CameraConstants.nanosecondsPerSecond)
            : DispatchTime.now().uptimeNanoseconds
        let forceKeyframe: Bool? = lock.withLock {
            guard inFlight < CameraConstants.maxFramesInFlight else { return nil }
            inFlight += 1
            defer { keyframeRequested = false }
            return keyframeRequested
        }
        guard let forceKeyframe else { return }
        let options: CFDictionary? = forceKeyframe ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
        let status = VTCompressionSessionEncodeFrame(
            session,
            imageBuffer: pixelBuffer,
            presentationTimeStamp: presentationTime,
            duration: .invalid,
            frameProperties: options,
            infoFlagsOut: nil
        ) { [weak self] status, _, encoded in
            guard let self else { return }
            self.lock.withLock { self.inFlight -= 1 }
            guard status == noErr, let encoded else {
                if forceKeyframe { self.requestKeyframe() }
                return
            }
            let isKeyframe = Self.isKeyframe(encoded)
            guard let data = Self.payload(of: encoded, isKeyframe: isKeyframe) else {
                self.requestKeyframe()
                return
            }
            self.onFrame(CameraEncodedFrame(data: data, isKeyframe: isKeyframe, captureTimestamp: captureTimestamp))
        }
        guard status != noErr else { return }
        lock.withLock {
            inFlight -= 1
            if forceKeyframe { keyframeRequested = true }
        }
    }

    private static func makeSession(width: Int32, height: Int32) throws -> VTCompressionSession {
        var lastStatus: OSStatus = noErr
        for lowLatency in [true, false] {
            var specification: [CFString: Any] = [
                kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true
            ]
            if lowLatency {
                specification[kVTVideoEncoderSpecification_EnableLowLatencyRateControl] = true
            }
            var session: VTCompressionSession?
            lastStatus = VTCompressionSessionCreate(
                allocator: nil,
                width: width,
                height: height,
                codecType: kCMVideoCodecType_HEVC,
                encoderSpecification: specification as CFDictionary,
                imageBufferAttributes: nil,
                compressedDataAllocator: nil,
                outputCallback: nil,
                refcon: nil,
                compressionSessionOut: &session
            )
            guard lastStatus == noErr, let session else { continue }
            configure(session)
            VTCompressionSessionPrepareToEncodeFrames(session)
            NSLog("SidePane: camera encoder ready %dx%d low_latency=%d", width, height, lowLatency ? 1 : 0)
            return session
        }
        throw CameraError.encoderUnavailable(lastStatus)
    }

    private static func configure(_ session: VTCompressionSession) {
        let properties: [CFString: Any] = [
            kVTCompressionPropertyKey_RealTime: true,
            kVTCompressionPropertyKey_AllowFrameReordering: false,
            kVTCompressionPropertyKey_ExpectedFrameRate: CameraConstants.frameRate,
            kVTCompressionPropertyKey_AverageBitRate: CameraConstants.bitRate,
            kVTCompressionPropertyKey_MaxKeyFrameInterval: CameraConstants.keyFrameIntervalFrames,
            kVTCompressionPropertyKey_MaximizePowerEfficiency: false,
            kVTCompressionPropertyKey_ProfileLevel: kVTProfileLevel_HEVC_Main_AutoLevel
        ]
        for (key, value) in properties {
            let status = VTSessionSetProperty(session, key: key, value: value as CFTypeRef)
            if status != noErr {
                NSLog("SidePane: camera encoder property %@ rejected (%d)", key as String, status)
            }
        }
    }

    private static func isKeyframe(_ sampleBuffer: CMSampleBuffer) -> Bool {
        guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[CFString: Any]],
              let first = attachments.first else { return true }
        return !(first[kCMSampleAttachmentKey_NotSync] as? Bool ?? false)
    }

    private static func payload(of sampleBuffer: CMSampleBuffer, isKeyframe: Bool) -> Data? {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return nil }
        var output = Data()
        if isKeyframe {
            guard let parameterSets = parameterSets(of: sampleBuffer) else { return nil }
            for set in parameterSets {
                withUnsafeBytes(of: UInt32(set.count).bigEndian) { output.append(contentsOf: $0) }
                output.append(set)
            }
        }
        let length = CMBlockBufferGetDataLength(blockBuffer)
        guard length > 0 else { return nil }
        var block = Data(count: length)
        let status = block.withUnsafeMutableBytes { buffer -> OSStatus in
            guard let base = buffer.baseAddress else { return kCMBlockBufferBadPointerParameterErr }
            return CMBlockBufferCopyDataBytes(blockBuffer, atOffset: 0, dataLength: length, destination: base)
        }
        guard status == kCMBlockBufferNoErr else { return nil }
        output.append(block)
        return output
    }

    private static func parameterSets(of sampleBuffer: CMSampleBuffer) -> [Data]? {
        guard let format = CMSampleBufferGetFormatDescription(sampleBuffer) else { return nil }
        var count = 0
        var headerLength: Int32 = 0
        guard CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(
            format,
            parameterSetIndex: 0,
            parameterSetPointerOut: nil,
            parameterSetSizeOut: nil,
            parameterSetCountOut: &count,
            nalUnitHeaderLengthOut: &headerLength
        ) == noErr, headerLength == Int32(CameraConstants.nalLengthSize), count > 0 else { return nil }
        var sets: [Data] = []
        for index in 0..<count {
            var pointer: UnsafePointer<UInt8>?
            var size = 0
            guard CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(
                format,
                parameterSetIndex: index,
                parameterSetPointerOut: &pointer,
                parameterSetSizeOut: &size,
                parameterSetCountOut: nil,
                nalUnitHeaderLengthOut: nil
            ) == noErr, let pointer else { return nil }
            sets.append(Data(bytes: pointer, count: size))
        }
        return sets
    }
}
