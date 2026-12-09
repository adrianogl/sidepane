import CoreVideo
import Foundation

final class EncoderBenchmark: @unchecked Sendable {
    private struct Variant {
        let name: String
        let options: VideoEncoderOptions
    }

    private let lock = NSLock()
    private var durations: [UInt64] = []
    private var bytes = 0
    private var offered = 0
    private var accepted = 0

    func run(width: Int, height: Int, seconds: Double, report: URL) {
        let variants = [
            Variant(name: "hevc taxa constante", options: VideoEncoderOptions(averageBitRateCodecs: [], limitsDataRate: false)),
            Variant(name: "hevc padrao (taxa media + teto)", options: .standard),
        ]
        Task {
            var lines = ["size=\(width)x\(height) seconds=\(seconds)"]
            for variant in variants {
                lines.append(await measure(variant, width: width, height: height, seconds: seconds))
            }
            let frames = await collectFrames(width: width, height: height)
            lines.append("vazao sem limite de 60 fps, \(frames.count) quadros distintos:")
            for variant in variants {
                lines.append(burst(variant, frames: frames, width: width, height: height))
            }
            try? lines.joined(separator: "\n").write(to: report, atomically: true, encoding: .utf8)
            exit(0)
        }
    }

    private func collectFrames(width: Int, height: Int) async -> [CVPixelBuffer] {
        let source = SyntheticFrameSource(pixelWidth: width, pixelHeight: height)
        let collected = FrameBox()
        try? await source.start { pixelBuffer, _ in
            collected.append(pixelBuffer)
        }
        try? await Task.sleep(for: .milliseconds(400))
        await source.stop()
        return collected.frames
    }

    private func burst(_ variant: Variant, frames: [CVPixelBuffer], width: Int, height: Int) -> String {
        guard !frames.isEmpty else { return "\(variant.name): sem quadros" }
        lock.withLock { durations = [] }
        guard let encoder = try? VideoEncoder(width: Int32(width), height: Int32(height), bitRate: EncoderConstants.lanBitRate, options: variant.options, onFrame: { [weak self] frame in
            self?.lock.withLock { self?.durations.append(frame.encodeDuration) }
        }) else { return "\(variant.name): erro" }
        let started = DispatchTime.now().uptimeNanoseconds
        let window: UInt64 = 2_000_000_000
        var index = 0
        while DispatchTime.now().uptimeNanoseconds - started < window {
            if encoder.encode(frames[index % frames.count], captureTimestamp: DispatchTime.now().uptimeNanoseconds) {
                index += 1
            } else {
                usleep(100)
            }
        }
        usleep(300_000)
        return lock.withLock {
            let sorted = durations.sorted()
            let p50 = sorted.isEmpty ? 0 : sorted[sorted.count / 2]
            return "\(variant.name): \(String(format: "%.0f", Double(durations.count) / 2)) quadros/s p50_ms=\(String(format: "%.1f", Double(p50) / 1e6))"
        }
    }

    private func measure(_ variant: Variant, width: Int, height: Int, seconds: Double) async -> String {
        lock.withLock {
            durations = []
            bytes = 0
            offered = 0
            accepted = 0
        }
        let encoder: VideoEncoder
        do {
            encoder = try VideoEncoder(width: Int32(width), height: Int32(height), bitRate: EncoderConstants.lanBitRate, options: variant.options) { [weak self] frame in
                self?.lock.withLock {
                    self?.durations.append(frame.encodeDuration)
                    self?.bytes += frame.data.count
                }
            }
        } catch {
            return "\(variant.name): erro \(error)"
        }
        let source = SyntheticFrameSource(pixelWidth: width, pixelHeight: height)
        do {
            try await source.start { [weak self] pixelBuffer, timestamp in
                let ok = encoder.encode(pixelBuffer, captureTimestamp: timestamp)
                self?.lock.withLock {
                    self?.offered += 1
                    if ok { self?.accepted += 1 }
                }
            }
        } catch {
            return "\(variant.name): erro fonte \(error)"
        }
        try? await Task.sleep(for: .seconds(seconds))
        await source.stop()
        try? await Task.sleep(for: .milliseconds(300))
        return lock.withLock {
            let sorted = durations.sorted()
            let p50 = sorted.isEmpty ? 0 : sorted[sorted.count / 2]
            let p95 = sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, sorted.count * 95 / 100)]
            let mbps = Double(bytes) * 8 / seconds / 1_000_000
            return "\(variant.name) codec=\(encoder.codec) ll=\(encoder.usesLowLatencyRateControl): oferecidos=\(offered) aceitos=\(accepted) codificados=\(durations.count) p50_ms=\(String(format: "%.1f", Double(p50) / 1e6)) p95_ms=\(String(format: "%.1f", Double(p95) / 1e6)) mbps=\(String(format: "%.1f", mbps))"
        }
    }
}

private final class FrameBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [CVPixelBuffer] = []

    var frames: [CVPixelBuffer] { lock.withLock { stored } }

    func append(_ frame: CVPixelBuffer) {
        lock.withLock {
            guard stored.count < 12 else { return }
            stored.append(frame)
        }
    }
}
