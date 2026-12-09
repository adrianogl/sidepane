import SidePaneKit
import SwiftUI

struct SoundSettings: View {
    let deviceName: String
    let isOn: Bool
    let outputName: String
    let usage: MacMediaUsage?
    let onToggle: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PanelToggleRow(title: String(format: MediaUIConstants.soundToggleTitle, deviceName), isOn: isOn, action: onToggle)
            if isOn {
                PanelSeparator()
                PanelValueRow(title: MediaUIConstants.outputRowTitle, value: outputName, showsChevron: true)
                    .accessibilityHidden(true)
                    .overlay(AudioRoutePicker(accessibilityLabel: "\(MediaUIConstants.outputRowTitle) \(outputName)"))
                if let usage {
                    PanelSeparator()
                    PanelValueRow(title: MediaUIConstants.playingRowTitle, value: usage.playingSummary)
                    ForEach(usage.outputWarnings, id: \.self) { warning in
                        PanelSeparator()
                        MediaWarningView(warning: warning)
                    }
                }
            }
        }
    }
}
