import CryptoKit
import Foundation
import Testing
@testable import SidePaneKit

private let pFrameSize = 85_000
private let keyframeSize = 450_000
#if DEBUG
private let iterations = 5
private let warmupIterations = 1
#else
private let iterations = 300
private let warmupIterations = 20
#endif

private func randomFrame(id: UInt32, size: Int, isKeyframe: Bool) -> EncodedFrame {
    var generator = SystemRandomNumberGenerator()
    let bytes = (0..<size).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
    return EncodedFrame(frameID: id, captureTimestamp: UInt64(id) &* 16_666_667, isKeyframe: isKeyframe, data: Data(bytes))
}

private func reframed(_ frame: EncodedFrame, id: UInt32) -> EncodedFrame {
    EncodedFrame(frameID: id, captureTimestamp: frame.captureTimestamp, isKeyframe: frame.isKeyframe, data: frame.data)
}

private func averageMicroseconds(_ body: (UInt32) throws -> Void) rethrows -> Double {
    for id in 0..<UInt32(warmupIterations) {
        try body(id)
    }
    let clock = ContinuousClock()
    let elapsed = try clock.measure {
        for id in UInt32(warmupIterations)..<UInt32(warmupIterations + iterations) {
            try body(id)
        }
    }
    let components = elapsed.components
    let microseconds = Double(components.seconds) * 1_000_000 + Double(components.attoseconds) / 1_000_000_000_000
    return microseconds / Double(iterations)
}

private func report(_ label: String, measured: Double, budget: Double) {
    print("[perf] \(label): \(String(format: "%.1f", measured)) µs/frame (budget \(Int(budget)) µs)")
    #if !DEBUG
    #expect(measured < budget, "\(label) took \(measured) µs, budget \(budget) µs")
    #endif
}

private func fastFullPath(frame: EncodedFrame) throws -> Double {
    let key = SymmetricKey(size: .bits256)
    var sealer = VideoDatagramSealer(cipher: SessionCipher(key: key))
    var opener = VideoDatagramOpener(opener: SessionOpener(key: key, requiresIncreasingCounter: true))
    let now = ContinuousClock.now
    var deliveredCount = 0
    var lastDelivered: EncodedFrame?
    let measured = try averageMicroseconds { id in
        for datagram in try sealer.datagrams(for: reframed(frame, id: id)) {
            for case .frame(let assembled) in try opener.ingest(datagram, now: now) {
                deliveredCount += 1
                lastDelivered = assembled
            }
        }
    }
    #expect(deliveredCount == iterations + warmupIterations)
    #expect(lastDelivered?.data == frame.data)
    return measured
}

private func reassemblyOnly(frame: EncodedFrame) -> Double {
    let packets = Packetizer.packets(for: frame)
    var reassembler = Reassembler()
    let now = ContinuousClock.now
    var delivered = 0
    let measured = averageMicroseconds { id in
        for packet in packets {
            let header = packet.header
            let renumbered = VideoPacketHeader(
                isKeyframe: header.isKeyframe,
                frameID: id,
                fragmentIndex: header.fragmentIndex,
                fragmentCount: header.fragmentCount,
                captureTimestamp: header.captureTimestamp
            )
            delivered += reassembler.ingest(VideoPacket(header: renumbered, payload: packet.payload), now: now).count
        }
    }
    #expect(delivered == iterations + warmupIterations)
    return measured
}

private func cryptoOnly(fragments: Int) throws -> Double {
    let key = SymmetricKey(size: .bits256)
    var cipher = SessionCipher(key: key)
    var opener = SessionOpener(key: key, requiresIncreasingCounter: true)
    let plaintext = Data(count: WireConstants.videoHeaderSize + WireConstants.maxVideoPayload)
    var openedBytes = 0
    let measured = try averageMicroseconds { _ in
        for _ in 0..<fragments {
            openedBytes += try opener.open(cipher.seal(plaintext)).count
        }
    }
    #expect(openedBytes == plaintext.count * fragments * (iterations + warmupIterations))
    return measured
}

@Suite(.serialized) struct PerformanceTests {
    @Test func cryptoOnlyPerPFrame() throws {
        let fragments = (pFrameSize + WireConstants.maxVideoPayload - 1) / WireConstants.maxVideoPayload
        let measured = try cryptoOnly(fragments: fragments)
        report("crypto seal+open x\(fragments)", measured: measured, budget: 190)
    }

    @Test func pFrameReassembly() {
        let measured = reassemblyOnly(frame: randomFrame(id: 0, size: pFrameSize, isKeyframe: false))
        report("P-frame 85 KB reassembly", measured: measured, budget: 12)
    }

    @Test func keyframeReassembly() {
        let measured = reassemblyOnly(frame: randomFrame(id: 0, size: keyframeSize, isKeyframe: true))
        report("keyframe 450 KB reassembly", measured: measured, budget: 50)
    }

    @Test func pFrameFullPath() throws {
        let measured = try fastFullPath(frame: randomFrame(id: 0, size: pFrameSize, isKeyframe: false))
        report("P-frame 85 KB", measured: measured, budget: 200)
    }

    @Test func keyframeFullPath() throws {
        let measured = try fastFullPath(frame: randomFrame(id: 0, size: keyframeSize, isKeyframe: true))
        report("keyframe 450 KB", measured: measured, budget: 1_050)
    }
}
