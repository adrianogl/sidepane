import Testing
@testable import SidePaneKit

struct SoftKeyboardTests {
    private func strokes(_ pairs: [(UInt16, Bool)]) -> [SoftKeyboardOutput] {
        pairs.map { .key(KeyStroke(usage: $0.0, isDown: $0.1)) }
    }

    @Test func plainCharactersGoAsText() {
        let keyboard = SoftKeyboard()
        #expect(keyboard.type("Olá ç") == [.text("Olá ç")])
    }

    @Test func newlineAndTabGoAsKeys() {
        let keyboard = SoftKeyboard()
        let expected: [SoftKeyboardOutput] = [.text("a")] + strokes([(0x28, true), (0x28, false)]) + [.text("b")] + strokes([(0x2B, true), (0x2B, false)])
        #expect(keyboard.type("a\nb\t") == expected)
    }

    @Test func everyKeyHasUsage() {
        #expect(SoftKeyboardKey.allCases.allSatisfy { $0.usage != 0 })
        #expect(Set(SoftKeyboardKey.allCases.map(\.usage)).count == SoftKeyboardKey.allCases.count)
    }

    @Test func longTextSplitsAtCharacterBoundaries() {
        let keyboard = SoftKeyboard(maxTextByteCount: 5)
        #expect(keyboard.type("ããã") == [.text("ãã"), .text("ã")])
    }

    @Test func textChunksFitTheWireLimit() {
        let keyboard = SoftKeyboard()
        let outputs = keyboard.type(String(repeating: "ç", count: ControlConstants.maxTextByteCount))
        #expect(outputs.count == 2)
        for case let .text(chunk) in outputs {
            #expect(chunk.utf8.count <= ControlConstants.maxTextByteCount)
        }
    }
}
