import SwiftUI

struct MenuBarView: View {
    let state: HostState

    var body: some View {
        Text(state.status.title)
        Divider()
        Button("Sair do SidePane") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
