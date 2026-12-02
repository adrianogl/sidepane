import SwiftUI

struct TelemetryHUD: View {
    @ObservedObject var telemetry: TelemetryModel

    var body: some View {
        if telemetry.isVisible {
            let snapshot = telemetry.snapshot
            VStack(alignment: .leading, spacing: UIConstants.hudLineSpacing) {
                Text(String(
                    format: "%.0f fps  %.1f Mbps  perda %.1f%% (%d)  desc %d",
                    snapshot.framesPerSecond,
                    snapshot.megabitsPerSecond,
                    snapshot.lossPercent,
                    snapshot.lostFrames,
                    snapshot.droppedFrames
                ))
                Text(header)
                row("rede", snapshot.network)
                row("decode", snapshot.decode)
                row("exibição", snapshot.display)
                row("total", snapshot.total)
            }
            .font(.system(size: UIConstants.hudFontSize, design: .monospaced))
            .foregroundStyle(.white)
            .padding(UIConstants.hudPadding)
            .background(.black.opacity(UIConstants.hudBackgroundOpacity), in: RoundedRectangle(cornerRadius: UIConstants.hudCornerRadius))
            .padding(UIConstants.hudMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
        }
    }

    private var header: String {
        pad("etapa", to: UIConstants.hudNameWidth) + padLeading("p50", to: UIConstants.hudValueWidth) + padLeading("p95", to: UIConstants.hudValueWidth)
    }

    private func row(_ name: String, _ latency: StageLatency) -> some View {
        Text(pad(name, to: UIConstants.hudNameWidth) + format(latency.p50) + format(latency.p95))
    }

    private func format(_ nanoseconds: UInt64?) -> String {
        let text = nanoseconds.map { String(format: "%.1f ms", Double($0) / 1e6) } ?? "—"
        return padLeading(text, to: UIConstants.hudValueWidth)
    }

    private func pad(_ text: String, to width: Int) -> String {
        text + String(repeating: " ", count: max(width - text.count, 0))
    }

    private func padLeading(_ text: String, to width: Int) -> String {
        String(repeating: " ", count: max(width - text.count, 0)) + text
    }
}
