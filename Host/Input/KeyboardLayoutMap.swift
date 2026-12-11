import Carbon
import CoreGraphics
import Foundation

struct KeyboardLayoutMap {
    private var strokesByCharacter: [Character: [LayoutKeyStroke]] = [:]

    static func current() -> KeyboardLayoutMap? {
        guard
            let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let rawData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        let layoutData = Unmanaged<CFData>.fromOpaque(rawData).takeUnretainedValue() as Data
        return layoutData.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { return nil }
            return KeyboardLayoutMap(layout: base.assumingMemoryBound(to: UCKeyboardLayout.self))
        }
    }

    func strokes(for text: String) -> [LayoutKeyStroke]? {
        var result: [LayoutKeyStroke] = []
        for character in text.precomposedStringWithCanonicalMapping {
            guard let strokes = strokesByCharacter[character] else { return nil }
            result += strokes
        }
        return result
    }

    private init(layout: UnsafePointer<UCKeyboardLayout>) {
        let keyboardType = UInt32(LMGetKbdType())
        var deadKeys: [(stroke: LayoutKeyStroke, state: UInt32)] = []
        for flags in InputConstants.layoutModifierCombinations {
            for keyCode in InputConstants.layoutKeyCodes {
                let stroke = LayoutKeyStroke(keyCode: keyCode, flags: flags)
                let output = Self.translate(layout, keyCode: keyCode, flags: flags, deadKeyState: 0, keyboardType: keyboardType)
                if let character = output.character {
                    insert(character, [stroke])
                } else if output.deadKeyState != 0 {
                    deadKeys.append((stroke, output.deadKeyState))
                }
            }
        }
        for deadKey in deadKeys {
            for flags in InputConstants.layoutModifierCombinations {
                for keyCode in InputConstants.layoutKeyCodes {
                    let output = Self.translate(layout, keyCode: keyCode, flags: flags, deadKeyState: deadKey.state, keyboardType: keyboardType)
                    guard let character = output.character else { continue }
                    insert(character, [deadKey.stroke, LayoutKeyStroke(keyCode: keyCode, flags: flags)])
                }
            }
        }
    }

    private mutating func insert(_ character: Character, _ strokes: [LayoutKeyStroke]) {
        guard !character.isWhitespace || character == " " else { return }
        if let existing = strokesByCharacter[character], Self.cost(existing) <= Self.cost(strokes) { return }
        strokesByCharacter[character] = strokes
    }

    private static func cost(_ strokes: [LayoutKeyStroke]) -> Int {
        strokes.count * InputConstants.layoutStrokeCost + strokes.map(\.modifierCount).reduce(0, +)
    }

    private static func translate(
        _ layout: UnsafePointer<UCKeyboardLayout>,
        keyCode: CGKeyCode,
        flags: CGEventFlags,
        deadKeyState: UInt32,
        keyboardType: UInt32
    ) -> (character: Character?, deadKeyState: UInt32) {
        var state = deadKeyState
        var length = 0
        var characters = [UniChar](repeating: 0, count: InputConstants.layoutMaxOutputLength)
        let status = UCKeyTranslate(
            layout,
            keyCode,
            UInt16(kUCKeyActionDown),
            carbonModifierState(flags),
            keyboardType,
            0,
            &state,
            characters.count,
            &length,
            &characters
        )
        guard status == noErr else { return (nil, 0) }
        guard length > 0 else { return (nil, state) }
        let text = String(utf16CodeUnits: characters, count: length).precomposedStringWithCanonicalMapping
        guard text.count == 1, let character = text.first else { return (nil, state) }
        return (character, state)
    }

    private static func carbonModifierState(_ flags: CGEventFlags) -> UInt32 {
        var modifiers = 0
        if flags.contains(.maskShift) { modifiers |= shiftKey }
        if flags.contains(.maskAlternate) { modifiers |= optionKey }
        return UInt32(modifiers >> 8) & 0xFF
    }
}
