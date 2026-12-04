public struct AudioPlayoutState: Sendable {
    public var buffer: AudioJitterBuffer<[Float]>
    public var current: [Float]
    public var position = 0
    public private(set) var isConcealing = false
    private let silentFrame: [Float]
    private var lastFrame: [Float]?
    private var concealedInARow = 0

    public init(samplesPerFrame: Int, buffer: AudioJitterBuffer<[Float]> = AudioJitterBuffer()) {
        self.buffer = buffer
        silentFrame = [Float](repeating: 0, count: samplesPerFrame)
        current = silentFrame
    }

    public mutating func advance() {
        position = 0
        switch buffer.next() {
        case let .frame(frame) where !frame.isEmpty:
            current = frame
            lastFrame = frame
            isConcealing = false
            concealedInARow = 0
        case .frame, .missing:
            concealedInARow += 1
            isConcealing = concealedInARow == 1 && lastFrame != nil
            current = isConcealing ? lastFrame ?? silentFrame : silentFrame
        case .waiting:
            current = silentFrame
            isConcealing = false
            lastFrame = nil
            concealedInARow = 0
        }
    }
}
