struct BatteryWarningTracker {
    private var hasWarned = false

    mutating func shouldWarn(for reading: BatteryReading) -> Bool {
        guard reading.isAtLastWarning else {
            hasWarned = false
            return false
        }
        guard !hasWarned else { return false }
        hasWarned = true
        return true
    }
}
