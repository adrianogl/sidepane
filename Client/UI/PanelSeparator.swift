import SwiftUI

struct PanelSeparator: View {
    var body: some View {
        Rectangle()
            .fill(.white.opacity(UIConstants.panelSeparatorOpacity))
            .frame(height: 1)
    }
}
