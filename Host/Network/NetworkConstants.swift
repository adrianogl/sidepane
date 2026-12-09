import Foundation
import SidePaneKit

enum NetworkConstants {
    static let receiveChunkSize = 64 * 1024
    static let maxPendingSessions = 4
    static let listenerRetryInterval = DispatchTimeInterval.seconds(2)
    static let handshakeTimeout = DispatchTimeInterval.seconds(5)
    static let pairingConfirmTimeout = DispatchTimeInterval.seconds(Int(SidePaneConstants.pairingWindow.components.seconds))
    static let idleTimeout = DispatchTimeInterval.seconds(3)
    static let idleTimeoutNanoseconds: UInt64 = 3_000_000_000
    static let tailscaleIdleTimeoutNanoseconds: UInt64 = 8_000_000_000
    static let weakLinkIdleTimeoutNanoseconds: UInt64 = 8_000_000_000
    static let weakLinkStallNanoseconds: UInt64 = 1_500_000_000
    static let weakLinkRecoveryNanoseconds: UInt64 = 20_000_000_000
    static let idleCheckNanoseconds: UInt64 = 500_000_000
    static let phoneDeviceName = "iPhone"
    static let keyframeRequestMinInterval = DispatchTimeInterval.milliseconds(Int(SidePaneConstants.keyframeRequestMinInterval / .milliseconds(1)))
    static let pacingWindowNanoseconds = 3_000_000
    static let pacingBitsPerSecond = 200_000_000
    static let maxPendingFrames = 3
    static let retransmitHistoryFrames = 16
    static let congestionMinDatagrams = 1000
    static let congestionRetransmitRatio = 0.10
    static let congestionRecoverRatio = 0.03
    static let congestionRecoverWindows = 3
    static let congestionTriggerWindows = 2
    static let congestionStartupWindows = 2
    static let lossStartupGraceNanoseconds: UInt64 = 5_000_000_000
    static let systemProfilerPath = "/usr/sbin/system_profiler"
    static let systemProfilerArguments = ["SPHardwareDataType", "-json"]
    static let tailscalePaths = ["/usr/local/bin/tailscale", "/Applications/Tailscale.app/Contents/MacOS/Tailscale"]
    static let tailscaleStatusArguments = ["status", "--json"]
    static let processTimeout: DispatchTimeInterval = .seconds(5)
    static let artworkSides = [256, 192, 128]
    static let singleBurstMaxDatagrams = 16
    static let pacingLeeway = DispatchTimeInterval.microseconds(100)
    static let advertisementRefreshInterval = DispatchTimeInterval.seconds(5)
    static let probeMaxCatchUpBursts = 4
    static let networkProbeArgument = "networkProbe"
    static let statsInterval = DispatchTimeInterval.seconds(2)
    static let statsIntervalSeconds = 2.0
    static let encodeStatsCapacity = 240
    static let linkLocalIPv4Prefix = "169.254."
    static let controlQueueLabel = "dev.aglv.sidepane.control"
    static let videoQueueLabel = "dev.aglv.sidepane.video"
    static let iPhoneDeviceNamePrefix = "iPhone"
}
