#if os(Windows)
import Foundation
import OASData
import OASDistributions
import OASModels

private func text(_ x: LocalizedStringResource) -> String { String(localized: x) }

/// The Distribution Fitter screen, except for the plots.
struct FitterView: Encodable {
    struct Row: Encodable { let id: String, title: String, isTop: Bool, isShown: Bool, values: [String], p: String?, state: String }
    struct Option: Encodable { let id: String, title: String }
    struct Details: Encodable { let title: String, use: String, parameters: TableView, parameterNote: String?, tests: TableView, testNote: String }
    struct Skipped: Encodable { let name: String, reason: String }
    struct Result: Encodable {
        /// Changes with the values and with the distribution that is shown, and so with the plots.
        let key: String
        let name: String, sentences: [String], note: String, criterion: String, criteria: [Option], headers: [String], rows: [Row], copy: TableView, details: Details?, skipped: [Skipped]
    }
    let form: [FormSection], canFit: Bool, isFitting: Bool, isBusy: Bool, problem: String?, result: Result?

    @ScreenActor init(_ fitter: DistributionFitter, _ variables: [Variable]) {
        let numeric = variables.filter { $0.column.kind == .numeric }, column = numeric.first { $0.id == fitter.choice.variable }?.column, choice = fitter.choice
        let counts = column.map { DistributionFitter.counts(DistributionFitter.values($0)) } ?? (arePossible: false, areLikely: false)
        let areCounts = counts.arePossible && (choice.areCounts ?? counts.areLikely), chosen = fitter.kinds(areCounts: areCounts).count
        var fields: [FormField] = [numeric.isEmpty ? .info("variable", "Variable", "This sheet has no suitable variables.")
            : .choice("variable", "Variable", choice.variable.map { "\($0)" } ?? "", (choice.variable == nil ? [("", "Choose…")] : []) + numeric.map { ("\($0.id)", $0.column.name) })]
        if counts.arePossible {
            var field = FormField.choice("areCounts", "The values are", "\(areCounts)", [("true", "Counts"), ("false", "Measurements")])
            field.note = "Counts and measurements have different distributions, which cannot be ranked together."
            fields.append(field)
        }
        var scope = FormField.choice("scope", "Compare", caseName(choice.scope), DistributionFitter.Scope.allCases.map { (caseName($0), text($0.title)) })
        scope.note = "\(chosen) distributions. Those that do not suit the values are left out, with the reason."
        fields.append(scope)
        if choice.scope == .custom {
            for support in areCounts ? [DistributionKind.Support.counts] : [.real, .positive, .unit] {
                let kinds = DistributionKind.allCases.filter { $0.support == support }
                fields.append(.init(id: "custom.\(caseName(support))", kind: .chips, title: text(support.title), value: kinds.filter(choice.custom.contains).map(\.rawValue).joined(separator: ","),
                                    options: kinds.map { .init(id: $0.rawValue, title: text($0.title), help: text($0.use)) }))
            }
        }
        form = [FormSection(title: "", fields: fields)]
        (canFit, isFitting, problem) = (column != nil && !fitter.isFitting && chosen > 0, fitter.isFitting, fitter.problem.map(text))
        isBusy = fitter.isFitting || fitter.pValues.values.contains(.running)
        result = fitter.report.map { Self.result(fitter, $0) }
    }

    @ScreenActor private static func result(_ fitter: DistributionFitter, _ report: DistributionFitter.Report) -> Result {
        let c = report.comparison, top = Set(c.top.map(\.kind)), statistic: DistributionComparison.Criterion = c.areCounts ? .chiSquared : .andersonDarling
        let rows = c.ranked(by: fitter.criterion).map { fit in
            let (p, state): (String?, String) = if c.areCounts { (fit.chiSquared?.p.map(Format.p) ?? "–", "done") } else {
                switch fitter.pValues[fit.kind] {
                case .running: (nil, "running")
                case .done(let b): (Format.p(b.main), "done")
                case .failed: ("–", "failed")
                case nil: (nil, "open")
                }
            }
            return Row(id: fit.kind.rawValue, title: text(fit.kind.title), isTop: top.contains(fit.kind), isShown: fit.kind == fitter.shown,
                       values: ["\(fit.estimates.count)", Format.number(fit.aicc), Format.statistic(c.difference(fit)), Format.percent(c.weight(fit)), statistic.value(fit).map(Format.number) ?? "–"], p: p, state: state)
        }
        let details = c.fits.first { $0.kind == fitter.shown }.map { fit in
            Details(title: text(fit.kind.title), use: text(fit.kind.use),
                    parameters: TableView("", TableText(headers: ["Parameter", "Estimate", "Std. error", "95% low", "95% high"],
                                                        rows: fit.estimates.map { e in [DistributionFitter.name(e), Format.number(e.value)] + [e.standardError, e.lower, e.upper].map { $0.map(Format.number) ?? "–" } })),
                    parameterNote: fit.estimates.contains { $0.standardError == nil } ? "– : the usual standard errors do not apply to this parameter." : nil,
                    tests: TableView("", TableText(headers: ["Test of the fit", "Statistic", "p-value"], rows: fitter.tests(fit).map { [$0.name, Format.number($0.value), $0.p.map(Format.p) ?? "–"] })),
                    testNote: fit.kind.isCount ? (fit.chiSquared?.df == nil ? "There are too few different counts for a test of this distribution." : "Neighboring counts are put together until at least 5 rows are expected in each cell.")
                        : "The p-values come from 999 samples simulated from this distribution and fitted again. Printed tables and many programs give p-values that are too large here, because the parameters come from the same values.")
        }
        return Result(key: "\(report.name)|\(c.values.count)|\(c.fits.count)|\(c.values.reduce(0, +))|\(fitter.shown?.rawValue ?? "")", name: report.name, sentences: fitter.sentences,
                      note: "\(c.values.count) values of \(report.name), \(report.missing) missing.", criterion: fitter.criterion.rawValue,
                      criteria: DistributionComparison.Criterion.all(counts: c.areCounts).map { Option(id: $0.rawValue, title: text($0.title)) },
                      headers: ["Distribution", "Parameters", "AICc", "Difference", "Weight", text(statistic.title), "p-value"], rows: rows, copy: TableView(fitter.tables[0]), details: details,
                      skipped: c.skipped.map { Skipped(name: text($0.kind.title), reason: text($0.problem.text)) })
    }
}

extension DistributionFitter {
    func set(_ field: String, _ value: String) {
        switch field {
        case "variable": (choice.variable, choice.areCounts) = (Int(value), nil)
        case "areCounts": choice.areCounts = value == "true"
        case "scope": choice.scope = named(value, Scope.self) ?? choice.scope
        case "criterion": criterion = DistributionComparison.Criterion(rawValue: value) ?? criterion
        case "shown": shown = DistributionKind(rawValue: value) ?? shown
        case "simulate": if let kind = DistributionKind(rawValue: value) { simulate([kind]) }
        case let f where f.hasPrefix("custom."):
            let group = DistributionKind.allCases.filter { "custom." + caseName($0.support) == f }
            choice.custom = choice.custom.subtracting(group).union(value.split(separator: ",").compactMap { DistributionKind(rawValue: String($0)) })
        default: break
        }
    }

    /// The values with the fit that is shown and the two best others.
    var drawn: (name: String, values: [Double], fits: [FittedDistribution])? {
        guard let report, let fit = report.comparison.fits.first(where: { $0.kind == shown }) else { return nil }
        return (report.name, report.comparison.values, [fit] + report.comparison.fits.filter { $0.kind != fit.kind }.prefix(2))
    }
}

/// The plots of the fit that is shown.
struct FitPlotView: Encodable {
    let title: String, fileName: String, notes: [String], plot: PlotContentView

    private static let gray = "#8E8E93", blue = "#0A84FF"

    static func all(_ name: String, _ values: [Double], _ fits: [FittedDistribution]) -> [FitPlotView] {
        let data = DistributionPlotData(values, fits), title = text(fits[0].kind.title)
        let hidden = data.hidden > 0 ? ["\(data.hidden) values far from the others are not drawn. The fit uses them."] : []
        func padded(_ v: [Double]) -> ClosedRange<Double> {
            guard let low = v.min(), let high = v.max(), high > low else { let m = v.first ?? 0; return (m - 1)...(m + 1) }
            return (low - 0.04 * (high - low))...(high + 0.04 * (high - low))
        }
        if !data.counts.isEmpty {
            let first = Double(data.counts.map(\.count).min()!), last = Double(data.counts.map(\.count).max()!)
            return [FitPlotView(title: "Observed and fitted counts", fileName: "\(title), counts of \(name)", notes: hidden,
                plot: PlotContentView(x: "Count", y: "Share of rows", height: 300, over: ((first - 0.6)...(last + 0.6), 0...(1.05 * max(1e-9, data.counts.map(\.share).max()!))), series: ["Observed", "Fitted"], colors: ["#B4B4B9", blue],
                    rects: data.counts.map { c in let k = Double(c.count); return .init(x: c.isObserved ? [k - 0.4, k] : [k, k + 0.4], y: [0, c.share], series: c.isObserved ? 0 : 1, level: nil, text: "") },
                    xTicks: data.counts.filter(\.isObserved).map { .init(value: Double($0.count), name: "\($0.count)") }))]
        }
        func agreement(_ points: [ModelResult.Point], _ x: String, _ y: String) -> PlotContentView {
            let low = points.map(\.y).min() ?? 0, high = points.map(\.y).max() ?? 1
            return PlotContentView(x: x, y: y, height: 280, over: (padded(points.map(\.x) + [low, high]), padded(points.map(\.y))), colors: [blue, gray], paths: [PlotContentView.line([(low, low), (high, high)], 1, isDashed: true, isThin: true)],
                                   points: points, opacity: 0.55)
        }
        let titles = data.curves.map { text($0.kind.title) }, x = data.bins.first!.lower...data.bins.last!.upper
        let highest = max(data.heights.max() ?? 1, data.curves.flatMap { $0.points.map(\.y) }.max() ?? 0)
        // A share holds from its value up to the next one.
        var steps: [(Double, Double)] = []
        for p in data.observed { if let last = steps.last { steps.append((p.x, last.1)) }; steps.append((p.x, p.y)) }
        return [
            FitPlotView(title: "Histogram and fitted densities", fileName: "\(title), density of \(name)", notes: ["The solid line is the chosen distribution, and the dashed lines are the best others."] + hidden,
                plot: PlotContentView(x: name, y: "Density", height: 320, over: (x, 0...(1.05 * highest)), series: titles, colors: Array([blue, "#FF9F0A", "#30B050", "#AF52DE"].prefix(titles.count)) + [gray],
                    rects: data.bins.enumerated().map { .init(x: [$1.lower, $1.upper], y: [0, data.heights[$0]], series: titles.count, level: nil, text: "") },
                    paths: data.curves.enumerated().map { i, c in PlotContentView.line(c.points.map { ($0.x, $0.y) }, i, isDashed: i > 0, isThin: i > 0) }, opacity: 0.3, lineWidth: 2.5)),
            FitPlotView(title: "Q–Q plot", fileName: "\(title), Q–Q plot of \(name)", notes: ["Points on the line mean a good fit. The ends show how well the tails fit."] + hidden, plot: agreement(data.quantiles, "Quantile of the distribution", name)),
            FitPlotView(title: "P–P plot", fileName: "\(title), P–P plot of \(name)", notes: ["Points on the line mean a good fit. This plot shows the middle of the distribution best."],
                plot: agreement(data.probabilities, "Fitted probability", "Observed share")),
            FitPlotView(title: "Cumulative distribution", fileName: "\(title), cumulative distribution of \(name)", notes: [],
                plot: PlotContentView(x: name, y: "Share of values up to here", height: 280, over: (x, 0...1), series: ["Observed", "Fitted"], colors: [gray, blue],
                    paths: [PlotContentView.line(steps, 0), PlotContentView.line(data.cumulative.map { ($0.x, $0.y) }, 1)])),
        ]
    }
}
#endif
