import SidePaneKit
import SwiftUI

struct MediaPreview: View {
    private struct Scenario: Identifiable {
        let id: String
        let outputName: String
        let isMicOn: Bool
        let isCameraOn: Bool
        let usage: MacMediaUsage
    }

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            HStack(alignment: .top, spacing: UIConstants.panelSpacing) {
                ForEach(Self.scenarios) { scenario in
                    VStack(alignment: .leading, spacing: UIConstants.panelSpacing) {
                        PanelSection(title: MediaUIConstants.soundSectionTitle) {
                            SoundSettings(deviceName: Self.deviceName, isOn: true, outputName: scenario.outputName, usage: scenario.usage, onToggle: {})
                        }
                        PanelSection(title: MediaUIConstants.micSectionTitle) {
                            MicSettings(
                                deviceName: Self.deviceName,
                                isOn: scenario.isMicOn,
                                inputs: [Self.builtInMic],
                                input: Self.builtInMic,
                                usage: scenario.usage,
                                onToggle: {},
                                onSelectInput: { _ in },
                                onUseAsDefault: {}
                            )
                        }
                        PanelSection(title: MediaUIConstants.cameraSectionTitle, footer: scenario.isCameraOn ? MediaUIConstants.cameraHint : nil) {
                            CameraSettings(
                                deviceName: Self.deviceName,
                                isOn: scenario.isCameraOn,
                                lenses: CameraLens.allCases,
                                lens: .front,
                                previewSession: nil,
                                previewLens: .front,
                                onToggle: {},
                                onSelectLens: { _ in }
                            )
                        }
                    }
                    .frame(width: UIConstants.panelWidth - 2 * UIConstants.panelHorizontalPadding)
                }
            }
            .foregroundStyle(Color(uiColor: UIColor(hex: UIConstants.primaryTextHex)))
            .padding(UIConstants.panelHorizontalPadding)
        }
        .background(Color(uiColor: UIColor(hex: UIConstants.panelBackgroundHex)))
    }

    private static let deviceName = "iPad"
    private static let builtInMic = MicInput(id: "built-in", name: deviceName, isBluetooth: false)

    private static let scenarios = [
        Scenario(
            id: "ok",
            outputName: deviceName,
            isMicOn: true,
            isCameraOn: true,
            usage: MacMediaUsage(micApps: ["Zoom"], otherMicApps: [], isBlackHoleDefaultInput: true, defaultInputName: MediaUIConstants.blackHoleName, outputApps: ["Spotify", "Safari"], otherOutputApps: [])
        ),
        Scenario(
            id: "bad",
            outputName: "AirPods Pro",
            isMicOn: true,
            isCameraOn: false,
            usage: MacMediaUsage(
                micApps: [],
                otherMicApps: [DeviceApp(app: "Zoom", device: "Microfone do MacBook Pro")],
                isBlackHoleDefaultInput: false,
                defaultInputName: "Microfone do MacBook Pro",
                outputApps: ["Spotify"],
                otherOutputApps: [DeviceApp(app: "Zoom", device: "Alto-falantes do MacBook Pro")]
            )
        ),
        Scenario(id: "min", outputName: "AirPods Pro", isMicOn: false, isCameraOn: false, usage: .idle),
    ]
}
