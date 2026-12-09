import SidePaneKit
import SwiftUI

struct PerformancePreview: View {
    private struct Scenario: Identifiable {
        let id: String
        let snapshot: TelemetrySnapshot
        let host: HostStreamStats
        var settings: HostSettings? = nil
    }

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.fixed(UIConstants.panelWidth)), GridItem(.fixed(UIConstants.panelWidth))], spacing: 16) {
                ForEach(Self.scenarios) { scenario in
                    PerformanceSection(snapshot: scenario.snapshot, history: Self.history(for: scenario), host: scenario.host, diagnosis: diagnosis(scenario), canReduceSpace: true, settings: scenario.settings, onAction: { _ in })
                        .foregroundStyle(.white)
                        .background(.white.opacity(UIConstants.panelGroupOpacity), in: RoundedRectangle(cornerRadius: UIConstants.settingsCornerRadius, style: .continuous))
                }
            }
            .padding(24)
        }
        .background(Color(white: 0.11))
        .overlay(alignment: .topTrailing) {
            PerformancePill(alert: PerformanceAlert(stage: .mac, level: .warning), macCause: .memory)
                .padding(PerformanceUIConstants.pillInset)
        }
    }

    @MainActor
    private static func history(for scenario: Scenario) -> PerformanceHistory {
        let history = PerformanceHistory()
        let encode = Double(scenario.host.encodeP50Micros) / 1000
        let arrival = scenario.snapshot.network.p50.map(PerformanceFormat.milliseconds) ?? encode
        let decode = scenario.snapshot.decode.p50.map(PerformanceFormat.milliseconds) ?? 0
        let display = scenario.snapshot.display.p50.map(PerformanceFormat.milliseconds) ?? 0
        let lossy = scenario.snapshot.lostFrames > 0
        history.replace(with: (0..<120).map { index in
            let wave = 0.85 + 0.3 * abs(sin(Double(index) * 0.37))
            let spike = lossy && index % 9 == 0 ? 2.0 : 1.0
            return PerformancePoint(
                id: index,
                mac: encode * wave,
                network: max(0, arrival - encode) * wave * spike,
                device: (decode + display) * wave,
                framesPerSecond: min(60, scenario.snapshot.framesPerSecond * (0.9 + 0.15 * abs(cos(Double(index) * 0.5)))),
                hasLoss: lossy && index % 9 == 0
            )
        })
        return history
    }

    private func diagnosis(_ scenario: Scenario) -> PerformanceDiagnosis {
        PerformanceDiagnosis(PerformanceSample(
            host: scenario.host,
            hasVideo: true,
            lossPercent: scenario.snapshot.lossPercent,
            decodeP95Milliseconds: scenario.snapshot.decode.p95.map(PerformanceFormat.milliseconds),
            displayP95Milliseconds: scenario.snapshot.display.p95.map(PerformanceFormat.milliseconds),
            droppedFramesPerSecond: scenario.snapshot.droppedFramesPerSecond
        ))
    }

    private static func snapshot(fps: Double, lost: Int, decode: UInt64, display: UInt64, dropped: Double, network: UInt64, total: UInt64) -> TelemetrySnapshot {
        let millisecond: UInt64 = 1_000_000
        return TelemetrySnapshot(
            framesPerSecond: fps,
            megabitsPerSecond: 10,
            decodedFrames: 100,
            lostFrames: lost,
            droppedFrames: 0,
            droppedFramesPerSecond: dropped,
            newlyLostFrames: 0,
            network: StageLatency(p50: network * millisecond, p95: network * millisecond),
            decode: StageLatency(p50: decode * millisecond, p95: decode * millisecond),
            display: StageLatency(p50: display * millisecond, p95: display * millisecond),
            total: StageLatency(p50: total * millisecond, p95: total * millisecond)
        )
    }

    private static func host(fps: Float, target: UInt8 = 60, encode: UInt32, skips: Float = 0, retransmit: Float = 0, cpu: Float = 23, memory: UInt64 = 14, pressure: MacMemoryPressure = .normal) -> HostStreamStats {
        HostStreamStats(framesPerSecond: fps, targetFrameRate: target, targetBitRate: 40_000_000, encodeP50Micros: encode * 1000, encodeP95Micros: encode * 1000, encoderSkipsPerSecond: skips, retransmitPercent: retransmit, sendDropsPerSecond: 0, macCPUPercent: cpu, memoryUsedBytes: memory << 30, memoryTotalBytes: 24 << 30, memoryPressure: pressure)
    }

    private static func settings(airDrop: Bool, universalControl: Bool) -> HostSettings {
        HostSettings(silencesDisplays: true, sharesClipboard: true, quality: .auto, isAirDropOn: airDrop, isUniversalControlOn: universalControl, otherDeviceNames: [])
    }

    private static let scenarios = [
        Scenario(id: "ok", snapshot: snapshot(fps: 60, lost: 0, decode: 4, display: 6, dropped: 0, network: 12, total: 38), host: host(fps: 60, encode: 10)),
        Scenario(id: "mac", snapshot: snapshot(fps: 34, lost: 0, decode: 4, display: 6, dropped: 0, network: 14, total: 71), host: host(fps: 34, encode: 27, skips: 22)),
        Scenario(id: "network", snapshot: snapshot(fps: 30, lost: 22, decode: 5, display: 7, dropped: 0, network: 64, total: 96), host: host(fps: 30, target: 30, encode: 11, retransmit: 31), settings: settings(airDrop: true, universalControl: true)),
        Scenario(id: "network-off", snapshot: snapshot(fps: 30, lost: 22, decode: 5, display: 7, dropped: 0, network: 64, total: 96), host: host(fps: 30, target: 30, encode: 11, retransmit: 31), settings: settings(airDrop: false, universalControl: false)),
        Scenario(id: "cpu", snapshot: snapshot(fps: 38, lost: 0, decode: 4, display: 6, dropped: 0, network: 14, total: 60), host: host(fps: 38, encode: 14, cpu: 97)),
        Scenario(id: "memory", snapshot: snapshot(fps: 52, lost: 0, decode: 4, display: 6, dropped: 0, network: 14, total: 40), host: host(fps: 52, encode: 12, cpu: 41, memory: 22, pressure: .warning)),
        Scenario(id: "device", snapshot: snapshot(fps: 41, lost: 0, decode: 19, display: 24, dropped: 11, network: 13, total: 58), host: host(fps: 60, encode: 10)),
    ]
}
