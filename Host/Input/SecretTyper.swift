import AppKit
import Carbon
import CoreGraphics
import Foundation
import SidePaneKit

final class SecretTyper {
    private let queue: DispatchQueue
    private let source = CGEventSource(stateID: .hidSystemState)
    private var isTyping = false

    init(queue: DispatchQueue) {
        self.queue = queue
        source?.keyboardType = CGEventSourceKeyboardType(LMGetKbdType())
    }

    func type(_ text: String, before: @escaping () -> Void, completion: @escaping (SecretTextResult) -> Void) {
        guard !isTyping else { return }
        isTyping = true
        DispatchQueue.main.async { [self] in
            let strokes = KeyboardLayoutMap.current()?.strokes(for: text)
            let frontmostBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
            queue.async { [self] in
                guard !InputConstants.terminalBundleIDs.contains(frontmostBundleID) else { return finish(.noSecureField, completion) }
                guard IsSecureEventInputEnabled() else { return finish(.noSecureField, completion) }
                guard let strokes else { return finish(.unsupportedCharacter, completion) }
                before()
                let returnStroke = LayoutKeyStroke(keyCode: CGKeyCode(kVK_Return), flags: [])
                post(events(for: strokes + [returnStroke])) { [self] completed in
                    finish(completed ? .typed : .noSecureField, completion)
                }
            }
        }
    }

    private func finish(_ result: SecretTextResult, _ completion: (SecretTextResult) -> Void) {
        isTyping = false
        completion(result)
    }

    private func events(for strokes: [LayoutKeyStroke]) -> [CGEvent] {
        strokes.flatMap { stroke -> [CGEvent] in
            let modifierKeys = modifierKeyCodes(for: stroke.flags)
            let modifiersDown = modifierKeys.compactMap { flagsChanged($0, flags: stroke.flags) }
            let key = [true, false].compactMap { isDown -> CGEvent? in
                let event = CGEvent(keyboardEventSource: source, virtualKey: stroke.keyCode, keyDown: isDown)
                event?.flags = stroke.flags
                return event
            }
            let modifiersUp = modifierKeys.reversed().compactMap { flagsChanged($0, flags: []) }
            return modifiersDown + key + modifiersUp
        }
    }

    private func modifierKeyCodes(for flags: CGEventFlags) -> [CGKeyCode] {
        var keys: [CGKeyCode] = []
        if flags.contains(.maskShift) { keys.append(CGKeyCode(kVK_Shift)) }
        if flags.contains(.maskAlternate) { keys.append(CGKeyCode(kVK_Option)) }
        return keys
    }

    private func flagsChanged(_ keyCode: CGKeyCode, flags: CGEventFlags) -> CGEvent? {
        let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: !flags.isEmpty)
        event?.type = .flagsChanged
        event?.flags = flags
        return event
    }

    private func post(_ events: [CGEvent], then done: @escaping (Bool) -> Void) {
        guard let first = events.first else { return done(true) }
        guard IsSecureEventInputEnabled() else { return done(false) }
        first.post(tap: .cghidEventTap)
        queue.asyncAfter(deadline: .now() + InputConstants.secretKeyIntervalSeconds) { [self] in
            post(Array(events.dropFirst()), then: done)
        }
    }
}
