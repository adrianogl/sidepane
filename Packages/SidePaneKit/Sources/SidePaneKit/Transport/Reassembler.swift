import Foundation

public struct Reassembler: Sendable {
    private let maxPayload: Int
    private var partials: [UInt32: PartialFrame] = [:]
    private var lastDeliveredFrameID: UInt32?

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
        guard header.fragmentIndex < header.fragmentCount,
              header.fragmentCount <= WireConstants.maxFragmentsPerFrame,
              hasValidLength(header, payloadCount: payload.count) else { return [] }

        var events: [ReassemblyEvent] = []
        var index = partials.index(forKey: frameID)
        if index == nil {
            events += evictOldestIfFull()
            partials[frameID] = PartialFrame(firstSeen: now, header: header, maxPayload: maxPayload)
            index = partials.index(forKey: frameID)
        }
        guard let index, partials.values[index].store(header, payload: payload) == true else { return events }
        var partial = partials.remove(at: index).value

        events += discardIncomplete(olderThan: frameID)
        lastDeliveredFrameID = frameID
        events.append(.frame(partial.takeFrame(frameID: frameID)))
        return events
    }

    public mutating func expire(now: ContinuousClock.Instant) -> [ReassemblyEvent] {
        let expiredIDs = partials
            .filter { now - $0.value.firstSeen > WireConstants.frameExpiry }
            .keys
            .sorted()
        for frameID in expiredIDs {
            partials[frameID] = nil
        }
        return expiredIDs.map { .lost(frameID: $0) }
    }

    private func hasValidLength(_ header: VideoPacketHeader, payloadCount: Int) -> Bool {
        guard header.fragmentIndex == header.fragmentCount - 1 else { return payloadCount == maxPayload }
        return payloadCount <= maxPayload
    }

    private mutating func discardIncomplete(olderThan frameID: UInt32) -> [ReassemblyEvent] {
        let staleIDs = partials.keys.filter { $0 < frameID }.sorted()
        for staleID in staleIDs {
            partials[staleID] = nil
        }
        return staleIDs.map { .lost(frameID: $0) }
    }

    private mutating func evictOldestIfFull() -> [ReassemblyEvent] {
        guard partials.count >= WireConstants.maxInFlightFrames, let oldestID = partials.keys.min() else { return [] }
        partials[oldestID] = nil
        return [.lost(frameID: oldestID)]
    }
}
