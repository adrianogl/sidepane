public struct KeyRemapper: Sendable {
    public var swapsCommandAndOption = false
    private var heldOptions = Set<UInt16>()
    private var optionActsAsCommand = false

    public init() {}

    public mutating func translate(usage physicalUsage: UInt16, isDown: Bool) -> [KeyStroke] {
        let usage = swapsCommandAndOption ? KeyRemapConstants.commandOptionSwap[physicalUsage] ?? physicalUsage : physicalUsage
        let stroke = KeyStroke(usage: usage, isDown: isDown)
        if KeyRemapConstants.optionUsages.contains(usage) {
            return translateOption(stroke)
        }
        if isDown, KeyRemapConstants.commandAliasUsages.contains(usage), !heldOptions.isEmpty {
            return switchOptionToCommand() + [stroke]
        }
        return [stroke]
    }

    public mutating func reset() {
        heldOptions.removeAll()
        optionActsAsCommand = false
    }

    private mutating func translateOption(_ stroke: KeyStroke) -> [KeyStroke] {
        if stroke.isDown {
            heldOptions.insert(stroke.usage)
            return optionActsAsCommand ? [] : [stroke]
        }
        heldOptions.remove(stroke.usage)
        guard optionActsAsCommand else { return [stroke] }
        guard heldOptions.isEmpty else { return [] }
        optionActsAsCommand = false
        return [KeyStroke(usage: KeyRemapConstants.commandUsage, isDown: false)]
    }

    private mutating func switchOptionToCommand() -> [KeyStroke] {
        guard !optionActsAsCommand else { return [] }
        optionActsAsCommand = true
        let releases = heldOptions.sorted().map { KeyStroke(usage: $0, isDown: false) }
        return releases + [KeyStroke(usage: KeyRemapConstants.commandUsage, isDown: true)]
    }
}
