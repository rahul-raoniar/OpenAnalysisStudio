import Charts
import OASModels
import SwiftUI

/// The series, the one-step forecasts within it, and the forecasts after its end.
struct ForecastPlot: View {
    let data: SeriesData
    var fit: SeriesFit?
    /// Shows only the last part, in which the forecasts can be seen better.
    var isNear = false

    var body: some View {
        let ahead = fit?.forecasts ?? [], first = isNear && !ahead.isEmpty ? max(0, data.count - max(4 * ahead.count, 24)) : 0
        let places = Array(data.places[first...]), values = Array(data.original[first...])
        let expected = fit?.paths.first { $0.kind == .expected }, start = expected.flatMap { e in e.values.firstIndex { $0 != nil } }
        let last = SeriesPoint(id: -1, x: places.last!, y: values.last!)
        Chart {
            ForEach(ahead) { f in
                AreaMark(x: .value("Time", f.place), yStart: .value("Lower", f.lower95), yEnd: .value("Upper", f.upper95), series: .value("Interval", "95%")).foregroundStyle(.orange.opacity(0.16))
            }
            ForEach(ahead) { f in
                AreaMark(x: .value("Time", f.place), yStart: .value("Lower", f.lower80), yEnd: .value("Upper", f.upper80), series: .value("Interval", "80%")).foregroundStyle(.orange.opacity(0.24))
            }
            if let expected, let start {
                if let low = expected.lower, let high = expected.upper {
                    ForEach(start..<data.count, id: \.self) { i in
                        AreaMark(x: .value("Time", data.places[i]), yStart: .value("Lower", low[i] ?? 0), yEnd: .value("Upper", high[i] ?? 0), series: .value("Interval", "expected")).foregroundStyle(.orange.opacity(0.16))
                    }
                }
                RuleMark(x: .value("Time", data.places[start])).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                ForEach(SeriesPoint.list(data.places, expected.values)) { p in
                    LineMark(x: .value("Time", p.x), y: .value("Value", p.y), series: .value("Line", "expected")).foregroundStyle(by: .value("Line", String(localized: "Expected without the change"))).lineStyle(StrokeStyle(lineWidth: 2))
                }
            }
            LinePlot(SeriesPoint.list(places, values), x: .value("Time", \.x), y: .value("Value", \.y)).foregroundStyle(by: .value("Line", String(localized: "Observed"))).lineStyle(StrokeStyle(lineWidth: 1.5))
            if let fit {
                ForEach(SeriesPoint.list(places, Array(fit.fitted[first...]))) { p in
                    LineMark(x: .value("Time", p.x), y: .value("Value", p.y), series: .value("Line", "fitted")).foregroundStyle(by: .value("Line", String(localized: "Fitted"))).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2]))
                }
                ForEach(ahead.isEmpty ? [] : [last] + ahead.map { SeriesPoint(id: $0.id, x: $0.place, y: $0.mean) }) { p in
                    LineMark(x: .value("Time", p.x), y: .value("Value", p.y), series: .value("Line", "forecast")).foregroundStyle(by: .value("Line", String(localized: "Forecast"))).lineStyle(StrokeStyle(lineWidth: 2))
                }
                ForEach(ahead.filter { $0.observed != nil }) { f in
                    PointMark(x: .value("Time", f.place), y: .value("Value", f.observed!)).foregroundStyle(by: .value("Line", String(localized: "Kept aside"))).symbolSize(26)
                }
            }
        }
        .chartForegroundStyleScale(domain: names, range: colors)
        .chartLegend(fit == nil ? .hidden : .visible)
        .chartXScale(domain: places[0]...(ahead.last?.place ?? max(places.last!, places[0] + 1)))
        .chartYScale(domain: .automatic(includesZero: false))
        .plotAxes(x: "\(data.timeName ?? String(localized: "Time"))", y: "\(data.name)", height: fit == nil ? 220 : 340, ticks: .places(data.ticks(from: first, ahead: ahead.count)))
    }

    private var names: [String] {
        var n = [String(localized: "Observed")]
        if let fit {
            n.append(String(localized: "Fitted"))
            if !fit.forecasts.isEmpty { n.append(String(localized: "Forecast")) }
            if fit.paths.contains(where: { $0.kind == .expected }) { n.append(String(localized: "Expected without the change")) }
            if fit.forecasts.contains(where: { $0.observed != nil }) { n.append(String(localized: "Kept aside")) }
        }
        return n
    }
    private var colors: [Color] { Array([.blue, .secondary, .orange, .green].prefix(names.count)) }
}

/// Autocorrelations with the limits that 95% of them would keep if the values did not depend on each other.
struct CorrelationPlot: View {
    let values: [Double]
    let count: Int
    let y: LocalizedStringResource

    var body: some View {
        let limit = 1.96 / Double(max(1, count)).squareRoot()
        Chart {
            ForEach(values.indices, id: \.self) { i in
                RuleMark(x: .value("Lag", Double(i + 1)), yStart: .value("Zero", 0), yEnd: .value("Correlation", values[i])).foregroundStyle(.blue).lineStyle(StrokeStyle(lineWidth: 3))
            }
            RuleMark(y: .value("Zero", 0)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1))
            ForEach([-limit, limit], id: \.self) { RuleMark(y: .value("Limit", $0)).foregroundStyle(.orange).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])) }
        }
        .chartXScale(domain: 0...Double(values.count + 1))
        .plotAxes(x: "Lag", y: y, height: 190)
    }
}

/// The errors of the one-step forecasts in the order of time.
struct SeriesResidualPlot: View {
    let fit: SeriesFit

    var body: some View {
        Chart {
            LinePlot(SeriesPoint.list(fit.data.places, fit.residuals), x: .value("Time", \.x), y: .value("Residual", \.y)).foregroundStyle(.blue).lineStyle(StrokeStyle(lineWidth: 1))
            RuleMark(y: .value("Zero", 0)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
        .chartXScale(domain: fit.data.places[0]...max(fit.data.places.last!, fit.data.places[0] + 1))
        .plotAxes(x: "\(fit.data.timeName ?? String(localized: "Time"))", y: "Residual", height: 190, ticks: .places(fit.data.ticks()))
    }
}

/// Something that changes over time inside a model, with its limits and what is expected after the end.
struct SeriesPathPlot: View {
    let fit: SeriesFit
    let path: SeriesPath
    /// Shows only the last part, in which the forecast can be seen.
    var isNear = false

    var body: some View {
        let first = isNear && !path.ahead.isEmpty ? max(0, fit.data.count - max(4 * path.ahead.count, 120)) : 0
        let places = Array(fit.data.places[first...]), ahead = path.ahead.enumerated().map { SeriesPoint(id: $0.offset, x: fit.data.place(ahead: $0.offset + 1), y: $0.element) }
        Chart {
            if let lower = path.lower?[first...].map({ $0 }), let upper = path.upper?[first...].map({ $0 }) {
                ForEach(places.indices.filter { lower[$0] != nil && upper[$0] != nil }, id: \.self) { i in
                    AreaMark(x: .value("Time", places[i]), yStart: .value("Lower", lower[i]!), yEnd: .value("Upper", upper[i]!)).foregroundStyle(.blue.opacity(0.16))
                }
            }
            LinePlot(SeriesPoint.list(places, Array(path.values[first...])), x: .value("Time", \.x), y: .value("Value", \.y)).foregroundStyle(.blue).lineStyle(StrokeStyle(lineWidth: 1.5))
ForEach(ahead) { p in
                LineMark(x: .value("Time", p.x), y: .value("Value", p.y), series: .value("Line", "forecast")).foregroundStyle(.orange).lineStyle(StrokeStyle(lineWidth: 2.5))
            }
        }
        .chartXScale(domain: places[0]...(ahead.last?.x ?? max(places.last!, places[0] + 1)))
        .pathScale(path.kind)
        .plotAxes(x: "\(fit.data.timeName ?? String(localized: "Time"))", y: "\(SeriesReport.title(path))", height: 220, ticks: .places(fit.data.ticks(from: first, ahead: ahead.count)))
    }
}

private extension View {
    /// Chances fill the plot from 0 to 1.
    @ViewBuilder func pathScale(_ kind: SeriesPath.Kind) -> some View {
        if kind == .probability { chartYScale(domain: 0...1) } else { chartYScale(domain: .automatic(includesZero: kind == .volatility || kind == .effect)) }
    }
}
