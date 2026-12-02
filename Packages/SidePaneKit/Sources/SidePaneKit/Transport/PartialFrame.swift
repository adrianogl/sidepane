import Foundation

struct PartialFrame: Sendable {
    let firstSeen: ContinuousClock.Instant
    let fragmentCount: UInt16
    let isKeyframe: Bool
    let captureTimestamp: UInt64
    private(set) var lastSeen: ContinuousClock.Instant
    var lastNackAt: ContinuousClock.Instant?
    private var highestIndex = -1
    private let maxPayload: Int
    private var buffer: Data
    private var received: FragmentSet
    private var lastFragmentLength = 0

    init(firstSeen: ContinuousClock.Instant, header: VideoPacketHeader, maxPayload: Int) {
        self.firstSeen = firstSeen
        self.fragmentCount = header.fragmentCount
        self.isKeyframe = header.isKeyframe
        self.captureTimestamp = header.captureTimestamp
        lastSeen = firstSeen
        self.maxPayload = maxPayload
        buffer = Data(count: Int(header.fragmentCount) * maxPayload)
        received = FragmentSet(capacity: Int(header.fragmentCount))
    }

    mutating func store(_ header: VideoPacketHeader, payload: UnsafeRawBufferPointer, now: ContinuousClock.Instant) -> Bool? {
        let fragmentIndex = header.fragmentIndex
        guard header.fragmentCount == fragmentCount, !received.contains(Int(fragmentIndex)) else { return nil }
        if payload.count > 0 {
            let offset = Int(fragmentIndex) * maxPayload
            buffer.withUnsafeMutableBytes { bytes in
                UnsafeMutableRawBufferPointer(rebasing: bytes[offset..<offset + payload.count]).copyMemory(from: payload)
            }
        }
        if fragmentIndex == fragmentCount - 1 {
            lastFragmentLength = payload.count
        }
        received.insert(Int(fragmentIndex))
        lastSeen = now
        highestIndex = max(highestIndex, Int(fragmentIndex))
        return received.count == Int(fragmentCount)
    }

    func missingFragments(includingTail: Bool, limit: Int) -> [UInt16] {
        let end = includingTail ? Int(fragmentCount) : highestIndex
        guard end > 0 else { return [] }
        var missing: [UInt16] = []
        for index in 0..<end where !received.contains(index) {
            missing.append(UInt16(index))
            if missing.count == limit { break }
        }
        return missing
    }

    mutating func takeFrame(frameID: UInt32) -> EncodedFrame {
        var data = Data()
        swap(&data, &buffer)
        data.count = (Int(fragmentCount) - 1) * maxPayload + lastFragmentLength
        return EncodedFrame(frameID: frameID, captureTimestamp: captureTimestamp, isKeyframe: isKeyframe, data: data)
    }
}
