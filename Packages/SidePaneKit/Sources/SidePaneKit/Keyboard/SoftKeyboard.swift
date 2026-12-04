public struct SoftKeyboard: Sendable {
    private let maxTextByteCount: Int

    public init(maxTextByteCount: Int = ControlConstants.maxTextByteCount) {
        self.maxTextByteCount = max(maxTextByteCount, 4)
    }

    public func press(_ key: SoftKeyboardKey) -> [SoftKeyboardOutput] {
        [.key(KeyStroke(usage: key.usage, isDown: true)), .key(KeyStroke(usage: key.usage, isDown: false))]
    }

    public func type(_ text: String) -> [SoftKeyboardOutput] {
        var outputs: [SoftKeyboardOutput] = []
        var pending = ""
        for character in text {
            guard let key = SoftKeyboardConstants.keyByCharacter[character] else {
                pending.append(character)
                continue
            }
            outputs += chunks(of: pending)
            pending = ""
            outputs += press(key)
        }
        return outputs + chunks(of: pending)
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
