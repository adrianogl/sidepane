import Foundation

public enum AudioLevel {
    public static func normalized(_ samples: some Collection<Float>) -> Float {
        guard !samples.isEmpty else { return 0 }
        let meanSquare = samples.reduce(Float(0)) { $0 + $1 * $1 } / Float(samples.count)
        guard meanSquare > 0 else { return 0 }
        let decibels = 10 * log10(meanSquare)
        let range = AudioLevelConstants.ceilingDecibels - AudioLevelConstants.floorDecibels
        return min(1, max(0, (decibels - AudioLevelConstants.floorDecibels) / range))
    }

    public static func normalized(_ pointer: UnsafePointer<Float>, count: Int) -> Float {
        normalized(UnsafeBufferPointer(start: pointer, count: count))
    }
}
