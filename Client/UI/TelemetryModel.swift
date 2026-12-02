import SwiftUI

@MainActor
final class TelemetryModel: ObservableObject {
    @Published private(set) var snapshot = TelemetrySnapshot.empty
    @Published private(set) var isVisible = false
    var onVisibilityChange: ((Bool) -> Void)?

    func toggle() {
        setVisible(!isVisible)
    }

    func setVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        isVisible = visible
        onVisibilityChange?(visible)
    }

    func update(_ snapshot: TelemetrySnapshot) {
        guard isVisible else { return }
        self.snapshot = snapshot
    }
}
