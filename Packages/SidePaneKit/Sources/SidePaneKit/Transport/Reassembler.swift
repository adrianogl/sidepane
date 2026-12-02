import Foundation

public struct Reassembler: Sendable {
    private let maxPayload: Int
    private var partials: [UInt32: PartialFrame] = [:]
    private var completed: [UInt32: CompletedFrame] = [:]
    private var absentNackedAt: [UInt32: ContinuousClock.Instant] = [:]
    private var lastDeliveredFrameID: UInt32?
    private var newestFrameID: UInt32?

    public init(maxPayload: Int = WireConstants.maxVideoPayload) {
        self.maxPayload = maxPayload
    }

    public mutating func ingest(_ packet: VideoPacket, now: ContinuousClock.Instant) -> [ReassemblyEvent] {
        packet.payload.withUnsafeBytes { payload in
            ingest(header: packet.header, payload: payload, now: now)
        }
    }

    mutating func ingest(header: VideoPacketHeader, payload: UnsafeRawBufferPointer, now: ContinuousClock.Instant) -> [ReassemblyEvent] {
        let frameID = header.frameID
        if let lastDeliveredFrameID, frameID <= lastDeliveredFrameID { return [] }
        guard completed[frameID] == nil,
              header.fragmentIndex < header.fragmentCount,
              header.fragmentCount <= WireConstants.maxFragmentsPerFrame,
              hasValidLength(header, payloadCount: payload.count) else { return [] }

        var events: [ReassemblyEvent] = []
        if partials[frameID] == nil {
            events += evictWhileFull()
            if let lastDeliveredFrameID, frameID <= lastDeliveredFrameID { return events }
            partials[frameID] = PartialFrame(firstSeen: now, header: header, maxPayload: maxPayload)
            absentNackedAt[frameID] = nil
            newestFrameID = max(newestFrameID ?? frameID, frameID)
        }
        guard partials[frameID]?.store(header, payload: payload, now: now) == true,
              var partial = partials.removeValue(forKey: frameID) else { return events }
        completed[frameID] = CompletedFrame(firstSeen: partial.firstSeen, frame: partial.takeFrame(frameID: frameID))
        events += deliverReady()
        return events
    }

    public mutating func expire(now: ContinuousClock.Instant) -> [ReassemblyEvent] {
        var events: [ReassemblyEvent] = []
        while let head = headFrameID, isOverdue(head, now: now) {
            events += dropHead(head)
        }
        events += nacks(now: now)
        return events
    }

    private var headFrameID: UInt32? {
        if let lastDeliveredFrameID { return lastDeliveredFrameID &+ 1 }
        return partials.keys.min().map { partialHead in completed.keys.min().map { min($0, partialHead) } ?? partialHead }
            ?? completed.keys.min()
    }

    private func isOverdue(_ frameID: UInt32, now: ContinuousClock.Instant) -> Bool {
        if let partial = partials[frameID] {
            return now - partial.firstSeen > WireConstants.frameExpiry
        }
        guard let waitingSince = oldestFirstSeen(after: frameID) else { return false }
        return now - waitingSince > WireConstants.frameExpiry
    }

    private func oldestFirstSeen(after frameID: UInt32) -> ContinuousClock.Instant? {
        let partialTimes = partials.lazy.filter { $0.key > frameID }.map(\.value.firstSeen)
        let completedTimes = completed.lazy.filter { $0.key > frameID }.map(\.value.firstSeen)
        return (Array(partialTimes) + Array(completedTimes)).min()
    }

    private mutating func dropHead(_ head: UInt32) -> [ReassemblyEvent] {
        partials[head] = nil
        absentNackedAt = absentNackedAt.filter { $0.key > head }
        lastDeliveredFrameID = head
        return [.lost(frameID: head)] + deliverReady()
    }

    private mutating func deliverReady() -> [ReassemblyEvent] {
        var events: [ReassemblyEvent] = []
        while let head = headFrameID, let done = completed.removeValue(forKey: head) {
            lastDeliveredFrameID = head
            events.append(.frame(done.frame))
        }
        return events
    }

    private mutating func evictWhileFull() -> [ReassemblyEvent] {
        var events: [ReassemblyEvent] = []
        while partials.count + completed.count >= WireConstants.maxInFlightFrames, let head = headFrameID {
            events += dropHead(head)
        }
        return events
    }

    private mutating func nacks(now: ContinuousClock.Instant) -> [ReassemblyEvent] {
        guard let head = headFrameID, let newest = newestFrameID, newest >= head,
              newest - head < UInt32(WireConstants.maxInFlightFrames) else { return [] }
        var events: [ReassemblyEvent] = []
        for frameID in head...newest where completed[frameID] == nil {
            if var partial = partials[frameID] {
                guard partial.lastNackAt.map({ now - $0 >= WireConstants.nackRetryInterval }) ?? true else { continue }
                let tailIsDue = frameID < newest || now - partial.lastSeen >= WireConstants.nackTailDelay
                let missing = partial.missingFragments(includingTail: tailIsDue, limit: WireConstants.maxNackFragments)
                guard !missing.isEmpty else { continue }
                partial.lastNackAt = now
                partials[frameID] = partial
                events.append(.nack(frameID: frameID, fragments: missing))
            } else if frameID < newest {
                guard absentNackedAt[frameID].map({ now - $0 >= WireConstants.nackRetryInterval }) ?? true else { continue }
                absentNackedAt[frameID] = now
                events.append(.nack(frameID: frameID, fragments: []))
            }
        }
        return events
    }

    private func hasValidLength(_ header: VideoPacketHeader, payloadCount: Int) -> Bool {
        guard header.fragmentIndex == header.fragmentCount - 1 else { return payloadCount == maxPayload }
        return payloadCount <= maxPayload
    }
}
