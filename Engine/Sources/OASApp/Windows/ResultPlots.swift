#if os(Windows)
import Foundation
import OASCore
import OASData
import OASModels

/// A plot of a fitted model with its notes.
struct ResultPlot {
    let title: String, fileName: String
    var notes: [String] = []
    let plot: PlotContentView

    init(_ title: String, file: String? = nil, notes: [String] = [], _ plot: PlotContentView) { (self.title, fileName, self.notes, self.plot) = (title, file ?? title, notes, plot) }

    private static let gray = "#8E8E93", blue = "#0A84FF", orange = "#FF9F0A"
    private typealias Line = PlotContentView

    private static func padded(_ values: [Double], _ share: Double = 0.04) -> ClosedRange<Double> {
        let v = values.filter(\.isFinite)
        guard let low = v.min(), let high = v.max(), high > low else { let m = v.first ?? 0; return (m - 1)...(m + 1) }
        return (low - share * (high - low))...(high + share * (high - low))
    }

    // MARK: How well the model fits

    /// Everything except the plots of groups and of the predicted probabilities, as in the reports of the Mac app.
    static func fit(_ result: ModelResult) -> [ResultPlot] {
        let fit = result.fit
        func curve(_ points: [ModelResult.Point], dots: Bool, _ x: String, _ y: String) -> PlotContentView {
            PlotContentView(x: x, y: y, height: 280, over: (0...1, 0...1), colors: [blue, gray],
                            paths: [Line.line([(0, 0), (1, 1)], 1, isDashed: true, isThin: true), Line.line(points.map { ($0.x, $0.y) }, 0)], points: dots ? points : [], pointSize: 40)
        }
        if fit.family.isBinary {
            return [.init("ROC curve", notes: ["Further above the dashed line is better. The area is \(Format.number(fit.areaUnderROC ?? .nan))."], curve(result.roc, dots: false, "False positive rate", "True positive rate")),
                    .init("Predicted and observed", notes: ["Rows in ten equal groups by predicted probability. Points near the dashed line mean good calibration."],
                          curve(result.calibration, dots: true, "Mean predicted probability", "Observed share"))]
        }
        if fit.family.isCount {
            let most = Double(result.countShares.map(\.count).max() ?? 1), high = result.countShares.map(\.share).max() ?? 1
            return [.init("Observed and fitted counts", notes: ["The share of rows with each count. Bars of similar height mean the model fits. A Poisson model often predicts too few zeros and too few large counts."],
                PlotContentView(x: "Count", y: "Share of rows", height: 300, over: (-0.6...(most + 0.6), 0...(1.05 * max(1e-9, high))), series: ["Observed", "Fitted"], colors: ["#B4B4B9", blue],
                    rects: result.countShares.map { c in let k = Double(c.count); return .init(x: c.isObserved ? [k - 0.4, k] : [k, k + 0.4], y: [0, c.share], series: c.isObserved ? 0 : 1, level: nil, text: "") },
                    xTicks: result.countShares.filter(\.isObserved).map { .init(value: Double($0.count), name: "\($0.count)") }))]
        }
        if let curves = fit.survival {
            let isCox = fit.family == .cox, last = max(curves.observed.last?.time ?? 1, curves.fitted.last?.time ?? 1)
            func points(_ c: [SurvivalCurves.Point], steps: Bool) -> [(Double, Double)] {
                var drawn: [(Double, Double)] = [(0, 1)]
                for p in c { if steps { drawn.append((p.time, drawn.last!.1)) }; drawn.append((p.time, p.share)) }
                return drawn
            }
            return [.init("Share still ongoing", notes: [isCox
                ? "Observed is the Kaplan–Meier estimate. Fitted is the model, averaged over the rows. Cox takes its shape over time from the data, so the lines are close even when the model is poor."
                : "Observed is the Kaplan–Meier estimate. Fitted is the model, averaged over the rows. Close lines mean this model's shape over time suits the data."],
                PlotContentView(x: "Duration", y: "Share still ongoing", height: 320, over: (0...last, 0...1), series: ["Observed", "Fitted"], colors: [gray, blue],
                                paths: [Line.line(points(curves.observed, steps: true), 0), Line.line(points(curves.fitted, steps: isCox), 1)]))]
        }
        if fit.family.isCategorical { return [] }
        let x = padded(result.residuals.map(\.x))
        var plots = [ResultPlot("Residuals and fitted values", notes: [result.quantiles.isEmpty
            ? "The difference between each row and the mean that the model expects. It holds the random parameters as well as the error, so the band may widen where a variable with a random coefficient is far from zero. A curve suggests a problem."
            : "Look for an even band around zero. A curve or funnel suggests a problem."],
            PlotContentView(x: "Fitted value", y: "Residual", height: 280, over: (x, padded(result.residuals.map(\.y) + [0])), colors: [blue, gray],
                            paths: [Line.line([(x.lowerBound, 0), (x.upperBound, 0)], 1, isDashed: true, isThin: true)], points: result.residuals, opacity: 0.55))]
        if !result.quantiles.isEmpty {
            let x = padded(result.quantiles.map(\.x))
            plots.append(.init("Normal Q–Q", notes: ["Points near the dashed line mean the residuals are close to normal."],
                PlotContentView(x: "Normal quantile", y: "Standardised residual", height: 280, over: (x, padded(result.quantiles.map(\.y) + [x.lowerBound, x.upperBound])), colors: [blue, gray],
                                paths: [Line.line([(x.lowerBound, x.lowerBound), (x.upperBound, x.upperBound)], 1, isDashed: true, isThin: true)], points: result.quantiles, opacity: 0.55)))
        }
        return plots
    }

    static func coefficient(_ c: RandomCoefficient, _ fit: FittedModel) -> ResultPlot {
        let points = DistributionPlot(coefficient: c).points, high = points.map(\.density).max() ?? 1
        let parts = [points.filter { $0.x <= 0 }, points.filter { $0.x >= 0 }]
        let low = points.first?.x ?? 0, last = points.last?.x ?? 1
        return .init("How the coefficient of \(c.name) differs", file: "Coefficient of \(c.name)",
            notes: ["\(String(localized: c.distribution.title)) distribution, as estimated, over the \(fit.design.panelVariable == nil ? "rows" : "units"). The dashed line is the mean."],
            PlotContentView(x: "Coefficient", y: "", height: 200, over: (low...max(last, low + 1e-9), 0...(1.05 * max(high, 1e-9))),
                series: ["Below 0: \(Format.percent(1 - c.sharePositive))", "Above 0: \(Format.percent(c.sharePositive))"], colors: [orange, blue, gray],
                bands: parts.enumerated().compactMap { i, p in p.count < 2 ? nil : .init(at: p.map(\.x), low: p.map { _ in 0 }, high: p.map(\.density), series: i, isUpright: false, isFaint: false) },
                paths: [Line.line([(c.mean, 0), (c.mean, 1.05 * high)], 2, isDashed: true, isThin: true)], opacity: 0.65, yTicks: []))
    }

    // MARK: Groups

    /// Each group's difference from the average or, with a slope, its own effect.
    static func groups(_ effects: [GroupEffect], slope: (name: String, mean: Double)? = nil, intercept: String? = nil, isWhereSlopesAreZero: Bool = false) -> ResultPlot {
        // With many groups, the lowest and highest are the ones worth seeing.
        let most = 60, half = most / 2, sorted = effects.sorted { $0.value < $1.value }, shown = sorted.count > most ? Array(sorted.prefix(half) + sorted.suffix(half)) : sorted
        let title = slope.map { "Effect of \($0.name) in each group" } ?? intercept.map { "Group effects, \($0)" } ?? "Group effects"
        let note = slope != nil ? "Each group's own coefficient. The dashed line is the average. Estimates for groups with little information are pulled towards it."
            : sorted.count > most ? "The \(half) lowest and \(half) highest of \(sorted.count.formatted()) groups. Estimates for small groups are pulled towards zero."
            : "How far each group lies from the average, given its explanatory variables. Estimates for small groups are pulled towards zero."
        let x = -0.6...(Double(shown.count) - 0.4), y = padded(shown.map(\.value) + [slope?.mean ?? 0], 0.05)
        return .init(title, notes: (isWhereSlopesAreZero ? ["These differences hold where the variables with random slopes are 0."] : []) + [note],
            PlotContentView(x: "", y: slope == nil ? "Difference from the average group" : "Coefficient", height: 260, over: (x, y), colors: [blue, gray],
                rects: slope != nil ? [] : shown.enumerated().map { i, e in .init(x: [Double(i) - 0.4, Double(i) + 0.4], y: [min(0, e.value), max(0, e.value)], series: 0, level: nil, text: "") },
                paths: slope.map { [Line.line([(x.lowerBound, $0.mean), (x.upperBound, $0.mean)], 1, isDashed: true, isThin: true)] } ?? [],
                points: slope == nil ? [] : shown.enumerated().map { .init(id: $0, x: Double($0), y: $1.value) }, pointSize: 45,
                xTicks: shown.enumerated().map { .init(value: Double($0), name: $1.name) }))
    }

    static func groups(_ fit: FittedModel) -> [ResultPlot] {
        var plots: [ResultPlot] = []
        if !fit.groupEffects.isEmpty { plots.append(groups(fit.groupEffects, intercept: fit.family.isZeroInflated ? "expected count" : nil, isWhereSlopesAreZero: !fit.randomSlopes.isEmpty)) }
        if !fit.zeroGroupEffects.isEmpty { plots.append(groups(fit.zeroGroupEffects, intercept: "extra zeros", isWhereSlopesAreZero: !fit.zeroRandomSlopes.isEmpty)) }
        plots += fit.randomSlopes.map { groups($0.groups, slope: ($0.name, $0.mean)) }
        plots += fit.zeroRandomSlopes.map { groups($0.groups, slope: ("\($0.name) on the extra zeros", $0.mean)) }
        plots += fit.categoryEffects.map { e in
            e.variable == nil ? groups(e.groups, intercept: e.name, isWhereSlopesAreZero: fit.categoryEffects.contains { $0.category == e.category && $0.variable != nil }) : groups(e.groups, slope: (e.name, e.mean))
        }
        return plots
    }

    // MARK: Effects

    /// How the probability of each outcome category changes along one numeric variable.
    static func probabilities(_ fit: FittedModel, along input: PredictionInput, _ inputs: [PredictionInput]) -> ResultPlot {
        var values = Dictionary(uniqueKeysWithValues: inputs.map { ($0.id, $0.start) })
        let steps = 60, categories = fit.design.categories, low = input.range.lowerBound, high = input.range.upperBound
        var lines = Array(repeating: [(Double, Double)](), count: categories.count)
        for i in 0...steps {
            let x = low + (high - low) * Double(i) / Double(steps)
            values[input.id] = .number(x)
            for (k, c) in ((try? fit.predict(values).categories) ?? []).enumerated() { lines[k].append((x, c.value)) }
        }
        return .init("Predicted probabilities", file: "Predicted probabilities, \(input.term.name)", notes: ["Over the range in your data, with other numeric variables at their mean and categories at their reference."],
            PlotContentView(x: input.term.name, y: "Probability", height: 320, over: (low...max(high, low + 1e-9), 0...1), series: categories, colors: (0..<max(8, categories.count)).map { PlotPalette.standard.color($0).hex },
                            paths: lines.enumerated().map { Line.line($1, $0) }))
    }

    static func marginal(_ fit: FittedModel, _ design: MarginalEffectDesign = .init()) -> ResultPlot {
        let m = MarginalEffectLayout(fit: fit, design: design), isBars = design.marks == .bars
        let x = padded(m.items.flatMap { [$0.value, $0.lower, $0.upper] } + [0]), y = -(Double(max(m.names.count, 1)) - 0.5)...0.5
        func series(_ i: MarginalEffectLayout.Item) -> Int { m.shown.firstIndex(of: i.category) ?? 0 }
        let count = max(1, m.shown.count)
        return .init("Plot of the marginal effects", file: "Marginal effects",
            notes: ["The lines are 95% intervals. An interval that crosses the dashed line at 0 means that the direction of the effect is not clear. The effect of a number is for one unit more of it, so its size depends on the unit."],
            PlotContentView(x: fit.family == .linear ? "Average change in the outcome" : fit.family.isCount ? "Average change in the expected count" : "Average change in the probability", y: "",
                height: 70 + Double(m.names.count) * max(44, Double(m.shown.count) * (design.showsValues ? 30 : 18) + 8), over: (x, y), series: m.shown, colors: (m.shown.isEmpty ? [m.color(nil).hex] : m.shown.map { m.color($0).hex }) + [gray],
                rects: (isBars ? m.items.map { .init(x: [min(0, $0.value), max(0, $0.value)], y: [$0.y - $0.height / 2, $0.y + $0.height / 2], series: series($0), level: nil, text: "") } : [])
                    + (design.showsValues ? m.items.map { i in let up = isBars ? i.height * 0.1 : i.height * 0.12; return .init(x: [i.value, i.value], y: [i.y + up, i.y + up], series: 0, level: nil, text: Format.number(i.value)) } : []),
                paths: [Line.line([(0, y.lowerBound), (0, y.upperBound)], count, isDashed: true, isThin: true)]
                    + m.items.filter { $0.lower.isFinite && $0.upper.isFinite }.map { i in
                        .init(x: [i.lower, i.upper], y: [i.y, i.y], series: series(i), isDashed: false, isThin: false, isInk: isBars, isFaint: false)
                    },
                points: isBars ? [] : m.items.map { .init(id: $0.id, x: $0.value, y: $0.y) }, pointSeries: m.items.map(series), opacity: isBars ? 0.6 : 1, pointSize: 50, hasBars: true,
                yTicks: m.names.enumerated().map { .init(value: -Double($0), name: $1.replacing("\n", with: " ")) }))
    }

    static func beforeAfter(_ result: BeforeAfterResult, _ fit: FittedModel) -> ResultPlot {
        let p = result.periods, step = max(1, Int((Double(p.count) / 7).rounded(.up)))
        func line(_ value: (BeforeAfterResult.Period) -> Double?) -> [(Double, Double)] { p.compactMap { q in value(q).map { (Double(q.id), $0) } } }
        let treated = line(\.treated), others = line(\.others), expected = line(\.expected), dots = [treated, others, expected]
        let y = padded(dots.flatMap { $0.map(\.1) }, 0.06), start = p.first(where: \.isAfter).map { Double($0.id) - 0.5 }
        return .init("Both groups over time", file: "Before and after",
            notes: ["Averages of the data. The dashed line is what the model expects for the group with the intervention if it had not had it. The effect is the distance between the two lines after the start."],
            PlotContentView(x: "Time", y: result.outcomeTitle(fit), height: 300, over: (-0.5...(Double(p.count) - 0.5), y), series: [result.treatedName, result.untreatedName, "Expected without it"], colors: [blue, gray, orange, gray],
                paths: (start.map { [Line.line([($0, y.lowerBound), ($0, y.upperBound)], 3, isDashed: true, isThin: true)] } ?? []) + [Line.line(others, 1), Line.line(expected, 2, isDashed: true), Line.line(treated, 0)],
                points: dots.flatMap { $0 }.enumerated().map { .init(id: $0, x: $1.0, y: $1.1) }, pointSeries: dots.enumerated().flatMap { i, d in d.map { _ in i } }, pointSize: 22,
                xTicks: stride(from: 0, to: p.count, by: step).map { .init(value: Double($0), name: p[$0].label) }))
    }

    static func study(_ study: CountStudy) -> ResultPlot {
        let p = study.periods, step = max(1, Int((Double(p.count) / 7).rounded(.up)))
        func line(_ value: (CountStudy.Period) -> Double?) -> [(Double, Double)] { p.compactMap { q in value(q).map { (Double(q.id), $0) } } }
        let lines = [("With the intervention", blue, line(\.treated), false), ("Other units", gray, line(\.others), false), ("Expected without it", orange, line(\.expected), true)].filter { !$0.2.isEmpty }
        let y = padded(lines.flatMap { $0.2.map(\.1) }, 0.06), start = p.first(where: \.isAfter).map { Double($0.id) - 0.5 }
        return .init("Over time", file: "Before and after", notes: [study.periodNote],
            PlotContentView(x: "Time", y: study.periodTitle, height: 300, over: (-0.5...(Double(p.count) - 0.5), y), series: lines.map(\.0), colors: lines.map(\.1) + [gray],
                paths: (start.map { [Line.line([($0, y.lowerBound), ($0, y.upperBound)], lines.count, isDashed: true, isThin: true)] } ?? []) + lines.enumerated().reversed().map { Line.line($1.2, $0, isDashed: $1.3) },
                points: lines.flatMap(\.2).enumerated().map { .init(id: $0, x: $1.0, y: $1.1) }, pointSeries: lines.enumerated().flatMap { i, l in l.2.map { _ in i } }, pointSize: 22,
                xTicks: stride(from: 0, to: p.count, by: step).map { .init(value: Double($0), name: p[$0].label) }))
    }

    /// The plots of a report, in the order of the Mac app.
    static func report(_ result: ModelResult) -> [(ResultPlot, height: Double)] {
        let fit = result.fit, usual = Double(Report.plotSize.height)
        var plots: [(ResultPlot, height: Double)] = []
        if let b = fit.beforeAfter, b.periods.count > 1 { plots.append((beforeAfter(b, fit), usual)) }
        plots += Self.fit(result).map { ($0, usual) }
        if !fit.marginalEffects.isEmpty {
            let rows = MarginalEffectLayout.rows(fit).count * max(2, MarginalEffectLayout.categories(fit).count), m = marginal(fit)
            plots.append((ResultPlot("Average marginal effects with 95% intervals", m.plot), min(560, max(usual, 70 + 17 * Double(rows)))))
        }
        plots += fit.randomCoefficients.map { (coefficient($0, fit), usual) }
        return plots
    }
}
#endif
