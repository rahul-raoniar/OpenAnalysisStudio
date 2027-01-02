import Charts
import OASData
import OASModels
import SwiftUI

/// What a shock to one series does to each of them.
struct ResponsePlot: View {
    let system: SeriesSystem
    let shock: Int

    private struct Point: Identifiable { let id: Int, value: Double, lower: Double, upper: Double }

    var body: some View {
        let all = system.responses.filter { $0.shock == shock }, rows = stride(from: 0, to: all.count, by: 2).map { Array(all[$0..<min($0 + 2, all.count)]) }
        Grid(horizontalSpacing: 20, verticalSpacing: 14) {
            ForEach(rows.indices, id: \.self) { r in
                GridRow {
                    ForEach(rows[r]) { response in panel(response).gridCellColumns(rows[r].count == 1 && all.count == 1 ? 2 : 1) }
                }
            }
        }
    }

    private func panel(_ r: SeriesSystem.Response) -> some View {
        let points = r.values.indices.map { Point(id: $0, value: r.values[$0], lower: r.lower[$0], upper: r.upper[$0]) }
        return Chart {
            ForEach(points) { AreaMark(x: .value("Step", Double($0.id)), yStart: .value("Lower", $0.lower), yEnd: .value("Upper", $0.upper)).foregroundStyle(.blue.opacity(0.16)) }
            RuleMark(y: .value("Zero", 0)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1))
            ForEach(points) { LineMark(x: .value("Step", Double($0.id)), y: .value("Response", $0.value)).foregroundStyle(.blue).lineStyle(StrokeStyle(lineWidth: 2)) }
        }
        .chartXScale(domain: 0...Double(max(1, points.count - 1)))
        .plotAxes(x: "Steps after the shock", y: "\(system.names[r.effect])", height: 180)
    }
}

/// Where the uncertainty of the forecasts of one series comes from.
struct SharePlot: View {
    let system: SeriesSystem
    let series: Int

    private struct Part: Identifiable { let id: Int, step: Int, name: String, share: Double }

    var body: some View {
        let parts = system.shares[series].enumerated().flatMap { h, shares in shares.enumerated().map { Part(id: h * shares.count + $0, step: h + 1, name: system.names[$0], share: 100 * $1) } }
        Chart(parts) { BarMark(x: .value("Steps ahead", Double($0.step)), y: .value("Share", $0.share), width: .fixed(18)).foregroundStyle(by: .value("Shock to", $0.name)) }
            .chartForegroundStyleScale(domain: system.names, range: Array([Color.blue, .orange, .green, .purple, .pink, .teal, .brown, .gray].prefix(system.names.count)))
            .chartXScale(domain: 0.3...Double(system.shares[series].count) + 0.7)
            .chartYScale(domain: 0...100)
            .plotAxes(x: "Steps ahead", y: "Share of the variance, %", height: 220)
    }
}

/// A series of the system that is not the first one, with its forecasts.
struct OtherForecastPlot: View {
    let fit: SeriesFit
    let series: Int

    var body: some View {
        if let system = fit.system {
            let data = fit.data, ahead = system.forecasts[series - 1], first = max(0, data.count - max(4 * ahead.count, 24)), places = Array(data.places[first...]), values = Array(data.predictors[series - 1][first...])
            Chart {
                ForEach(ahead) { AreaMark(x: .value("Time", $0.place), yStart: .value("Lower", $0.lower95), yEnd: .value("Upper", $0.upper95), series: .value("Interval", "95%")).foregroundStyle(.orange.opacity(0.16)) }
                ForEach(ahead) { AreaMark(x: .value("Time", $0.place), yStart: .value("Lower", $0.lower80), yEnd: .value("Upper", $0.upper80), series: .value("Interval", "80%")).foregroundStyle(.orange.opacity(0.24)) }
                ForEach(SeriesPoint.list(places, values)) { LineMark(x: .value("Time", $0.x), y: .value("Value", $0.y), series: .value("Line", "observed")).foregroundStyle(.blue).lineStyle(StrokeStyle(lineWidth: 1.5)) }
                ForEach([SeriesPoint(id: -1, x: places.last!, y: values.last!)] + ahead.map { SeriesPoint(id: $0.id, x: $0.place, y: $0.mean) }) { LineMark(x: .value("Time", $0.x), y: .value("Value", $0.y), series: .value("Line", "forecast")).foregroundStyle(.orange).lineStyle(StrokeStyle(lineWidth: 2)) }
            }
            .chartXScale(domain: places[0]...(ahead.last?.place ?? places.last! + 1))
            .chartYScale(domain: .automatic(includesZero: false))
            .plotAxes(x: "\(data.timeName ?? String(localized: "Time"))", y: "\(system.names[series])", height: 240, ticks: .places(data.ticks(from: first, ahead: ahead.count)))
        }
    }
}

/// The cards for everything that a model of several series gives beside its first series.
struct SystemCards: View {
    let fit: SeriesFit
    let system: SeriesSystem
    @State private var shock = 0
    @State private var explained = 0
    @State private var other = 1

    var body: some View {
        PlotCard(title: "What a shock does", fileName: "Responses to \(system.names[shock])", plot: ResponsePlot(system: system, shock: shock)) {
            picker("Shock to", $shock, system.names.indices)
        } below: {
            Text("A surprise of one standard deviation in \(system.names[shock]) at step 0, and what follows in each series. The band is the 95% interval. Series react at once only to shocks of those before them in the order \(system.names.formatted(.list(type: .and, width: .narrow))).").font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        PlotCard(title: "Where the uncertainty comes from", fileName: "Variance decomposition of \(system.names[explained])", plot: SharePlot(system: system, series: explained)) {
            picker("Forecast of", $explained, system.names.indices)
        } below: {
            Text("How much of the variance of the forecast errors comes from shocks to each series.").font(.note).foregroundStyle(.secondary)
        }
        if !system.forecasts.isEmpty, !system.forecasts[0].isEmpty {
            PlotCard(title: "Forecasts of the other series", fileName: "Forecast of \(system.names[other])", plot: OtherForecastPlot(fit: fit, series: other)) {
                if system.names.count > 2 { picker("Series", $other, 1..<system.names.count) }
            } below: { EmptyView() }
        }
    }

    private func picker(_ title: LocalizedStringKey, _ selection: Binding<Int>, _ range: Range<Int>) -> some View {
        Picker(title, selection: selection) { ForEach(range, id: \.self) { Text(verbatim: system.names[$0]).tag($0) } }.fixedSize()
    }
}
