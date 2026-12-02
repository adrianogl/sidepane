import Foundation

public enum Packetizer {
    public static func packets(for frame: EncodedFrame, maxPayload: Int = WireConstants.maxVideoPayload) -> [VideoPacket] {
        guard !frame.data.isEmpty, maxPayload > 0 else { return [] }
        let starts = Array(stride(from: frame.data.startIndex, to: frame.data.endIndex, by: maxPayload))
        guard starts.count <= WireConstants.maxFragmentsPerFrame else { return [] }
        let fragmentCount = UInt16(starts.count)
        return starts.enumerated().map { index, start in
            let end = Swift.min(start + maxPayload, frame.data.endIndex)
            let header = VideoPacketHeader(
                isKeyframe: frame.isKeyframe,
                frameID: frame.frameID,
                fragmentIndex: UInt16(index),
                fragmentCount: fragmentCount,
                captureTimestamp: frame.captureTimestamp
            )
            return VideoPacket(header: header, payload: Data(frame.data[start..<end]))
        }
    }
}
