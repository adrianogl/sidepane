import AppKit
import CoreGraphics
import Foundation
import SidePaneKit

final class KeyboardInjector {
    private let queue: DispatchQueue
    private let source = CGEventSource(stateID: .hidSystemState)
    private var pressed = Set<UInt16>()
    private var capsLockOn = false
    private var repeatTimer: DispatchSourceTimer?
    private var repeatingUsage: UInt16?

    init(queue: DispatchQueue) {
        self.queue = queue
    }

    func handle(usage: UInt16, isDown: Bool) {
        if let keyType = InputConstants.mediaKeyTypeByUsage[usage] {
            MediaKeyPoster.post(keyType: keyType, isDown: isDown)
            return
        }
        guard let virtualKey = KeyboardMapping.virtualKey(forHIDUsage: usage) else { return }
        if isDown {
            guard pressed.insert(usage).inserted else { return }
        } else {
            guard pressed.remove(usage) != nil else { return }
        }
        if let modifier = KeyboardMapping.modifier(forHIDUsage: usage) {
            if modifier == .capsLock {
                guard isDown else { return }
                capsLockOn.toggle()
            }
            postFlagsChanged(virtualKey)
            return
        }
        post(usage: usage, virtualKey: virtualKey, isDown: isDown, isRepeat: false)
        if isDown {
            startRepeating(usage: usage, virtualKey: virtualKey)
        } else if repeatingUsage == usage {
            stopRepeating()
        }
    }

    func type(_ text: String) {
        var chunk: [UniChar] = []
        for character in text {
            let units = Array(String(character).utf16)
            if !chunk.isEmpty, chunk.count + units.count > InputConstants.maxUnicodeStringLength {
                postUnicode(chunk)
                chunk = []
            }
            chunk += units
        }
        if !chunk.isEmpty {
            postUnicode(chunk)
        }
    }

    var heldModifierFlags: CGEventFlags {
        currentFlags().subtracting(.maskAlphaShift)
    }

    func releaseAll() {
        stopRepeating()
        let held = pressed
        pressed.removeAll()
        for usage in held {
            guard let virtualKey = KeyboardMapping.virtualKey(forHIDUsage: usage) else { continue }
            if KeyboardMapping.modifier(forHIDUsage: usage) != nil {
                postFlagsChanged(virtualKey)
            } else {
                post(usage: usage, virtualKey: virtualKey, isDown: false, isRepeat: false)
            }
        }
    }

    private func startRepeating(usage: UInt16, virtualKey: UInt16) {
        stopRepeating()
        repeatingUsage = usage
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(
            deadline: .now() + NSEvent.keyRepeatDelay,
            repeating: max(NSEvent.keyRepeatInterval, InputConstants.minKeyRepeatIntervalSeconds)
        )
        timer.setEventHandler { [weak self] in
            self?.post(usage: usage, virtualKey: virtualKey, isDown: true, isRepeat: true)
        }
        timer.resume()
        repeatTimer = timer
    }

    private func stopRepeating() {
        repeatTimer?.cancel()
        repeatTimer = nil
        repeatingUsage = nil
    }

    private func post(usage: UInt16, virtualKey: UInt16, isDown: Bool, isRepeat: Bool) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: isDown) else { return }
        var flags = currentFlags()
        if KeyboardMapping.isArrow(hidUsage: usage) {
            flags.insert(.maskNumericPad)
        }
        if KeyboardMapping.isFunctionKey(hidUsage: usage) {
            flags.insert(.maskSecondaryFn)
        }
        event.flags = flags
        if isRepeat {
            event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        }
        event.post(tap: .cghidEventTap)
    }

    private func postUnicode(_ units: [UniChar]) {
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: InputConstants.unicodeTextVirtualKey, keyDown: isDown) else { continue }
            event.flags = []
            units.withUnsafeBufferPointer { buffer in
                event.keyboardSetUnicodeString(stringLength: buffer.count, unicodeString: buffer.baseAddress)
            }
            event.post(tap: .cghidEventTap)
        }
    }

    private func postFlagsChanged(_ virtualKey: UInt16) {
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true) else { return }
        event.type = .flagsChanged
        event.flags = currentFlags()
        event.post(tap: .cghidEventTap)
    }

    private func currentFlags() -> CGEventFlags {
        var flags: CGEventFlags = capsLockOn ? .maskAlphaShift : []
        for usage in pressed {
            switch KeyboardMapping.modifier(forHIDUsage: usage) {
            case .control: flags.insert(.maskControl)
            case .shift: flags.insert(.maskShift)
            case .option: flags.insert(.maskAlternate)
            case .command: flags.insert(.maskCommand)
            case .function: flags.insert(.maskSecondaryFn)
            case .capsLock, nil: break
            }
        }
        return flags
    }
}
