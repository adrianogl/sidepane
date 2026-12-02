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
            let hosts = results.compactMap(DiscoveredHost.init(result:)).sorted { $0.name < $1.name }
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
