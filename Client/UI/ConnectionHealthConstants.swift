import Foundation

enum ConnectionHealthConstants {
    static let goodHex: UInt32 = 0x30D158
    static let warningHex: UInt32 = 0xFFCC00
    static let criticalHex: UInt32 = 0xFF453A
    static let goodFrameRate = 50.0
    static let criticalFrameRate = 25.0
    static let goodLatencyMilliseconds = 40.0
    static let warningLatencyMilliseconds = 80.0
    static let goodLossPercent = 1.0
    static let warningLossPercent = 5.0
    static let dotSize: CGFloat = 7
    static let dotSpacing: CGFloat = 5
}
