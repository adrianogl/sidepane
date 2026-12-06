import Testing
@testable import SidePaneKit

struct QualityLadderTests {
    private let second: UInt64 = 1_000_000_000

    @Test func startsAtFullQuality() {
        let ladder = QualityLadder()
        #expect(ladder.level == 0)
        #expect(ladder.bitRateFactor == 1.0)
        #expect(!ladder.isLowest)
    }

    @Test func firstStressStepsDownAtOnce() {
        var ladder = QualityLadder()
        let changed1 = ladder.update(isStressed: true, isWorsening: true, now: 100 * second)
        #expect(changed1 == true)
        #expect(ladder.level == 1)
        #expect(ladder.bitRateFactor == 0.6)
    }

    @Test func nextStepDownWaitsForStepInterval() {
        var ladder = QualityLadder()
        ladder.update(isStressed: true, isWorsening: true, now: 100 * second)
        let changed2 = ladder.update(isStressed: true, isWorsening: true, now: 102 * second)
        #expect(changed2 == false)
        let changed3 = ladder.update(isStressed: true, isWorsening: true, now: 104 * second)
        #expect(changed3 == true)
        #expect(ladder.isLowest)
        let changed4 = ladder.update(isStressed: true, isWorsening: true, now: 200 * second)
        #expect(changed4 == false)
    }

    @Test func recoveryWaitsForHoldAndClimbsOneLevelAtATime() {
        var ladder = QualityLadder()
        ladder.update(isStressed: true, isWorsening: true, now: 100 * second)
        ladder.update(isStressed: true, isWorsening: true, now: 104 * second)
        let changed5 = ladder.update(isStressed: false, isWorsening: false, now: 110 * second)
        #expect(changed5 == false)
        let changed6 = ladder.update(isStressed: false, isWorsening: false, now: 114 * second)
        #expect(changed6 == true)
        #expect(ladder.level == 1)
        let changed7 = ladder.update(isStressed: false, isWorsening: false, now: 120 * second)
        #expect(changed7 == false)
        let changed8 = ladder.update(isStressed: false, isWorsening: false, now: 124 * second)
        #expect(changed8 == true)
        #expect(ladder.level == 0)
    }

    @Test func stressSoonAfterRecoveryDoublesHold() {
        var ladder = QualityLadder()
        ladder.update(isStressed: true, isWorsening: true, now: 100 * second)
        ladder.update(isStressed: false, isWorsening: false, now: 110 * second)
        ladder.update(isStressed: true, isWorsening: true, now: 115 * second)
        #expect(ladder.recoveryHoldNanoseconds == 20 * second)
        let changed9 = ladder.update(isStressed: false, isWorsening: false, now: 130 * second)
        #expect(changed9 == false)
        let changed10 = ladder.update(isStressed: false, isWorsening: false, now: 135 * second)
        #expect(changed10 == true)
    }

    @Test func holdIsCappedAndResetsAfterLongCalm() {
        var ladder = QualityLadder()
        var now = 100 * second
        for _ in 0..<8 {
            ladder.update(isStressed: true, isWorsening: true, now: now)
            now += ladder.recoveryHoldNanoseconds
            ladder.update(isStressed: false, isWorsening: false, now: now)
            now += second
        }
        #expect(ladder.recoveryHoldNanoseconds == 120 * second)
        ladder.update(isStressed: true, isWorsening: true, now: now + 1000 * second)
        #expect(ladder.recoveryHoldNanoseconds == 10 * second)
    }

    @Test func stressWithoutFreshEvidenceHoldsLevel() {
        var ladder = QualityLadder()
        ladder.update(isStressed: true, isWorsening: true, now: 100 * second)
        let changed = ladder.update(isStressed: true, isWorsening: false, now: 110 * second)
        #expect(changed == false)
        #expect(ladder.level == 1)
    }
}
