public struct TranscriptEdit: Equatable, Sendable {
    public let deleteCount: Int
    public let insertion: String

    public init(deleteCount: Int, insertion: String) {
        self.deleteCount = deleteCount
        self.insertion = insertion
    }

    public init(from sent: String, to transcript: String) {
        let shared = zip(sent, transcript).prefix { $0 == $1 }.count
        self.init(deleteCount: sent.count - shared, insertion: String(transcript.dropFirst(shared)))
    }

    public static func startsNewSegment(from sent: String, to transcript: String) -> Bool {
        guard !sent.isEmpty, transcript.count < sent.count else { return false }
        return sent.first != transcript.first
    }

    public var isEmpty: Bool {
        deleteCount == 0 && insertion.isEmpty
    }
}
