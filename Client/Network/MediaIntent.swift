struct MediaIntent {
    private(set) var generation = 0
    private var isRequested = false
    private var declinesNextOn = false

    mutating func enable() -> Int {
        generation += 1
        isRequested = true
        declinesNextOn = false
        return generation
    }

    mutating func disable(isRunning: Bool) {
        generation += 1
        declinesNextOn = isRequested && !isRunning
        isRequested = false
    }

    mutating func acceptsOn() -> Bool {
        isRequested = false
        guard declinesNextOn else { return true }
        declinesNextOn = false
        return false
    }

    mutating func hostTurnedOff() {
        declinesNextOn = false
        isRequested = false
    }

    func isCurrent(_ value: Int) -> Bool {
        value == generation
    }
}
