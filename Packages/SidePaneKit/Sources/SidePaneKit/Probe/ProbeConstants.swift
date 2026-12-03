import Foundation

public enum ProbeConstants {
    public static let magic = Data([0x53, 0x50, 0x50, 0x42])
    public static let endPhaseIndex: UInt8 = 0xFF
    public static let endMarkerCount = 20
    public static let phaseDuration = Duration.seconds(5)
    public static let phaseGap = Duration.seconds(1)
    public static let phases: [ProbePhase] = [16, 2].flatMap { burst in
        [5, 20, 50, 100, 200].map { ProbePhase(megabitsPerSecond: $0, burstDatagrams: burst) }
    }
    static let headerSize = 9
}
