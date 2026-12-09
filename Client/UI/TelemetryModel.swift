import SwiftUI

@MainActor
final class TelemetryModel: ObservableObject {
    @Published private(set) var snapshot = TelemetrySnapshot.empty
    @Published private(set) var isVisible = false
    private var latest = TelemetrySnapshot.empty

    func toggle() {
        setVisible(!isVisible)
    }

    func setVisible(_ visible: Bool) {
        guard visible != isVisible else { return }
        isVisible = visible
        if visible { snapshot = latest }
    }

    func update(_ snapshot: TelemetrySnapshot) {
        latest = snapshot
        guard isVisible else { return }
        self.snapshot = snapshot
    }
}
