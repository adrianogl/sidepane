import CoreGraphics
import CoreMedia
import Foundation

final class EncodeDump: @unchecked Sendable {
    private let output: FileHandle
    private let lock = NSLock()
    private var frames = 0
    private var keyframes = 0
    private var bytes = 0
    private var encodeDurations: [UInt64] = []
    private var capturer: DisplayCapturer?
    private var encoder: VideoEncoder?

    init(path: String) {
        FileManager.default.createFile(atPath: path, contents: nil)
        output = FileHandle(forWritingAtPath: path)!
    }

    func run(displayID: CGDirectDisplayID, seconds: Double, report: URL) {
        let width = Int(CGDisplayPixelsWide(displayID)) * 2
        let height = Int(CGDisplayPixelsHigh(displayID)) * 2
        do {
            let encoder = try VideoEncoder(width: Int32(width), height: Int32(height), bitRate: EncoderConstants.lanBitRate) { [weak self] frame in
                self?.record(frame)
            }
            self.encoder = encoder
            let capturer = DisplayCapturer(displayID: displayID, pixelWidth: width, pixelHeight: height)
            self.capturer = capturer
            Task {
                do {
                    try await capturer.start { pixelBuffer, timestamp in
                        encoder.encode(pixelBuffer, presentationTime: CMTime(value: CMTimeValue(timestamp), timescale: 1_000_000_000), captureTimestamp: timestamp)
                    }
                } catch {
                    self.finish(report: report, extra: "capture error: \(error)")
                    return
                }
                try? await Task.sleep(for: .seconds(seconds))
                await capturer.stop()
                self.finish(report: report, extra: "codec=\(encoder.codec) size=\(width)x\(height)")
            }
        } catch {
            finish(report: report, extra: "encoder error: \(error)")
        }
    }

    private func record(_ frame: HostEncodedFrame) {
        lock.withLock {
            output.write(frame.data)
            frames += 1
            bytes += frame.data.count
            if frame.isKeyframe { keyframes += 1 }
            encodeDurations.append(frame.encodeDuration)
        }
    }

    private func finish(report: URL, extra: String) {
        let summary = lock.withLock { () -> String in
            let sorted = encodeDurations.sorted()
            let p50 = sorted.isEmpty ? 0 : sorted[sorted.count / 2]
            let p95 = sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, sorted.count * 95 / 100)]
            return "\(extra) frames=\(frames) keyframes=\(keyframes) bytes=\(bytes) encode_p50_us=\(p50 / 1000) encode_p95_us=\(p95 / 1000)"
        }
        try? output.close()
        try? summary.write(to: report, atomically: true, encoding: .utf8)
        exit(0)
    }
}
