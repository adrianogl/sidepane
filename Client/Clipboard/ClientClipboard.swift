import Foundation
import SidePaneKit

@MainActor
final class ClientClipboard {
    var onSend: (ClipboardItem) -> Void = { _ in }
    var onNotice: (String) -> Void = { _ in }
    private var echoGuard = ClipboardEchoGuard(handledChangeCount: UserDefaults.standard.object(forKey: ClipboardConstants.handledChangeCountKey) as? Int)
    private var isEnabled = false
    private var hasReceivedSync = false
    private var didShowPermissionNotice = false

    func sessionStarted() {
        isEnabled = false
        hasReceivedSync = false
    }

    func sessionEnded() {
        isEnabled = false
    }

    func syncChanged(_ enabled: Bool) {
        let isFirstSync = !hasReceivedSync
        hasReceivedSync = true
        isEnabled = enabled
        EventLog.write("clipboard sync \(enabled ? "on" : "off")")
        guard enabled else { return }
        guard isFirstSync else {
            markHandled(IPadPasteboard.changeCount)
            return
        }
        sendIfChanged()
    }

    func apply(_ item: ClipboardItem) {
        guard isEnabled else { return }
        let changeCount = IPadPasteboard.write(item)
        echoGuard.markApplied(changeCount: changeCount, digest: item.digest)
        persist()
        EventLog.write("clipboard received \(item.kind) \(item.data.count) bytes")
    }

    private func sendIfChanged() {
        let changeCount = IPadPasteboard.changeCount
        guard !echoGuard.isHandled(changeCount: changeCount), IPadPasteboard.hasContent else { return }
        switch IPadPasteboard.read() {
        case let .item(item):
            let digest = item.digest
            guard echoGuard.shouldSend(changeCount: changeCount, digest: digest) else {
                markHandled(changeCount)
                return
            }
            echoGuard.markSent(changeCount: changeCount, digest: digest)
            persist()
            EventLog.write("clipboard sending \(item.kind) \(item.data.count) bytes")
            onSend(item)
        case let .tooLarge(kind):
            markHandled(changeCount)
            EventLog.write("clipboard item too large \(kind)")
            onNotice(kind == .text ? "Texto grande demais para o Mac (máx. 4 MB)." : "Imagem grande demais para o Mac (máx. 16 MB).")
        case .unavailable:
            markHandled(changeCount)
            EventLog.write("clipboard read refused")
            guard !didShowPermissionNotice else { return }
            didShowPermissionNotice = true
            onNotice("Para mandar ao Mac o que você copia no iPad, permita em Ajustes › SidePane › Colar de Outros Apps.")
        }
    }

    private func markHandled(_ changeCount: Int) {
        echoGuard.markHandled(changeCount: changeCount)
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(echoGuard.handledChangeCount, forKey: ClipboardConstants.handledChangeCountKey)
    }
}
