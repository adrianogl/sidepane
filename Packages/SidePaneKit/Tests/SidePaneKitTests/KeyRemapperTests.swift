import Testing
@testable import SidePaneKit

private let leftOption: UInt16 = 0xE2
private let rightOption: UInt16 = 0xE6
private let command: UInt16 = 0xE3
private let shift: UInt16 = 0xE1
private let tab: UInt16 = 0x2B
private let space: UInt16 = 0x2C
private let letterA: UInt16 = 0x04

private func down(_ usage: UInt16) -> KeyStroke { KeyStroke(usage: usage, isDown: true) }
private func up(_ usage: UInt16) -> KeyStroke { KeyStroke(usage: usage, isDown: false) }

@Test func optionTabBecomesCommandTabUntilOptionIsReleased() {
    var remapper = KeyRemapper()
    let strokes = [
        remapper.translate(usage: leftOption, isDown: true),
        remapper.translate(usage: tab, isDown: true),
        remapper.translate(usage: tab, isDown: false),
        remapper.translate(usage: tab, isDown: true),
        remapper.translate(usage: tab, isDown: false),
        remapper.translate(usage: leftOption, isDown: false),
    ]
    #expect(strokes == [
        [down(leftOption)],
        [up(leftOption), down(command), down(tab)],
        [up(tab)],
        [down(tab)],
        [up(tab)],
        [up(command)],
    ])
}

@Test func optionShiftTabKeepsShift() {
    var remapper = KeyRemapper()
    _ = remapper.translate(usage: leftOption, isDown: true)
    _ = remapper.translate(usage: shift, isDown: true)
    let strokes = remapper.translate(usage: tab, isDown: true)
    #expect(strokes == [up(leftOption), down(command), down(tab)])
}

@Test func optionSpaceBecomesCommandSpace() {
    var remapper = KeyRemapper()
    _ = remapper.translate(usage: rightOption, isDown: true)
    let strokes = remapper.translate(usage: space, isDown: true)
    #expect(strokes == [up(rightOption), down(command), down(space)])
}

@Test func optionWithOtherKeysPassesThrough() {
    var remapper = KeyRemapper()
    let strokes = [
        remapper.translate(usage: leftOption, isDown: true),
        remapper.translate(usage: letterA, isDown: true),
        remapper.translate(usage: letterA, isDown: false),
        remapper.translate(usage: leftOption, isDown: false),
    ]
    #expect(strokes == [[down(leftOption)], [down(letterA)], [up(letterA)], [up(leftOption)]])
}

@Test func commandIsReleasedOnlyAfterBothOptionsAreUp() {
    var remapper = KeyRemapper()
    _ = remapper.translate(usage: leftOption, isDown: true)
    _ = remapper.translate(usage: rightOption, isDown: true)
    let switched = remapper.translate(usage: tab, isDown: true)
    let firstRelease = remapper.translate(usage: leftOption, isDown: false)
    let lastRelease = remapper.translate(usage: rightOption, isDown: false)
    #expect(switched == [up(leftOption), up(rightOption), down(command), down(tab)])
    #expect(firstRelease == [])
    #expect(lastRelease == [up(command)])
}

@Test func plainTabPassesThrough() {
    var remapper = KeyRemapper()
    #expect(remapper.translate(usage: tab, isDown: true) == [down(tab)])
}

@Test func swapTurnsReportedOptionTabIntoCommandTab() {
    var remapper = KeyRemapper()
    remapper.swapsCommandAndOption = true
    let strokes = [
        remapper.translate(usage: leftOption, isDown: true),
        remapper.translate(usage: tab, isDown: true),
        remapper.translate(usage: tab, isDown: false),
        remapper.translate(usage: leftOption, isDown: false),
    ]
    #expect(strokes == [[down(command)], [down(tab)], [up(tab)], [up(command)]])
}

@Test func swapTurnsReportedCommandIntoOption() {
    var remapper = KeyRemapper()
    remapper.swapsCommandAndOption = true
    #expect(remapper.translate(usage: command, isDown: true) == [down(leftOption)])
    #expect(remapper.translate(usage: 0xE7, isDown: true) == [down(rightOption)])
}
