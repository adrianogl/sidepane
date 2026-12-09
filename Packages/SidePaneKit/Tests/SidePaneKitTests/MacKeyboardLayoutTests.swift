import Testing
@testable import SidePaneKit

struct MacKeyboardLayoutTests {
    @Test func everyRowFillsTheSameWidth() {
        for row in MacKeyboardLayout.rows {
            #expect(abs(row.totalWidth - MacKeyboardLayout.unitsPerRow) < 0.001)
        }
    }

    @Test func keyIDsAreUnique() {
        let ids = (MacKeyboardLayout.rows.flatMap(\.keys) + MacKeyboardLayout.stripLeadingKeys + MacKeyboardLayout.stripTrailingKeys).map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func everyCharacterKeyCanBeSentAsStroke() {
        for spec in MacKeyboardLayout.rows.flatMap(\.keys) {
            guard case let .character(unshifted, shifted) = spec.kind else { continue }
            #expect(SoftKeyboardConstants.strokeByCharacter[unshifted] != nil)
            #expect(SoftKeyboardConstants.strokeByCharacter[shifted] != nil)
        }
    }

    @Test func symbolLayerCoversEveryLetter() {
        let letters = MacKeyboardLayout.rows.flatMap(\.keys).filter {
            if case let .character(unshifted, _) = $0.kind { unshifted.isLetter } else { false }
        }
        #expect(Set(letters.map(\.id)) == Set(MacKeyboardLayout.symbolCharacters.keys))
    }
}
