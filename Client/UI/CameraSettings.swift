import AVFoundation
import SwiftUI

struct CameraSettings: View {
    let deviceName: String
    let isOn: Bool
    let lenses: [CameraLens]
    let lens: CameraLens
    let previewSession: AVCaptureSession?
    let previewLens: CameraLens
    let onToggle: () -> Void
    let onSelectLens: (CameraLens) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            PanelToggleRow(title: String(format: MediaUIConstants.cameraToggleTitle, deviceName), isOn: isOn, action: onToggle)
            if isOn {
                PanelSeparator()
                lensRow
            }
            if showsPreview, let previewSession {
                CameraPreview(session: previewSession, lens: previewLens)
                    .aspectRatio(UIConstants.cameraPreviewAspectRatio, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius - UIConstants.cameraPreviewInset, style: .continuous))
                    .padding([.horizontal, .bottom], UIConstants.cameraPreviewInset)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: UIConstants.cameraPreviewEnterScale, anchor: .top)))
                    .accessibilityHidden(true)
            }
        }
        .animation(.easeInOut(duration: UIConstants.panelAnimationDuration), value: showsPreview)
    }

    private var showsPreview: Bool {
        isOn && previewSession != nil
    }

    @ViewBuilder
    private var lensRow: some View {
        if lenses.count > 1 {
            Menu {
                ForEach(lenses) { item in
                    Toggle(item.title, isOn: Binding(get: { item == lens }, set: { _ in onSelectLens(item) }))
                }
            } label: {
                PanelValueRow(title: MediaUIConstants.cameraPickerTitle, value: lens.title, showsChevron: true)
            }
            .buttonStyle(.plain)
        } else {
            PanelValueRow(title: MediaUIConstants.cameraPickerTitle, value: lens.title)
        }
    }
}
