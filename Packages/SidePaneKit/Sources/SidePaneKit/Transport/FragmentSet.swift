struct FragmentSet: Sendable {
    private var words: [UInt64]
    private(set) var count = 0

    init(capacity: Int) {
        words = Array(repeating: 0, count: (capacity + UInt64.bitWidth - 1) / UInt64.bitWidth)
    }

    func contains(_ index: Int) -> Bool {
        words[index / UInt64.bitWidth] & mask(for: index) != 0
    }

    mutating func insert(_ index: Int) {
        guard !contains(index) else { return }
        words[index / UInt64.bitWidth] |= mask(for: index)
        count += 1
    }

    private func mask(for index: Int) -> UInt64 {
        1 << UInt64(index % UInt64.bitWidth)
    }
}
