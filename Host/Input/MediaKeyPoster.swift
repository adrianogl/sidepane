import AppKit

enum MediaKeyPoster {
    static func post(keyType: Int32, isDown: Bool) {
        let state = isDown ? InputConstants.mediaKeyDownState : InputConstants.mediaKeyUpState
        let data1 = Int((keyType << 16) | state)
        guard let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(state)),
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: InputConstants.mediaKeySubtype,
            data1: data1,
            data2: -1
        ) else { return }
        event.cgEvent?.post(tap: .cghidEventTap)
    }
}
