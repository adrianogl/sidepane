import Testing
@testable import SidePaneKit

struct AudioFrameSlicerTests {
    private let t0: UInt64 = 1_000_000_000
    private let nanosecondsPerSample: UInt64 = 1_000_000_000 / 48_000

    @Test func twoBlocksOf256GiveOneFrameAtFirstTimestamp() {
        var slicer = AudioFrameSlicer()
        let first = [Float](repeating: 0.1, count: 256)
        let second = [Float](repeating: 0.2, count: 256)
        #expect(slicer.append(first, timestamp: t0).isEmpty)
        let frames = slicer.append(second, timestamp: t0 + 256 * 1_000_000_000 / 48_000)
        #expect(frames.count == 1)
        #expect(frames[0].timestamp == t0)
        #expect(frames[0].samples.count == 480)
        #expect(Array(frames[0].samples[0..<256]) == first)
        #expect(Array(frames[0].samples[256..<480]) == [Float](repeating: 0.2, count: 224))
        #expect(slicer.pendingCount == 32)
    }

    @Test func nextFrameStartsTenMillisecondsLater() {
        var slicer = AudioFrameSlicer()
        var frames: [AudioFrame] = []
        for block in 0..<4 {
            let timestamp = t0 + UInt64(block * 256) * 1_000_000_000 / 48_000
            frames += slicer.append([Float](repeating: 0, count: 256), timestamp: timestamp)
        }
        #expect(frames.count == 2)
        #expect(frames[0].timestamp == t0)
        #expect(frames[1].timestamp == t0 + 10_000_000)
        #expect(slicer.pendingCount == 64)
    }

    @Test func largeBlockSplitsIntoSeveralFrames() {
        var slicer = AudioFrameSlicer()
        let frames = slicer.append([Float](repeating: 1, count: 1_000), timestamp: t0)
        #expect(frames.map(\.timestamp) == [t0, t0 + 10_000_000])
        #expect(slicer.pendingCount == 40)
    }

    @Test func resetDropsPendingSamples() {
        var slicer = AudioFrameSlicer()
        _ = slicer.append([Float](repeating: 1, count: 100), timestamp: t0)
        slicer.reset()
        #expect(slicer.pendingCount == 0)
        let frames = slicer.append([Float](repeating: 1, count: 480), timestamp: t0 + 50_000_000)
        #expect(frames.map(\.timestamp) == [t0 + 50_000_000])
    }

    @Test func emptyBlockIsIgnored() {
        var slicer = AudioFrameSlicer()
        #expect(slicer.append([Float](), timestamp: t0).isEmpty)
        #expect(slicer.pendingCount == 0)
    }
}
