import SwiftUI
import UIKit

struct KeyboardPreview: UIViewRepresentable {
    func makeUIView(context: Context) -> KeyboardPreviewHost {
        KeyboardPreviewHost()
    }

    func updateUIView(_ uiView: KeyboardPreviewHost, context: Context) {}
}

final class KeyboardPreviewHost: UIView {
    private let input = SoftKeyboardInputView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .systemBackground
        addSubview(input)
    }

    required init?(coder: NSCoder) { nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        DispatchQueue.main.async { [input] in _ = input.becomeFirstResponder() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.saveReferenceSnapshot() }
    }

    private func saveReferenceSnapshot() {
        let keyboard = MacKeyboardView()
        keyboard.overrideUserInterfaceStyle = traitCollection.userInterfaceStyle
        let width = MacKeyboardConstants.referenceWidth
        let frame = CGRect(x: 0, y: 0, width: width, height: MacKeyboardMetrics(width: width).totalHeight)
        keyboard.frame = frame
        keyboard.layoutIfNeeded()
        keyboard.frame = frame
        keyboard.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: keyboard.bounds, format: format).image { context in
            keyboard.layer.render(in: context.cgContext)
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("keyboard-reference.png")
        try? image.pngData()?.write(to: url)
        keyboard.render(MacKeyboardState(isDictating: true))
        for step in 0..<MacKeyboardConstants.waveformBarCount {
            keyboard.pushDictationLevel(Float(abs(sin(Double(step) * 0.6))) * 0.9)
        }
        keyboard.layoutIfNeeded()
        let dictating = UIGraphicsImageRenderer(bounds: keyboard.bounds, format: format).image { context in
            keyboard.layer.render(in: context.cgContext)
        }
        try? dictating.pngData()?.write(to: FileManager.default.temporaryDirectory.appendingPathComponent("keyboard-dictating.png"))
    }
}
