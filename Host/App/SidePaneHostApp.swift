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
    }
}
