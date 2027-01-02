#if os(Windows)
import Foundation
import OASModels

/// The plots of time series, as the Mac app's SeriesPlots.swift and SystemViews.swift draw them.
enum SeriesPlots {
    private typealias V = PlotContentView
    private static let gray = "#8E8E93", blue = "#0A84FF", orange = "#FF9F0A", green = "#30B050"
    private static let several = [blue, orange, green, "#AF52DE", "#FF375F", "#30B0C7", "#A2845E", gray]

    private static func over(_ values: [Double?], _ more: [Double] = []) -> ClosedRange<Double> {
        let v = (values.compactMap { $0 } + more).filter(\.isFinite)
        guard let low = v.min(), let high = v.max(), high > low else { let m = v.first ?? 0; return (m - 1)...(m + 1) }
        return (low - 0.05 * (high - low))...(high + 0.05 * (high - low))
    }
    private static func time(_ data: SeriesData) -> String { data.timeName ?? "Time" }
    private static func ticks(_ data: SeriesData, from first: Int = 0, ahead: Int = 0) -> [V.Tick] { data.ticks(from: first, ahead: ahead).map { .init(value: $0.value, name: $0.name) } }
    private static func line(_ x: [Double], _ y: [Double?], _ series: Int, isDashed: Bool = false, isThin: Bool = false) -> V.Path {
        V.line(SeriesPoint.list(x, y).map { ($0.x, $0.y) }, series, isDashed: isDashed, isThin: isThin)
    }
    private static func band(_ x: [Double], _ low: [Double?], _ high: [Double?], _ series: Int) -> V.Band {
        let used = x.indices.filter { low[$0]?.isFinite == true && high[$0]?.isFinite == true }
        return .init(at: used.map { x[$0] }, low: used.map { low[$0]! }, high: used.map { high[$0]! }, series: series, isUpright: false, isFaint: true)
    }
    /// The two intervals lie over each other, so the inner one looks darker.
    private static func bands(_ ahead: [SeriesForecast], _ series: Int) -> [V.Band] {
        ahead.isEmpty ? [] : [band(ahead.map(\.place), ahead.map(\.lower95), ahead.map(\.upper95), series), band(ahead.map(\.place), ahead.map(\.lower80), ahead.map(\.upper80), series)]
    }
    private static func edges(_ ahead: [SeriesForecast]) -> [Double] { ahead.flatMap { [$0.lower95, $0.upper95, $0.mean] + ($0.observed.map { [$0] } ?? []) } }

    /// The series, the one-step forecasts within it, and the forecasts after its end.
    static func forecast(_ data: SeriesData, _ fit: SeriesFit? = nil, isNear: Bool = false) -> PlotContentView {
        let ahead = fit?.forecasts ?? [], first = isNear && !ahead.isEmpty ? max(0, data.count - max(4 * ahead.count, 24)) : 0
        let places = Array(data.places[first...]), values = Array(data.original[first...])
        let expected = fit?.paths.first { $0.kind == .expected }, kept = ahead.filter { $0.observed != nil }
        let names = ["Observed"] + (fit == nil ? [] : ["Fitted"]) + (ahead.isEmpty ? [] : ["Forecast"]) + (expected == nil ? [] : ["Expected without the change"]) + (kept.isEmpty ? [] : ["Kept aside"])
        let quiet = names.count
        func at(_ name: String) -> Int { names.firstIndex(of: name) ?? 0 }
        var paths: [V.Path] = [], bands = bands(ahead, at("Forecast")), edges: [Double?] = values + Self.edges(ahead)
        let fitted = fit.map { Array($0.fitted[first...]) } ?? []
        edges += fitted
        if let expected {
            edges += expected.values
            if let low = expected.lower, let high = expected.upper { bands.append(band(data.places, low, high, at("Expected without the change"))); edges += low + high }
        }
        let y = over(edges)
        if let expected {
            if let start = expected.values.firstIndex(where: { $0 != nil }) { paths.append(V.line([(data.places[start], y.lowerBound), (data.places[start], y.upperBound)], quiet, isDashed: true, isThin: true)) }
            paths.append(line(data.places, expected.values, at("Expected without the change")))
        }
        paths.append(line(places, values, 0))
        if fit != nil { paths.append(line(places, fitted, 1, isDashed: true, isThin: true)) }
        if !ahead.isEmpty { paths.append(V.line([(places.last!, values.last!)] + ahead.map { ($0.place, $0.mean) }, at("Forecast"))) }
        let end = ahead.last?.place ?? max(places.last!, places[0] + 1)
        return PlotContentView(x: time(data), y: data.name, height: fit == nil ? 220 : 340, over: (places[0]...max(end, places[0] + 1e-9), y), series: fit == nil ? [] : names,
                               colors: [blue, gray, orange, green].prefix(names.count) + [gray], bands: bands, paths: paths, points: kept.map { .init(id: $0.id, x: $0.place, y: $0.observed!) },
                               pointSeries: kept.map { _ in at("Kept aside") }, pointSize: 26, lineWidth: 1.8, xTicks: ticks(data, from: first, ahead: ahead.count))
    }

    static func main(_ report: SeriesReport, isNear: Bool) -> ResultPlot {
        let fit = report.fit, isPast = fit.forecasts.isEmpty
        return .init(isPast ? "Observed and fitted" : "Forecast", file: (isPast ? "Fitted values of " : "Forecast of ") + fit.data.name, forecast(fit.data, fit, isNear: isNear))
    }

    /// Autocorrelations with the limits that 95% of them would keep if the values did not depend on each other.
    static func correlations(_ values: [Double], _ count: Int, _ y: String = "Autocorrelation") -> PlotContentView {
        let limit = 1.96 / Double(max(1, count)).squareRoot(), end = Double(values.count + 1)
        return PlotContentView(x: "Lag", y: y, height: 190, over: (0...end, over(values, [-limit, limit, 0])), colors: [blue, gray, orange],
            rects: values.enumerated().map { i, v in .init(x: [Double(i) + 0.9, Double(i) + 1.1], y: [min(0, v), max(0, v)], series: 0, level: nil, text: "") },
            paths: [V.line([(0, 0), (end, 0)], 1, isThin: true)] + [-limit, limit].map { V.line([(0, $0), (end, $0)], 2, isDashed: true, isThin: true) })
    }

    static func residualCorrelations(_ report: SeriesReport) -> ResultPlot {
        .init("Autocorrelations of the residuals", file: "Residual autocorrelations of \(report.fit.data.name)", notes: ["About 19 in 20 should stay between the dashed lines."], correlations(report.residualCorrelations, report.fit.observations))
    }

    /// The errors of the one-step forecasts in the order of time.
    static func residuals(_ fit: SeriesFit) -> ResultPlot {
        let p = fit.data.places, end = max(p.last!, p[0] + 1)
        return .init("Residuals over time", file: "Residuals of \(fit.data.name)", notes: ["They should vary around zero by about the same amount everywhere, without a pattern."],
            PlotContentView(x: time(fit.data), y: "Residual", height: 190, over: (p[0]...end, over(fit.residuals, [0])), colors: [blue, gray],
                            paths: [V.line([(p[0], 0), (end, 0)], 1, isDashed: true, isThin: true), line(p, fit.residuals, 0)], lineWidth: 1.4, xTicks: ticks(fit.data)))
    }

    /// Something that changes over time inside a model, with its limits and what is expected after the end.
    static func path(_ fit: SeriesFit, _ path: SeriesPath, isNear: Bool) -> ResultPlot {
        let data = fit.data, first = isNear && !path.ahead.isEmpty ? max(0, data.count - max(4 * path.ahead.count, 120)) : 0, title = SeriesReport.title(path)
        let places = Array(data.places[first...]), values = Array(path.values[first...]), ahead = path.ahead.enumerated().map { (data.place(ahead: $0 + 1), $1) }
        let low = path.lower.map { Array($0[first...]) }, high = path.upper.map { Array($0[first...]) }
        var bands: [V.Band] = []
        if let low, let high { bands = [band(places, low, high, 0)] }
        let y = path.kind == .probability ? 0...1 : over(values + path.ahead.map { $0 } + (low ?? []) + (high ?? []), path.kind == .volatility || path.kind == .effect ? [0] : [])
        return .init(title, file: "\(title) of \(data.name)", notes: path.note.map { [String(localized: $0)] } ?? [],
            PlotContentView(x: time(data), y: title, height: 220, over: (places[0]...max(ahead.last?.0 ?? places.last!, places[0] + 1), y), colors: [blue, orange], bands: bands,
                            paths: [line(places, values, 0), V.line(ahead, 1)], lineWidth: 1.8, xTicks: ticks(data, from: first, ahead: ahead.count)))
    }

    // MARK: Several series

    /// What a shock to one series does to each of them.
    static func responses(_ system: SeriesSystem, _ shock: Int) -> ResultPlot {
        let all = system.responses.filter { $0.shock == shock }, last = Double(max(1, (all.first?.values.count ?? 1) - 1)), across = all.count <= 4 ? 2 : 3
        var plot = PlotContentView(x: "Steps after the shock", y: "Response", height: 60 + 180 * Double((all.count + across - 1) / across), over: (0...last, 0...1), colors: [blue, gray])
        plot.panels = all.map { r in
            let steps = r.values.indices.map(Double.init), y = over(r.values + r.lower + r.upper, [0])
            return .init(id: r.id, title: system.names[r.effect], rects: [], bands: [band(steps, r.lower, r.upper, 0)], paths: [V.line([(0, 0), (last, 0)], 1, isThin: true), line(steps, r.values, 0)],
                         sectors: [], x: [], y: [], series: [], sizes: [], range: [y.lowerBound, y.upperBound])
        }
        return .init("What a shock does", file: "Responses to \(system.names[shock])", notes: ["A surprise of one standard deviation in \(system.names[shock]) at step 0, and what follows in each series. The band is the 95% interval. Series react at once only to shocks of those before them in the order \(system.names.formatted(.list(type: .and, width: .narrow)))."], plot)
    }

    /// Where the uncertainty of the forecasts of one series comes from.
    static func shares(_ system: SeriesSystem, _ series: Int) -> ResultPlot {
        let steps = system.shares[series]
        let rects = steps.enumerated().flatMap { h, shares -> [V.Rect] in
            var low = 0.0
            return shares.enumerated().map { i, share in
                defer { low += 100 * share }
                return .init(x: [Double(h) + 0.68, Double(h) + 1.32], y: [low, low + 100 * share], series: i, level: nil, text: "")
            }
        }
        return .init("Where the uncertainty comes from", file: "Variance decomposition of \(system.names[series])", notes: ["How much of the variance of the forecast errors comes from shocks to each series."],
            PlotContentView(x: "Steps ahead", y: "Share of the variance, %", height: 240, over: (0.3...(Double(steps.count) + 0.7), 0...100), series: system.names, colors: several, rects: rects))
    }

    /// A series of the system that is not the first one, with its forecasts.
    static func other(_ fit: SeriesFit, _ system: SeriesSystem, _ series: Int) -> ResultPlot {
        let data = fit.data, ahead = system.forecasts[series - 1], first = max(0, data.count - max(4 * ahead.count, 24)), places = Array(data.places[first...]), values = Array(data.predictors[series - 1][first...])
        return .init("Forecasts of the other series", file: "Forecast of \(system.names[series])",
            PlotContentView(x: time(data), y: system.names[series], height: 240, over: (places[0]...(ahead.last?.place ?? places.last! + 1), over(values + edges(ahead))), colors: [blue, orange], bands: bands(ahead, 1),
                            paths: [line(places, values, 0), V.line([(places.last!, values.last!)] + ahead.map { ($0.place, $0.mean) }, 1)], lineWidth: 1.8, xTicks: ticks(data, from: first, ahead: ahead.count)))
    }
}
#endif
