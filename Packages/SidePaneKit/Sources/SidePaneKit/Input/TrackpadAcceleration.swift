public enum TrackpadAcceleration {
    public static func gain(distance: Double, seconds: Double) -> Double {
        let speed = distance / max(seconds, TrackpadConstants.minSampleIntervalSeconds)
        return min(TrackpadConstants.baseGain + speed * TrackpadConstants.gainPerPointPerSecond, TrackpadConstants.maxGain)
    }
}
