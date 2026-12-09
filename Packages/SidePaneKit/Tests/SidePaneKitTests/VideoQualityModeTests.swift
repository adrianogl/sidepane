import Testing
@testable import SidePaneKit

struct VideoQualityModeTests {
    private let second: UInt64 = 1_000_000_000
    private let lan = 40_000_000
    private let weak = 12_000_000

    private func ladder(level: Int) -> QualityLadder {
        var ladder = QualityLadder()
        var now = 100 * second
        for _ in 0..<level {
            ladder.update(isStressed: true, isWorsening: true, now: now)
            now += 4 * second
        }
        return ladder
    }

    @Test func autoKeepsTheCurrentLadder() {
        let mode = VideoQualityMode.auto
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 0)) == StreamTarget(bitRate: 40_000_000, frameRate: 60))
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 1)) == StreamTarget(bitRate: 24_000_000, frameRate: 60))
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 2)) == StreamTarget(bitRate: 14_000_000, frameRate: 30))
    }

    @Test func smoothKeepsSixtyFramesAndCapsBitRate() {
        let mode = VideoQualityMode.smooth
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 0)) == StreamTarget(bitRate: 15_000_000, frameRate: 60))
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 1)) == StreamTarget(bitRate: 9_000_000, frameRate: 60))
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 2)) == StreamTarget(bitRate: 5_250_000, frameRate: 60))
    }

    @Test func smoothKeepsALowerBaseBitRate() {
        #expect(VideoQualityMode.smooth.target(baseBitRate: weak, baseFrameRate: 60, quality: ladder(level: 0)) == StreamTarget(bitRate: 12_000_000, frameRate: 60))
    }

    @Test func sharpDropsFrameRateBeforeBitRate() {
        let mode = VideoQualityMode.sharp
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 0)) == StreamTarget(bitRate: 40_000_000, frameRate: 60))
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 1)) == StreamTarget(bitRate: 40_000_000, frameRate: 30))
        #expect(mode.target(baseBitRate: lan, baseFrameRate: 60, quality: ladder(level: 2)) == StreamTarget(bitRate: 25_000_000, frameRate: 30))
    }

    @Test func sharpRespectsTheLinkCeiling() {
        #expect(VideoQualityMode.sharp.target(baseBitRate: weak, baseFrameRate: 60, quality: ladder(level: 0)) == StreamTarget(bitRate: 12_000_000, frameRate: 60))
        #expect(VideoQualityMode.sharp.target(baseBitRate: weak, baseFrameRate: 60, quality: ladder(level: 2)) == StreamTarget(bitRate: 12_000_000, frameRate: 30))
    }

    @Test func sharpNeverGoesAboveTheCeiling() {
        #expect(VideoQualityMode.sharp.target(baseBitRate: 80_000_000, baseFrameRate: 60, quality: ladder(level: 0)).bitRate == 40_000_000)
    }
}
