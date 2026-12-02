import Testing
@testable import SidePaneKit

struct KeyboardMappingTests {
    @Test(arguments: [
        (UInt16(0x04), UInt16(0x00)),
        (0x06, 0x08),
        (0x1D, 0x06),
        (0x1E, 0x12),
        (0x27, 0x1D),
        (0x28, 0x24),
        (0x2A, 0x33),
        (0x2C, 0x31),
        (0x34, 0x27),
        (0x35, 0x32),
        (0x4C, 0x75),
        (0x50, 0x7B),
        (0x3A, 0x7A),
        (0x45, 0x6F),
        (0xE3, 0x37),
        (0xE7, 0x36),
    ])
    func mapsHIDUsageToMacVirtualKey(usage: UInt16, virtualKey: UInt16) {
        #expect(KeyboardMapping.virtualKey(forHIDUsage: usage) == virtualKey)
    }

    @Test func coversEveryLetterAndDigitWithDistinctKeys() {
        let keys = (UInt16(0x04)...0x27).compactMap(KeyboardMapping.virtualKey(forHIDUsage:))
        #expect(keys.count == 36)
        #expect(Set(keys).count == 36)
    }

    @Test func ignoresUnknownUsage() {
        #expect(KeyboardMapping.virtualKey(forHIDUsage: 0x00) == nil)
        #expect(KeyboardMapping.virtualKey(forHIDUsage: 0x80) == nil)
    }

    @Test func classifiesModifiers() {
        #expect(KeyboardMapping.modifier(forHIDUsage: 0xE1) == .shift)
        #expect(KeyboardMapping.modifier(forHIDUsage: 0xE6) == .option)
        #expect(KeyboardMapping.modifier(forHIDUsage: 0x39) == .capsLock)
        #expect(KeyboardMapping.modifier(forHIDUsage: 0x04) == nil)
    }

    @Test func flagsArrowsAndFunctionKeys() {
        #expect(KeyboardMapping.isArrow(hidUsage: 0x52))
        #expect(!KeyboardMapping.isArrow(hidUsage: 0x4A))
        #expect(KeyboardMapping.isFunctionKey(hidUsage: 0x4A))
        #expect(KeyboardMapping.isFunctionKey(hidUsage: 0x3A))
        #expect(!KeyboardMapping.isFunctionKey(hidUsage: 0x04))
    }
}
