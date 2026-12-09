import SidePaneKit
import SwiftUI

struct PerformanceSection: View {
    let snapshot: TelemetrySnapshot
    @ObservedObject var history: PerformanceHistory
    let host: HostStreamStats?
    let diagnosis: PerformanceDiagnosis
    let canReduceSpace: Bool
    let settings: HostSettings?
    let onAction: (PerformanceTipAction) -> Void
    @State private var doneActions: Set<PerformanceTipAction> = []
    private let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))

    var body: some View {
        VStack(alignment: .leading, spacing: PerformanceUIConstants.spacing) {
            HStack(alignment: .top, spacing: PerformanceUIConstants.stageSpacing) {
                stage(.mac)
                stage(.network)
                stage(.device)
            }
            .fixedSize(horizontal: false, vertical: true)
            reason
            PerformanceChart(history: history)
        }
        .padding(.vertical, UIConstants.panelMetricsVerticalPadding)
        .padding(.horizontal, UIConstants.panelMetricsHorizontalPadding)
    }

    private var hasVideo: Bool { snapshot.decodedFrames > 0 }

    private func stage(_ stage: PerformanceStage) -> some View {
        let level = diagnosis.level(of: stage)
        let isCulprit = diagnosis.culprit == stage
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: ConnectionHealthConstants.dotSpacing) {
                Circle()
                    .fill(hasVideo ? level.color : secondary)
                    .frame(width: ConnectionHealthConstants.dotSize, height: ConnectionHealthConstants.dotSize)
                Text(stage.name)
                    .font(.system(size: PerformanceUIConstants.stageNameSize, weight: .semibold))
            }
            Text(value(for: stage))
                .font(.system(size: PerformanceUIConstants.stageValueSize, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if stage == .mac, let resources = macResources {
                Text(resources)
                    .font(.system(size: PerformanceUIConstants.stageDetailSize))
                    .foregroundStyle(isMacCPUHigh ? PerformanceLevel.warning.color : secondary)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .padding(PerformanceUIConstants.stagePadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            (isCulprit ? level.color.opacity(PerformanceUIConstants.stageHotFillOpacity) : .white.opacity(PerformanceUIConstants.stageFillOpacity)),
            in: RoundedRectangle(cornerRadius: PerformanceUIConstants.stageCornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PerformanceUIConstants.stageCornerRadius, style: .continuous)
                .stroke(isCulprit ? level.color : .clear, lineWidth: PerformanceUIConstants.stageBorderWidth)
        )
        .accessibilityElement(children: .combine)
    }

    private var macResources: String? {
        guard let host, host.memoryTotalBytes > 0 else { return nil }
        let memory = Int((Double(host.memoryUsedBytes) / Double(host.memoryTotalBytes) * 100).rounded())
        return "CPU \(PerformanceFormat.wholePercent(host.macCPUPercent)) · RAM \(memory)%"
    }

    private var isMacCPUHigh: Bool {
        (host?.macCPUPercent ?? 0) >= PerformanceConstants.warningCPUPercent
    }

    private var macCause: MacPerformanceCause? {
        host.map(PerformanceDiagnosis.macCause)
    }

    private func value(for stage: PerformanceStage) -> String {
        switch stage {
        case .mac: PerformanceFormat.duration(host.map { PerformanceFormat.milliseconds(micros: $0.encodeP50Micros) })
        case .network: PerformanceFormat.percent(snapshot.lossPercent)
        case .device: PerformanceFormat.duration(snapshot.decode.p50.map(PerformanceFormat.milliseconds))
        }
    }

    private var reason: some View {
        VStack(alignment: .leading, spacing: PerformanceUIConstants.reasonSpacing) {
            if let culprit = diagnosis.culprit, hasVideo {
                Text(culprit == .mac ? (macCause ?? .encoder).reasonTitle : culprit.reasonTitle)
                    .font(.system(size: PerformanceUIConstants.reasonTitleSize, weight: .semibold))
                Text(detail(for: culprit))
                    .font(.system(size: PerformanceUIConstants.reasonTextSize))
                Text(culprit == .mac ? (macCause ?? .encoder).tip(canReduceSpace: canReduceSpace) : culprit.tip(canReduceSpace: canReduceSpace, settings: settings))
                    .font(.system(size: PerformanceUIConstants.reasonTextSize))
                    .foregroundStyle(secondary)
                actionButtons(culprit.actions(canReduceSpace: canReduceSpace && (culprit != .mac || macCause == .encoder), settings: settings))
            } else {
                Text(PerformanceUIConstants.healthyTitle)
                    .font(.system(size: PerformanceUIConstants.reasonTitleSize, weight: .semibold))
                Text(hasVideo ? PerformanceUIConstants.healthyDetail : PerformanceUIConstants.waitingDetail)
                    .font(.system(size: PerformanceUIConstants.reasonTextSize))
                    .foregroundStyle(secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func actionButtons(_ actions: [PerformanceTipAction]) -> some View {
        if !actions.isEmpty {
            HStack(spacing: MacSettingsUIConstants.tipButtonSpacing) {
                ForEach(actions, id: \.self) { action in
                    actionButton(action)
                }
            }
            .padding(.top, MacSettingsUIConstants.tipButtonTopPadding)
        }
    }

    private func actionButton(_ action: PerformanceTipAction) -> some View {
        let doneTitle = doneActions.contains(action) ? action.doneTitle : nil
        return Button {
            if action.doneTitle != nil {
                doneActions.insert(action)
            }
            onAction(action)
        } label: {
            Text(doneTitle ?? action.title)
                .font(.system(size: UIConstants.panelButtonFontSize, weight: .semibold))
                .foregroundStyle(doneTitle == nil ? Color(uiColor: UIColor(hex: UIConstants.accentForegroundHex)) : secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, UIConstants.panelRowInset)
                .frame(height: UIConstants.panelButtonHeight)
                .background(doneTitle == nil ? Color(uiColor: UIColor(hex: UIConstants.accentHex)) : .white.opacity(PerformanceUIConstants.stageFillOpacity), in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(doneTitle != nil)
    }

    private func detail(for stage: PerformanceStage) -> String {
        switch stage {
        case .mac:
            guard let host else { return "" }
            return PerformanceDiagnosis.macCause(host).detail(host)
        case .network:
            if snapshot.lossPercent > PerformanceConstants.warningLossPercent {
                return "\(PerformanceFormat.percent(snapshot.lossPercent)) dos quadros se perdem no caminho."
            }
            if let host, Double(host.retransmitPercent) > PerformanceConstants.warningRetransmitPercent {
                return "\(PerformanceFormat.percent(Double(host.retransmitPercent))) dos pacotes precisam ser reenviados."
            }
            if let host, host.targetFrameRate < PerformanceConstants.fullFrameRate {
                return "O Mac baixou para \(host.targetFrameRate) fps por causa de perda recente."
            }
            return "A rede não dá vazão e o Mac está descartando quadros."
        case .device:
            let slowest = [snapshot.decode.p95, snapshot.display.p95].compactMap { $0 }.max().map(PerformanceFormat.milliseconds)
            if let slowest, slowest > PerformanceConstants.frameBudgetMilliseconds {
                return "Decodificar ou mostrar um quadro chega a levar \(PerformanceFormat.duration(slowest))."
            }
            return "O iPad descarta \(Int(snapshot.droppedFramesPerSecond.rounded())) quadros por segundo."
        }
    }
}
