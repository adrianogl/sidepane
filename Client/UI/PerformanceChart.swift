import Charts
import SidePaneKit
import SwiftUI

struct PerformanceChart: View {
    @ObservedObject var history: PerformanceHistory
    @State private var windowSeconds = PerformanceUIConstants.chartWindows[0]
    private let secondary = Color(uiColor: UIColor(hex: UIConstants.secondaryTextHex))

    private struct LayerValue: Identifiable {
        let id: String
        let seconds: Double
        let stage: PerformanceStage
        let milliseconds: Double
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            if visible.isEmpty {
                Text(PerformanceUIConstants.waitingDetail)
                    .font(.system(size: PerformanceUIConstants.chartLegendSize))
                    .foregroundStyle(secondary)
                    .frame(maxWidth: .infinity, minHeight: PerformanceUIConstants.chartHeight)
            } else {
                latencyChart
                timeAxis
                fpsStrip
                legend
            }
        }
    }

    private var visible: [PerformancePoint] {
        guard let last = history.points.last else { return [] }
        let span = windowSeconds * PerformanceUIConstants.historySamplesPerSecond
        let inWindow = history.points.filter { last.id - $0.id < span }
        let group = max(1, span / PerformanceUIConstants.chartMaxPoints)
        guard group > 1 else { return inWindow }
        return stride(from: 0, to: inWindow.count, by: group).map { start in
            let slice = inWindow[start..<min(start + group, inWindow.count)]
            let count = Double(slice.count)
            return PerformancePoint(
                id: slice[slice.endIndex - 1].id,
                mac: slice.map(\.mac).reduce(0, +) / count,
                network: slice.map(\.network).reduce(0, +) / count,
                device: slice.map(\.device).reduce(0, +) / count,
                framesPerSecond: slice.map(\.framesPerSecond).reduce(0, +) / count,
                hasLoss: slice.contains(where: \.hasLoss)
            )
        }
    }

    private func seconds(of point: PerformancePoint, last: PerformancePoint) -> Double {
        Double(point.id - last.id) / Double(PerformanceUIConstants.historySamplesPerSecond)
    }

    private var recent: [PerformancePoint] {
        Array(history.points.suffix(PerformanceUIConstants.chartCurrentSamples))
    }

    private func average(_ value: (PerformancePoint) -> Double) -> Double? {
        guard !recent.isEmpty else { return nil }
        return recent.map(value).reduce(0, +) / Double(recent.count)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Text((average(\.total).map { PerformanceFormat.duration($0) } ?? PerformanceUIConstants.missingValue) + PerformanceUIConstants.chartLatencySuffix)
                .font(.system(size: PerformanceUIConstants.chartHeaderSize))
                .foregroundStyle(secondary)
                .monospacedDigit()
            Spacer(minLength: 4)
            Picker("Janela", selection: $windowSeconds) {
                ForEach(PerformanceUIConstants.chartWindows, id: \.self) { seconds in
                    Text(seconds < 120 ? "1 min" : "\(seconds / 60) min").tag(seconds)
                }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }
    }

    private var latencyChart: some View {
        let points = visible
        let last = points[points.count - 1]
        let values = points.flatMap { point in
            PerformanceStage.allCases.map { stage in
                LayerValue(id: "\(point.id)-\(stage)", seconds: seconds(of: point, last: last), stage: stage, milliseconds: point.value(of: stage))
            }
        }
        let ceiling = max(PerformanceUIConstants.chartMinimumMilliseconds, points.map(\.total).max() ?? 0)
        return Chart {
            ForEach(values) { value in
                AreaMark(
                    x: .value("Tempo", value.seconds),
                    y: .value("Atraso", value.milliseconds),
                    stacking: .standard
                )
                .foregroundStyle(by: .value("Etapa", value.stage.name))
                .opacity(PerformanceUIConstants.chartLayerOpacity)
            }
            RuleMark(y: .value("Guia", PerformanceUIConstants.chartGuideMilliseconds))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(secondary)
        }
        .chartForegroundStyleScale(domain: PerformanceStage.allCases.map(\.name), range: PerformanceStage.allCases.map(\.chartColor))
        .chartLegend(.hidden)
        .chartXScale(domain: -Double(windowSeconds)...0)
        .chartYScale(domain: 0...ceiling)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading, values: [0, 50, 100]) { _ in
                AxisGridLine()
                AxisValueLabel()
            }
        }
        .frame(height: PerformanceUIConstants.chartHeight)
        .accessibilityLabel("Atraso por etapa")
    }

    private var timeAxis: some View {
        HStack {
            Text(windowSeconds < 120 ? "-\(windowSeconds) s" : "-\(windowSeconds / 60) min")
            Spacer()
            Text(PerformanceUIConstants.chartNowLabel)
        }
        .font(.system(size: PerformanceUIConstants.chartLegendSize))
        .foregroundStyle(secondary)
        .padding(.leading, PerformanceUIConstants.chartAxisInset)
    }

    private var fpsStrip: some View {
        let points = visible
        let last = points[points.count - 1]
        let lossColor = Color(uiColor: UIColor(hex: PerformanceUIConstants.lossMarkHex))
        return Chart {
            ForEach(points.filter(\.hasLoss)) { point in
                RuleMark(x: .value("Tempo", seconds(of: point, last: last)))
                    .foregroundStyle(lossColor)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            ForEach(points) { point in
                LineMark(x: .value("Tempo", seconds(of: point, last: last)), y: .value("fps", point.framesPerSecond))
                    .foregroundStyle(Color(uiColor: UIColor(hex: PerformanceUIConstants.fpsLineHex)))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
        }
        .chartXScale(domain: -Double(windowSeconds)...0)
        .chartYScale(domain: 0...PerformanceUIConstants.chartFullFrameRate)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading, values: [PerformanceUIConstants.chartFullFrameRate]) { _ in
                AxisValueLabel()
            }
        }
        .frame(height: PerformanceUIConstants.fpsStripHeight)
        .accessibilityLabel("Quadros por segundo e perdas")
    }

    private var legend: some View {
        HStack(spacing: 12) {
            ForEach(PerformanceStage.allCases, id: \.self) { stage in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(stage.chartColor)
                        .frame(width: 9, height: 9)
                    Text("\(stage.name) \(PerformanceFormat.duration(average { $0.value(of: stage) }))")
                }
            }
            Text("\(Int((average(\.framesPerSecond) ?? 0).rounded())) fps")
        }
        .font(.system(size: PerformanceUIConstants.chartLegendSize))
        .foregroundStyle(Color.white.opacity(0.85))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}
