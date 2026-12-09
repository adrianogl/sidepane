import CoreMedia
import Foundation
import SidePaneKit

final class VideoPipeline: @unchecked Sendable {
    let source: VideoSource
    private let encoder: VideoEncoder
    private let lock = NSLock()
    private var lifecycle: Task<Void, Never>?
    private var isRunning = false

    var videoSize: VideoSize {
        VideoSize(width: UInt16(clamping: source.pixelWidth), height: UInt16(clamping: source.pixelHeight))
    }

    init(source: VideoSource, onFrame: @escaping @Sendable (HostEncodedFrame) -> Void) throws {
        self.source = source
        encoder = try VideoEncoder(
            width: Int32(source.pixelWidth),
            height: Int32(source.pixelHeight),
            bitRate: EncoderConstants.lanBitRate,
            onFrame: onFrame
        )
        NSLog("SidePane: encoder ready codec=%@ size=%dx%d", String(describing: encoder.codec), source.pixelWidth, source.pixelHeight)
    }

    func start() {
        let source = source
        let encoder = encoder
        enqueue(running: true) {
            encoder.requestKeyframe()
            do {
                try await source.start { pixelBuffer, captureTimestamp in
                    encoder.encode(pixelBuffer, captureTimestamp: captureTimestamp)
                }
            } catch {
                NSLog("SidePane: video source failed: %@", String(describing: error))
            }
        }
    }

    func stop() {
        let source = source
        encoder.forgetLastFrame()
        enqueue(running: false) {
            await source.stop()
        }
    }

    func apply(profile: BitrateProfile, quality: QualityLadder = QualityLadder(), mode: VideoQualityMode) {
        let target = profile.target(at: quality, mode: mode)
        let frameRate = target.frameRate
        encoder.setBitRate(target.bitRate)
        encoder.setFrameRate(frameRate)
        let source = source
        lock.withLock {
            let previous = lifecycle
            lifecycle = Task {
                await previous?.value
                await source.setFrameRate(frameRate)
            }
        }
    }

    var encoderSkippedFrames: Int {
        encoder.skippedFrameCount
    }

    func requestKeyframe() {
        encoder.requestKeyframe()
    }

    private func enqueue(running: Bool, _ operation: @escaping @Sendable () async -> Void) {
        lock.withLock {
            guard isRunning != running else { return }
            isRunning = running
            let previous = lifecycle
            lifecycle = Task {
                await previous?.value
                await operation()
            }
        }
    }
}
