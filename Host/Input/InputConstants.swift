import CoreGraphics
import Foundation

enum InputConstants {
    static let accessibilityRecheckNanoseconds: UInt64 = 2_000_000_000
    static let scrollWheelCount: UInt32 = 2
    static let scrollQueueLabel = "dev.aglv.sidepane.scroll"
    static let scrollTickNanoseconds: UInt64 = 8_333_333
    static let edgeInsetPoints = 1.0
    static let nanosecondsPerSecond = 1_000_000_000.0
    static let minKeyRepeatIntervalSeconds = 0.015
    static let maxUnicodeStringLength = 20
    static let unicodeTextVirtualKey: CGKeyCode = 0
    static let gestureEventType: Int64 = 29
    static let gestureIdleTimeout: DispatchTimeInterval = .milliseconds(300)
    static let maxMagnification: Float = 0.5
    static let maxRotationDegrees: Float = 45
    static let spaceSwipeMinIntervalNanoseconds: UInt64 = 300_000_000
    static let controlKeyCode: CGKeyCode = 59
    static let leftArrowKeyCode: CGKeyCode = 123
    static let rightArrowKeyCode: CGKeyCode = 124
    static let downArrowKeyCode: CGKeyCode = 125
    static let upArrowKeyCode: CGKeyCode = 126
    static let symbolicHotKeysSuite = "com.apple.symbolichotkeys"
    static let symbolicHotKeysKey = "AppleSymbolicHotKeys"
    static let symbolicHotKeyEnabledKey = "enabled"
    static let spaceShortcutHotKeyIDs = [79, 81, 32, 33]
    static let pencilSampleLogIntervalNanoseconds: UInt64 = 1_000_000_000
    static let mediaKeySubtype: Int16 = 8
    static let mediaKeyDownState: Int32 = 0xA00
    static let mediaKeyUpState: Int32 = 0xB00
    static let layoutKeyCodes: [CGKeyCode] = Array(0...50)
    static let layoutModifierCombinations: [CGEventFlags] = [[], .maskShift, .maskAlternate, [.maskShift, .maskAlternate]]
    static let layoutMaxOutputLength = 4
    static let layoutStrokeCost = 10
    static let secretKeyIntervalSeconds = 0.008
    static let terminalBundleIDs: Set<String> = ["com.apple.Terminal", "com.googlecode.iterm2"]
    static let mediaKeyTypeByUsage: [UInt16: Int32] = [0x80: 0, 0x81: 1, 0x7F: 7]
}
