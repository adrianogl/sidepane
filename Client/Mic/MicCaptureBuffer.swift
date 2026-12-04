struct MicCaptureBuffer {
    var samples: [Float]
    var count = 0
    var firstTimestamp: UInt64 = 0
    var inputLatency: UInt64 = 0
    var droppedSamples = 0
    var largestBlock = 0

    init(capacity: Int) {
        samples = [Float](repeating: 0, count: capacity)
    }

    mutating func append(_ source: UnsafePointer<Float>, frames: Int, stride: Int, hostTime: UInt64) {
        largestBlock = max(largestBlock, frames)
        if count == 0 {
            firstTimestamp = hostTime > inputLatency ? hostTime - inputLatency : 0
        }
        let room = min(frames, samples.count - count)
        droppedSamples += frames - room
        guard room > 0 else { return }
        let start = count
        samples.withUnsafeMutableBufferPointer { destination in
            for index in 0..<room {
                destination[start + index] = source[index * stride]
            }
        }
        count += room
    }
}
