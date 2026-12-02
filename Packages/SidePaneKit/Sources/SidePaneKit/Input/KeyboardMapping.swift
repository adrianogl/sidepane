public enum KeyboardMapping {
    public static func virtualKey(forHIDUsage usage: UInt16) -> UInt16? {
        KeyboardConstants.virtualKeyByHIDUsage[usage]
    }

    public static func modifier(forHIDUsage usage: UInt16) -> KeyModifier? {
        KeyboardConstants.modifierByHIDUsage[usage]
    }

    public static func isArrow(hidUsage usage: UInt16) -> Bool {
        KeyboardConstants.arrowHIDUsages.contains(usage)
    }

    public static func isFunctionKey(hidUsage usage: UInt16) -> Bool {
        KeyboardConstants.functionHIDUsages.contains(usage)
    }
}
