import Foundation
import SidePaneKit

final class MicToneTest {
    private let queue = DispatchQueue(label: MicConstants.toneQueueLabel, qos: .userInteractive)
    private let playout = MicPlayout()
    private var player: MicPlayer?
    private var timer: DispatchSourceTimer?
    private var sequence: UInt32 = 0
    private var phase = 0.0

    func start() throws {
        let player = try MicPlayer(playout: playout) { reason in
            NSLog("SidePane: mic tone test output failed: %@", String(describing: reason))
        }
        try player.start()
        self.player = player
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.schedule(deadline: .now(), repeating: MicConstants.toneInterval)
        timer.setEventHandler { [weak self] in self?.pushFrame() }
        timer.resume()
        self.timer = timer
        NSLog("SidePane: mic tone test playing %.0f Hz on BlackHole", MicConstants.toneFrequency)
    }

    private func pushFrame() {
        let step = 2 * Double.pi * MicConstants.toneFrequency / Double(WireConstants.audioSampleRate)
        var samples = [Float](repeating: 0, count: WireConstants.audioFrameSamples)
        for index in samples.indices {
            samples[index] = Float(sin(phase)) * MicConstants.toneAmplitude
            phase += step
        }
        phase = phase.truncatingRemainder(dividingBy: 2 * Double.pi)
        playout.push(samples, sequence: sequence)
        sequence &+= 1
    }
}
