import Foundation
import SidePaneKit

final class HostClipboard {
    var onSend: (ClipboardItem) -> Void = { _ in }
    var onNotice: (String?) -> Void = { _ in }
    private let conversionQueue = DispatchQueue(label: ClipboardConstants.conversionQueueLabel, qos: .utility)
    private var echoGuard = ClipboardEchoGuard()
    private var timer: DispatchSourceTimer?
    private var isEnabled = false
    private var isConnected = false
    private var generation = 0
    private var convertingChangeCount: Int?

    func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        restartPolling()
    }

    func sessionStarted() {
        isConnected = true
        restartPolling()
    }

    func sessionEnded() {
        isConnected = false
        restartPolling()
    }

    func apply(_ item: ClipboardItem) {
        guard isEnabled, isConnected else { return }
        let generation = generation
        conversionQueue.async {
            let tiff = MacPasteboard.tiffData(for: item)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == generation else { return }
                let changeCount = MacPasteboard.write(item, tiff: tiff)
                self.echoGuard.markApplied(changeCount: changeCount, digest: item.digest)
                NSLog("SidePane: clipboard received kind=%@ bytes=%d", String(describing: item.kind), item.data.count)
            }
        }
    }

    private func restartPolling() {
        generation += 1
        convertingChangeCount = nil
        timer?.cancel()
        timer = nil
        guard isEnabled, isConnected else { return }
        echoGuard.markHandled(changeCount: MacPasteboard.changeCount)
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + ClipboardConstants.pollInterval, repeating: ClipboardConstants.pollInterval)
        timer.setEventHandler { [weak self] in self?.poll() }
        timer.resume()
        self.timer = timer
    }

    private func poll() {
        let changeCount = MacPasteboard.changeCount
        guard !echoGuard.isHandled(changeCount: changeCount), changeCount != convertingChangeCount else { return }
        handle(MacPasteboard.read(), changeCount: changeCount)
    }

    private func handle(_ result: PasteboardReadResult, changeCount: Int) {
        switch result {
        case let .item(item):
            let digest = item.digest
            guard echoGuard.shouldSend(changeCount: changeCount, digest: digest) else {
                echoGuard.markHandled(changeCount: changeCount)
                return
            }
            echoGuard.markSent(changeCount: changeCount, digest: digest)
            NSLog("SidePane: clipboard sending kind=%@ bytes=%d", String(describing: item.kind), item.data.count)
            onNotice(nil)
            onSend(item)
        case let .image(data):
            convert(data, changeCount: changeCount)
        case .concealed:
            echoGuard.markHandled(changeCount: changeCount)
            NSLog("SidePane: clipboard concealed item skipped")
        case .unsupported:
            echoGuard.markHandled(changeCount: changeCount)
            NSLog("SidePane: clipboard unsupported item skipped")
        case let .tooLarge(kind):
            echoGuard.markHandled(changeCount: changeCount)
            NSLog("SidePane: clipboard item too large kind=%@", String(describing: kind))
            onNotice(kind == .text ? "Texto grande demais para o iPad (máx. 4 MB)." : "Imagem grande demais para o iPad (máx. 16 MB).")
        }
    }

    private func convert(_ data: Data, changeCount: Int) {
        convertingChangeCount = changeCount
        let generation = generation
        conversionQueue.async {
            let result = MacPasteboard.encodeImage(data)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == generation, self.convertingChangeCount == changeCount else { return }
                self.convertingChangeCount = nil
                guard MacPasteboard.changeCount == changeCount else { return }
                self.handle(result, changeCount: changeCount)
            }
        }
    }
}
