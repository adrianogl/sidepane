import Foundation
import Network
import SidePaneKit

final class HostBrowser {
    var onChange: (([DiscoveredHost]) -> Void)?
    private var browser: NWBrowser?

    func start() {
        guard browser == nil else { return }
        let descriptor = NWBrowser.Descriptor.bonjourWithTXTRecord(type: SidePaneConstants.bonjourServiceType, domain: nil)
        let browser = NWBrowser(for: descriptor, using: .tcp)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let discovered = results.compactMap(DiscoveredHost.init(result:))
            let hosts = Dictionary(grouping: discovered, by: \.name)
                .compactMap { _, duplicates in duplicates.first { $0.fingerprint != nil } ?? duplicates.first }
                .sorted { $0.name < $1.name }
            if hosts.count != discovered.count {
                EventLog.write("bonjour returned \(discovered.count) results for \(hosts.count) hosts")
            }
            self?.onChange?(hosts)
        }
        browser.stateUpdateHandler = { state in
            guard case let .failed(error) = state else { return }
            NSLog("SidePane: browser failed %@", "\(error)")
        }
        browser.start(queue: .main)
        self.browser = browser
    }

    func stop() {
        browser?.cancel()
        browser = nil
    }
}
