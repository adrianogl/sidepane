import Testing
@testable import SidePaneKit

struct SoftKeyboardTests {
    private func strokes(_ pairs: [(UInt16, Bool)]) -> [SoftKeyboardOutput] {
        pairs.map { .key(KeyStroke(usage: $0.0, isDown: $0.1)) }
    }

    @Test func plainCharactersGoAsText() {
        var keyboard = SoftKeyboard()
        #expect(keyboard.type("Olá ç") == [.text("Olá ç")])
    }

    @Test func newlineAndTabGoAsKeys() {
        var keyboard = SoftKeyboard()
        let expected: [SoftKeyboardOutput] = [.text("a")] + strokes([(0x28, true), (0x28, false)]) + [.text("b")] + strokes([(0x2B, true), (0x2B, false)])
        #expect(keyboard.type("a\nb\t") == expected)
    }

    @Test func everyKeyHasUsage() {
        #expect(SoftKeyboardKey.allCases.allSatisfy { $0.usage != 0 })
        #expect(Set(SoftKeyboardKey.allCases.map(\.usage)).count == SoftKeyboardKey.allCases.count)
    }

    @Test func longTextSplitsAtCharacterBoundaries() {
        var keyboard = SoftKeyboard(maxTextByteCount: 5)
        #expect(keyboard.type("ããã") == [.text("ãã"), .text("ã")])
    }

    @Test func textChunksFitTheWireLimit() {
        var keyboard = SoftKeyboard()
        let outputs = keyboard.type(String(repeating: "ç", count: ControlConstants.maxTextByteCount))
        #expect(outputs.count == 2)
        for case let .text(chunk) in outputs {
            #expect(chunk.utf8.count <= ControlConstants.maxTextByteCount)
        }
    }

    @Test func modifierTapCyclesOnceLockedOff() {
        var keyboard = SoftKeyboard()
        #expect(keyboard.toggle(.command).isEmpty)
        #expect(keyboard.latch(of: .command) == .once)
        #expect(keyboard.toggle(.command) == strokes([(0xE3, true)]))
        #expect(keyboard.latch(of: .command) == .locked)
        #expect(keyboard.toggle(.command) == strokes([(0xE3, false)]))
        #expect(keyboard.latch(of: .command) == .off)
    }

    @Test func shiftIsNotLatchable() {
        var keyboard = SoftKeyboard()
        #expect(keyboard.toggle(.shift).isEmpty)
        #expect(keyboard.latch(of: .shift) == .off)
    }

    @Test func onceModifierWrapsNextLetterAndReleases() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.command)
        #expect(keyboard.type("c") == strokes([(0xE3, true), (0x06, true), (0x06, false), (0xE3, false)]))
        #expect(keyboard.latch(of: .command) == .off)
        #expect(keyboard.type("c") == [.text("c")])
    }

    @Test func onceModifierAppliesOnlyToFirstCharacter() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.control)
        #expect(keyboard.type("ab") == strokes([(0xE0, true), (0x04, true), (0x04, false), (0xE0, false)]) + [.text("b")])
    }

    @Test func lockedModifierStaysHeldAndKeysGoBare() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.command)
        keyboard.toggle(.command)
        #expect(keyboard.press(.tab) == strokes([(0x2B, true), (0x2B, false)]))
        #expect(keyboard.press(.tab) == strokes([(0x2B, true), (0x2B, false)]))
        #expect(keyboard.type("z") == strokes([(0x1D, true), (0x1D, false)]))
        #expect(keyboard.latch(of: .command) == .locked)
    }

    @Test func modifiersGoDownInMacOrderAndUpReversed() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.command)
        keyboard.toggle(.control)
        #expect(keyboard.press(.escape) == strokes([(0xE0, true), (0xE3, true), (0x29, true), (0x29, false), (0xE3, false), (0xE0, false)]))
    }

    @Test func uppercaseOrShiftedSymbolAddsShift() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.command)
        #expect(keyboard.type("Z") == strokes([(0xE3, true), (0xE1, true), (0x1D, true), (0x1D, false), (0xE1, false), (0xE3, false)]))
        keyboard.toggle(.command)
        #expect(keyboard.type("?") == strokes([(0xE3, true), (0xE1, true), (0x38, true), (0x38, false), (0xE1, false), (0xE3, false)]))
    }

    @Test func unmappedCharacterGoesAsTextEvenWithModifier() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.command)
        #expect(keyboard.type("ç") == [.text("ç")])
        #expect(keyboard.latch(of: .command) == .off)
        #expect(keyboard.type("q") == [.text("q")])
    }

    @Test func backspaceCarriesModifier() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.option)
        #expect(keyboard.press(.backspace) == strokes([(0xE2, true), (0x2A, true), (0x2A, false), (0xE2, false)]))
    }

    @Test func clearModifiersReleasesHeldKeys() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.option)
        keyboard.toggle(.command)
        keyboard.toggle(.command)
        keyboard.toggle(.control)
        keyboard.toggle(.control)
        #expect(keyboard.clearModifiers() == strokes([(0xE3, false), (0xE0, false)]))
        #expect(SoftKeyboard.latchableModifiers.allSatisfy { keyboard.latch(of: $0) == .off })
    }

    @Test func functionLayerRemapsArrowsAndBackspace() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.function)
        #expect(keyboard.press(.leftArrow) == strokes([(0x4A, true), (0x4A, false)]))
        #expect(keyboard.latch(of: .function) == .off)
        keyboard.toggle(.function)
        keyboard.toggle(.function)
        #expect(keyboard.press(.rightArrow) == strokes([(0x4D, true), (0x4D, false)]))
        #expect(keyboard.press(.upArrow) == strokes([(0x4B, true), (0x4B, false)]))
        #expect(keyboard.press(.downArrow) == strokes([(0x4E, true), (0x4E, false)]))
        #expect(keyboard.press(.backspace) == strokes([(0x4C, true), (0x4C, false)]))
    }

    @Test func functionKeysKeepOtherModifiers() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.function)
        keyboard.toggle(.command)
        #expect(keyboard.pressFunctionKey(5) == strokes([(0xE3, true), (0x3E, true), (0x3E, false), (0xE3, false)]))
        #expect(keyboard.pressFunctionKey(12) == strokes([(0x45, true), (0x45, false)]))
        #expect(keyboard.pressFunctionKey(13).isEmpty)
    }

    @Test func functionWithLetterSendsFunctionModifier() {
        var keyboard = SoftKeyboard()
        keyboard.toggle(.function)
        #expect(keyboard.type("f") == strokes([(0xE8, true), (0x09, true), (0x09, false), (0xE8, false)]))
    }

    @Test func tracksCurrentWord() {
        var keyboard = SoftKeyboard()
        _ = keyboard.type("Revisar o fl")
        #expect(keyboard.currentWord == "fl")
        _ = keyboard.type("u")
        #expect(keyboard.currentWord == "flu")
        _ = keyboard.press(.backspace)
        #expect(keyboard.currentWord == "fl")
        _ = keyboard.press(.leftArrow)
        #expect(keyboard.currentWord == "")
    }

    @Test func acceptErasesPartialWordAndTypesSuggestion() {
        var keyboard = SoftKeyboard()
        _ = keyboard.type("flu")
        let backspace = strokes([(0x2A, true), (0x2A, false)])
        #expect(keyboard.accept("fluxo") == backspace + backspace + backspace + [.text("fluxo ")])
        #expect(keyboard.currentWord == "")
    }

    @Test func acceptDoesNothingWithModifierActive() {
        var keyboard = SoftKeyboard()
        _ = keyboard.type("flu")
        keyboard.toggle(.command)
        #expect(keyboard.accept("fluxo").isEmpty)
    }

    @Test func latchedShiftTypesTextAndReleasesAfterOneCharacter() {
        var keyboard = SoftKeyboard(latchableModifiers: MacKeyboardLayout.latchableModifiers)
        #expect(keyboard.toggle(.shift).isEmpty)
        #expect(keyboard.type("O") == [.text("O")])
        #expect(keyboard.latch(of: .shift) == .off)
        _ = keyboard.type("i")
        #expect(keyboard.currentWord == "Oi")
    }

    @Test func shiftTogglesBetweenOffAndOnceOnly() {
        var keyboard = SoftKeyboard(latchableModifiers: MacKeyboardLayout.latchableModifiers)
        keyboard.toggle(.shift)
        #expect(keyboard.toggle(.shift).isEmpty)
        #expect(keyboard.latch(of: .shift) == .off)
    }

    @Test func latchedShiftWrapsArrowForSelection() {
        var keyboard = SoftKeyboard(latchableModifiers: MacKeyboardLayout.latchableModifiers)
        keyboard.toggle(.shift)
        #expect(keyboard.press(.rightArrow) == strokes([(0xE1, true), (0x4F, true), (0x4F, false), (0xE1, false)]))
    }

    @Test func shiftAndCommandSendShiftOnce() {
        var keyboard = SoftKeyboard(latchableModifiers: MacKeyboardLayout.latchableModifiers)
        keyboard.toggle(.command)
        keyboard.toggle(.shift)
        #expect(keyboard.type("Z") == strokes([
            (0xE1, true), (0xE3, true), (0x1D, true), (0x1D, false), (0xE3, false), (0xE1, false),
        ]))
    }
}
