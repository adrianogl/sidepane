import Combine
import Foundation
import SidePaneKit

final class MicLevelMeter: ObservableObject, @unchecked Sendable {
    static let shared = MicLevelMeter()

    @Published private(set) var level: Float = 0
    private var pending: Float = 0
    private var lastPublish: UInt64 = 0

    func record(_ samples: [Float]) {
        pending = max(pending, AudioLevel.normalized(samples))
        let now = DispatchTime.now().uptimeNanoseconds
        guard now - lastPublish >= MicConstants.levelPublishInterval else { return }
        lastPublish = now
        let value = pending
        pending = 0
        DispatchQueue.main.async { self.level = value }
    }

    func reset() {
        pending = 0
        DispatchQueue.main.async { self.level = 0 }
    }
}
