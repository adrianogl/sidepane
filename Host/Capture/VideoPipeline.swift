import CoreMedia
import Foundation

final class VideoPipeline: @unchecked Sendable {
    let source: VideoSource
    private let encoder: VideoEncoder
    private let lock = NSLock()
    private var lifecycle: Task<Void, Never>?
    private var isRunning = false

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
                    encoder.encode(
                        pixelBuffer,
                        presentationTime: CMTime(value: CMTimeValue(captureTimestamp), timescale: 1_000_000_000),
                        captureTimestamp: captureTimestamp
                    )
                }
            } catch {
                NSLog("SidePane: video source failed: %@", String(describing: error))
            }
        }
    }

    func stop() {
        let source = source
        enqueue(running: false) {
            await source.stop()
        }
    }

    func apply(profile: BitrateProfile, isDegraded: Bool = false) {
        let frameRate = profile.frameRate(isDegraded: isDegraded)
        encoder.setBitRate(profile.bitRate)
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
