import SidePaneKit

struct AudioPlayoutState {
    var buffer = AudioJitterBuffer<[Float]>()
    var current = AudioConstants.silentFrame
    var position = 0
    var isConcealing = false
    private var lastFrame: [Float]?
    private var concealedInARow = 0

    mutating func advance() {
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
            current = isConcealing ? lastFrame ?? AudioConstants.silentFrame : AudioConstants.silentFrame
        case .waiting:
            current = AudioConstants.silentFrame
            isConcealing = false
            lastFrame = nil
            concealedInARow = 0
        }
    }
}
