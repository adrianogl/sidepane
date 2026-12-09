import Foundation
import Testing
@testable import SidePaneKit

struct AudioLevelTests {
    @Test func silenceIsZero() {
        #expect(AudioLevel.normalized([Float](repeating: 0, count: 480)) == 0)
        #expect(AudioLevel.normalized([Float]()) == 0)
    }

    @Test func fullScaleIsOne() {
        #expect(AudioLevel.normalized([Float](repeating: 1, count: 480)) == 1)
    }

    @Test func speechLevelSitsInTheMiddle() {
        let speech = (0..<480).map { Float(sin(Double($0) / 8)) * 0.05 }
        let level = AudioLevel.normalized(speech)
        #expect(level > 0.3 && level < 0.9)
    }

    @Test func louderIsHigher() {
        let quiet = [Float](repeating: 0.005, count: 480)
        let loud = [Float](repeating: 0.05, count: 480)
        #expect(AudioLevel.normalized(loud) > AudioLevel.normalized(quiet))
    }
}
