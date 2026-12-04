import SwiftUI

@main
struct SidePaneHostApp: App {
    @State private var state = HostState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(state: state)
        } label: {
            Image(state.status.menuBarImageName)
        }

        Window(HostUIConstants.pairingWindowTitle, id: HostUIConstants.pairingWindowID) {
            PairingView(state: state)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(state.pairing == nil ? .suppressed : .presented)
    }
}
