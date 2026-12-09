public struct SoftKeyboard: Sendable {
    private let maxTextByteCount: Int
    private let latchable: [KeyModifier]
    public private(set) var latches: [KeyModifier: ModifierLatch] = [:]
    public private(set) var currentWord = ""

    public init(
        maxTextByteCount: Int = ControlConstants.maxTextByteCount,
        latchableModifiers: [KeyModifier] = SoftKeyboard.latchableModifiers
    ) {
        self.maxTextByteCount = max(maxTextByteCount, 4)
        latchable = latchableModifiers
    }

    public static var latchableModifiers: [KeyModifier] {
        SoftKeyboardConstants.latchableModifiers
    }

    public static var functionKeyCount: Int {
        SoftKeyboardConstants.functionKeyUsages.count
    }

    public var hasActiveModifier: Bool {
        !activeModifiers.isEmpty
    }

    public var hasShortcutModifier: Bool {
        activeModifiers.contains { $0 != .shift }
    }

    public func latch(of modifier: KeyModifier) -> ModifierLatch {
        latches[modifier] ?? .off
    }

    @discardableResult
    public mutating func toggle(_ modifier: KeyModifier) -> [SoftKeyboardOutput] {
        guard latchable.contains(modifier),
              let usage = SoftKeyboardConstants.usageByModifier[modifier]
        else { return [] }
        let previous = latch(of: modifier)
        let next = modifier == .shift && previous == .once ? .off : previous.next
        latches[modifier] = next
        currentWord = ""
        if next == .locked {
            return [.key(KeyStroke(usage: usage, isDown: true))]
        }
        if previous == .locked {
            return [.key(KeyStroke(usage: usage, isDown: false))]
        }
        return []
    }

    @discardableResult
    public mutating func clearModifiers() -> [SoftKeyboardOutput] {
        let held = latchable.filter { latch(of: $0) == .locked }
        latches = [:]
        return held.reversed().compactMap { modifier in
            SoftKeyboardConstants.usageByModifier[modifier].map { .key(KeyStroke(usage: $0, isDown: false)) }
        }
    }

    public mutating func resetWord() {
        currentWord = ""
    }

    public mutating func press(_ key: SoftKeyboardKey) -> [SoftKeyboardOutput] {
        let layered = latch(of: .function) != .off ? SoftKeyboardConstants.functionLayerUsageByKey[key] : nil
        if key == .backspace, !hasActiveModifier {
            currentWord = String(currentWord.dropLast())
        } else {
            currentWord = ""
        }
        let modifiers = onceModifiers.filter { layered == nil || $0 != .function }
        consumeOnceLatches()
        return stroke(usage: layered ?? key.usage, modifiers: modifiers)
    }

    public mutating func pressFunctionKey(_ number: Int) -> [SoftKeyboardOutput] {
        let usages = SoftKeyboardConstants.functionKeyUsages
        guard usages.indices.contains(number - 1) else { return [] }
        let modifiers = onceModifiers.filter { $0 != .function }
        consumeOnceLatches()
        currentWord = ""
        return stroke(usage: usages[number - 1], modifiers: modifiers)
    }

    public mutating func type(_ text: String) -> [SoftKeyboardOutput] {
        var outputs: [SoftKeyboardOutput] = []
        var pending = ""
        for character in text {
            let modifiers = onceModifiers
            if let key = SoftKeyboardConstants.keyByCharacter[character] {
                outputs += chunks(of: pending)
                pending = ""
                consumeOnceLatches()
                currentWord = ""
                outputs += stroke(usage: key.usage, modifiers: modifiers)
            } else if hasShortcutModifier, let mapped = SoftKeyboardConstants.strokeByCharacter[character] {
                outputs += chunks(of: pending)
                pending = ""
                consumeOnceLatches()
                currentWord = ""
                outputs += stroke(usage: mapped.usage, modifiers: mapped.needsShift ? modifiers + [.shift] : modifiers)
            } else {
                if !modifiers.isEmpty {
                    consumeOnceLatches()
                }
                pending.append(character)
                track(character)
            }
        }
        return outputs + chunks(of: pending)
    }

    public mutating func accept(_ word: String) -> [SoftKeyboardOutput] {
        guard !hasShortcutModifier, !word.isEmpty else { return [] }
        let erase = currentWord.flatMap { _ in
            [SoftKeyboardOutput.key(KeyStroke(usage: SoftKeyboardKey.backspace.usage, isDown: true)),
             .key(KeyStroke(usage: SoftKeyboardKey.backspace.usage, isDown: false))]
        }
        currentWord = ""
        return erase + chunks(of: word + " ")
    }

    private var activeModifiers: [KeyModifier] {
        latchable.filter { latch(of: $0) != .off }
    }

    private var onceModifiers: [KeyModifier] {
        latchable.filter { latch(of: $0) == .once }
    }

    private mutating func track(_ character: Character) {
        if character.isLetter || character.isNumber {
            currentWord.append(character)
        } else {
            currentWord = ""
        }
    }

    private mutating func consumeOnceLatches() {
        for (modifier, latch) in latches where latch == .once {
            latches[modifier] = .off
        }
    }

    private func stroke(usage: UInt16, modifiers: [KeyModifier]) -> [SoftKeyboardOutput] {
        let unique = modifiers.reduce(into: [KeyModifier]()) { result, modifier in
            if !result.contains(modifier) { result.append(modifier) }
        }
        let modifierUsages = unique.compactMap { SoftKeyboardConstants.usageByModifier[$0] }
        let downs = modifierUsages.map { SoftKeyboardOutput.key(KeyStroke(usage: $0, isDown: true)) }
        let ups = modifierUsages.reversed().map { SoftKeyboardOutput.key(KeyStroke(usage: $0, isDown: false)) }
        return downs + [.key(KeyStroke(usage: usage, isDown: true)), .key(KeyStroke(usage: usage, isDown: false))] + ups
    }

    private func chunks(of text: String) -> [SoftKeyboardOutput] {
        var outputs: [SoftKeyboardOutput] = []
        var chunk = ""
        var chunkBytes = 0
        for character in text {
            let bytes = String(character).utf8.count
            guard bytes <= maxTextByteCount else { continue }
            if chunkBytes + bytes > maxTextByteCount {
                outputs.append(.text(chunk))
                chunk = ""
                chunkBytes = 0
            }
            chunk.append(character)
            chunkBytes += bytes
        }
        if !chunk.isEmpty {
            outputs.append(.text(chunk))
        }
        return outputs
    }
}
