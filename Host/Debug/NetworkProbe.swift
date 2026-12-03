import Foundation
import Network
import SidePaneKit

final class NetworkProbe {
    private let connection: NWConnection
    private let queue: DispatchQueue
    private let onFinish: () -> Void
    private var timer: DispatchSourceTimer?
    private var phaseIndex = 0
    private var phaseStart = DispatchTime.now()
    private var sent = 0
    private var isCancelled = false

    init(connection: NWConnection, queue: DispatchQueue, onFinish: @escaping () -> Void) {
        self.connection = connection
        self.queue = queue
        self.onFinish = onFinish
    }

    func start() {
        NSLog("SidePane: probe starting %d phases", ProbeConstants.phases.count)
        startPhase()
    }

    func cancel() {
        isCancelled = true
        timer?.cancel()
        timer = nil
    }

    private func startPhase() {
        guard !isCancelled else { return }
        guard phaseIndex < ProbeConstants.phases.count else {
            finish()
            return
        }
        let phase = ProbeConstants.phases[phaseIndex]
        phaseStart = .now()
        sent = 0
        let interval = phase.burstDatagrams * datagramBits * 1_000_000_000 / bitsPerSecond(phase)
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: queue)
        timer.schedule(deadline: .now(), repeating: .nanoseconds(interval), leeway: .microseconds(50))
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }

    private func tick() {
        let phase = ProbeConstants.phases[phaseIndex]
        let elapsed = DispatchTime.now().uptimeNanoseconds - phaseStart.uptimeNanoseconds
        guard elapsed < nanoseconds(ProbeConstants.phaseDuration) else {
            endPhase(phase)
            return
        }
        let due = Int(Double(elapsed) * Double(bitsPerSecond(phase)) / Double(datagramBits) / 1_000_000_000) + 1
        let count = min(due - sent, phase.burstDatagrams * NetworkConstants.probeMaxCatchUpBursts)
        guard count > 0 else { return }
        let index = UInt8(phaseIndex)
        connection.batch {
            for offset in 0..<count {
                connection.send(content: ProbeDatagram.make(phaseIndex: index, sequence: UInt32(sent + offset)), completion: .idempotent)
            }
        }
        sent += count
    }

    private func endPhase(_ phase: ProbePhase) {
        timer?.cancel()
        timer = nil
        NSLog("SidePane: probe phase=%d rate=%d burst=%d sent=%d", phaseIndex, phase.megabitsPerSecond, phase.burstDatagrams, sent)
        phaseIndex += 1
        queue.asyncAfter(deadline: .now() + .nanoseconds(Int(nanoseconds(ProbeConstants.phaseGap)))) { [weak self] in self?.startPhase() }
    }

    private func finish() {
        connection.batch {
            for sequence in 0..<ProbeConstants.endMarkerCount {
                connection.send(content: ProbeDatagram.make(phaseIndex: ProbeConstants.endPhaseIndex, sequence: UInt32(sequence)), completion: .idempotent)
            }
        }
        NSLog("SidePane: probe finished")
        onFinish()
    }

    private var datagramBits: Int { WireConstants.maxDatagramSize * 8 }

    private func bitsPerSecond(_ phase: ProbePhase) -> Int { phase.megabitsPerSecond * 1_000_000 }

    private func nanoseconds(_ duration: Duration) -> UInt64 {
        UInt64(duration.components.seconds) * 1_000_000_000 + UInt64(duration.components.attoseconds / 1_000_000_000)
    }
}
