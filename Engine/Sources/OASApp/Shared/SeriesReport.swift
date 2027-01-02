import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// A fitted time series model in words and tables.
struct SeriesReport: Identifiable, Sendable {
    let id = UUID()
    let fit: SeriesFit
    /// The data as they were read for this model, to fit it again and to save it.
    let columns: [DataColumn]

    /// ETS alone says little to those who do not know it.
    var name: String { if case .smoothing = fit.model { String(localized: "Exponential smoothing, \(fit.name)") } else { fit.name } }

    private var isVolatility: Bool { if case .volatility = fit.model { true } else { false } }

    var sentences: [String] {
        var s: [String] = []
        let data = fit.data
        if let first = fit.forecasts.first, let last = fit.forecasts.last {
            s.append(String(localized: "The forecast of \(data.name) for \(first.label) is \(Format.number(first.mean)), with a 95% interval from \(Format.number(first.lower95)) to \(Format.number(first.upper95))."))
            if last.id != first.id { s.append(String(localized: "For \(last.label), \(last.id) steps ahead, it is \(Format.number(last.mean)), from \(Format.number(last.lower95)) to \(Format.number(last.upper95)).")) }
        }
        if fit.tried > 0, let system = fit.system {
            s.append(String(localized: "\(fit.tried) numbers of lags were compared as vector autoregressions, and \(fit.candidates[0].name) has the lowest AICc.") + (system.rank == nil ? "" : " " + String(localized: "Error correction needs one lag less.")))
        } else if fit.tried > 0 { s.append(String(localized: "\(fit.tried) models were tried, and \(fit.name) has the lowest AICc.")) }
        s += interruption
        for e in fit.estimates where e.part == .regression && !hasLongRun && data.predictorNames.contains(e.name) {
            guard let p = e.pValue, p < 0.05 else { continue }
            let place = e.group.map { " (\($0))" } ?? ""
            s.append(e.value > 0 ? String(localized: "\(data.name)\(place) is higher when \(e.name) is higher (coefficient \(Format.number(e.value)), p \(Self.p(p))).")
                     : String(localized: "\(data.name)\(place) is lower when \(e.name) is higher (coefficient \(Format.number(e.value)), p \(Self.p(p)))."))
        }
        if let test = fit.holdoutAccuracy, let scaled = test.scaled {
            let step = fit.season > 1 ? String(localized: "the average change from one season to the next") : String(localized: "the average change from one value to the next")
            s.append(scaled < 1 ? String(localized: "On the \(fit.forecasts.count) values that were kept aside, the forecasts miss by \(Format.number(test.meanAbsolute)) on average. That is less than \(step) (MASE \(Format.number(scaled))).")
                     : String(localized: "On the \(fit.forecasts.count) values that were kept aside, the forecasts miss by \(Format.number(test.meanAbsolute)) on average. That is no better than \(step) (MASE \(Format.number(scaled)))."))
        }
        s += volatility + structure + regimes + threshold + counts + (fit.system.map(sentences) ?? longRun) + fit.checks.compactMap(sentence)
        if let box = fit.ljungBox, box.pValue >= 0.05 { s.append(String(localized: "There is no clear sign of structure left in the residuals (Ljung–Box p \(Self.p(box.pValue))).")) }
        return s
    }

    private func figure(_ kind: SeriesFigure.Kind) -> Double? { fit.figures.first { $0.kind == kind }?.value }

    private var intervention: InterventionForm? { if case .interrupted(let form) = fit.model { form } else { nil } }

    /// Whether the series differs from what its past led to expect, and in what way.
    private var interruption: [String] {
        guard let form = intervention else { return [] }
        let name = fit.data.name, effects = fit.estimates.filter { $0.part == .effect && $0.name != "Trend after" }, shares = fit.estimates.filter { $0.part == .share }
        // The average if the effect can change, and otherwise the only one there is.
        guard let i = effects.firstIndex(where: { $0.name.hasPrefix("Average") || $0.name == "Effect" }), let p = effects[i].pValue, let low = effects[i].lower, let high = effects[i].upper else { return [] }
        let e = effects[i], share = shares.first { $0.name == e.name }
        let size = if let share, let a = share.lower, let b = share.upper {
            String(localized: "\(Format.number(abs(share.value)))% (95% interval from \(Format.number(a))% to \(Format.number(b))%)")
        } else { String(localized: "\(Format.number(abs(e.value))) (95% interval from \(Format.number(low)) to \(Format.number(high)))") }
        let base = fit.data.comparisonName.map { String(localized: "the earlier trend and \($0)") } ?? String(localized: "the earlier trend")
        var s = [p >= 0.05 ? String(localized: "It is not clear whether \(name) changed. After the start it differs on average by \(e.value < 0 ? "−" : "")\(size) from what \(base) led to expect (p \(Self.p(p))).")
                 : e.value > 0 ? String(localized: "After the start \(name) is higher on average than \(base) led to expect, by \(size), p \(Self.p(p)).")
                 : String(localized: "After the start \(name) is lower on average than \(base) led to expect, by \(size), p \(Self.p(p)).")]
        func change(_ name: String) -> SeriesEstimate? { fit.estimates.first { $0.part == .regression && $0.name == name } }
        if form.change == .levelAndSlope, let level = change("Change in level")?.pValue, let slope = change("Change in slope")?.pValue {
            s.append(String(localized: "The level at the start: \(level < 0.05 ? String(localized: "a clear change") : String(localized: "no clear change")) (p \(Self.p(level))). The trend after it: \(slope < 0.05 ? String(localized: "a clear change") : String(localized: "no clear change")) (p \(Self.p(slope)))."))
        }
        s.append(fit.data.comparison == nil ? String(localized: "This takes for granted that the earlier trend would have gone on. Anything else that happened at the same time counts as part of the effect. A comparison series can rule some of that out.")
                 : String(localized: "This takes for granted that both series would have moved alike without the change."))
        return s
    }

    /// How large the swings are now, and how they change.
    private var volatility: [String] {
        guard case .volatility(let form) = fit.model, let path = fit.paths.first(where: { $0.kind == .volatility }), let now = path.values.last ?? nil, let next = path.ahead.last else { return [] }
        var s = [String(localized: "At the end of the series the standard deviation of the errors is \(Format.number(now)). The model expects \(Format.number(next)) for \(path.ahead.count) steps ahead.")]
        if let long = figure(.longRunDeviation) { s.append(String(localized: "In the long run it returns to \(Format.number(long)).")) }
        if let half = figure(.halfLife) { s.append(half < 1 ? String(localized: "After a shock, more than half of the extra variance is gone after one step.") : String(localized: "After a shock, half of the extra variance is gone after about \(half.formatted(.number.precision(.fractionLength(0)))) steps.")) }
        if form.kind != .garch, form.errors == 1, let sign = fit.estimates.first(where: { $0.id == form.lags + 3 }), let p = sign.pValue {
            let falls = form.kind == .gjr ? sign.value > 0 : sign.value < 0
            s.append(p >= 0.05 ? String(localized: "There is no clear sign that falls and rises of the same size raise the variance differently (p \(Self.p(p))).")
                     : falls ? String(localized: "A fall raises the variance more than a rise of the same size (p \(Self.p(p))).") : String(localized: "A rise raises the variance more than a fall of the same size (p \(Self.p(p)))."))
        }
        return s
    }

    /// What the regimes are like, how long they last, and whether they are needed.
    private var regimes: [String] {
        guard case .regimes = fit.model else { return [] }
        var s: [String] = []
        for path in fit.paths where path.kind == .probability {
            let chances = zip(path.values, fit.data.values).compactMap { p, y in p.map { ($0, y) } }, total = chances.reduce(0) { $0 + $1.0 }
            guard total > 0, let stay = fit.estimates.first(where: { $0.part == .transition && $0.name == "Stay in regime \(path.id + 1)" })?.value, stay < 1 else { continue }
            s.append(String(localized: "\(path.name) applies \(Format.percent(total / Double(chances.count))) of the time, with values of \(Format.number(chances.reduce(0) { $0 + $1.0 * $1.1 } / total)) on average. Once there, it lasts about \((1 / (1 - stay)).formatted(.number.precision(.fractionLength(0)))) steps on average."))
        }
        if let (path, chance) = fit.paths.compactMap({ p in (p.values.last ?? nil).map { (p, $0) } }).max(by: { $0.1 < $1.1 }) { s.append(String(localized: "At the end of the series the chance of \(path.name) is \(Format.percent(chance)).")) }
        return s + [single].compactMap { $0 }
    }

    /// Against the same model with one regime.
    private var single: String? {
        figure(.plainAICc).map { plain in
            plain - fit.aicc > 2 ? String(localized: "With a single regime the AICc would be \(Format.number(plain - fit.aicc)) higher, so the regimes describe the series better.")
                : String(localized: "A model with a single regime has an AICc that is as good or better (\(Format.number(plain)) against \(Format.number(fit.aicc))). The regimes may not be needed.")
        }
    }

    private var threshold: [String] {
        guard case .threshold = fit.model, let value = figure(.threshold), let low = figure(.thresholdLow), let high = figure(.thresholdHigh), let delay = figure(.delay), let share = figure(.lowerShare) else { return [] }
        let when = delay == 1 ? String(localized: "one step before") : String(localized: "\(Int(delay)) steps before")
        return [String(localized: "Regime 1 applies if the value \(when) was at most \(Format.number(value)) (95% interval from \(Format.number(low)) to \(Format.number(high))), which is \(Format.percent(share)) of the time. Above it regime 2 applies.")]
    }

    private var counts: [String] {
        guard case .counts(let form) = fit.model, let variation = figure(.dispersion) else { return [] }
        return !form.isNegativeBinomial && variation > 1.2 ? [String(localized: "The counts vary \(Format.number(variation)) times as much as the Poisson distribution allows, so the standard errors and intervals are too small. Use the negative binomial distribution.")] : []
    }

    private var isSimulated: Bool {
        switch fit.model {
        case .regimes, .threshold, .counts: true
        default: false
        }
    }

    /// Where the parts of the series stand at its end, and which of them change.
    private var structure: [String] {
        guard case .structural(let form) = fit.model else { return [] }
        var s: [String] = []
        if let slope = fit.estimates.first(where: { $0.part == .finish && $0.name == "Slope" }), let low = slope.lower, let high = slope.upper {
            let limits = String(localized: "95% interval from \(Format.number(low)) to \(Format.number(high))")
            s.append(low > 0 ? String(localized: "At the end of the series the level rises by \(Format.number(slope.value)) in each step (\(limits)).")
                     : high < 0 ? String(localized: "At the end of the series the level falls by \(Format.number(-slope.value)) in each step (\(limits)).") : String(localized: "At the end of the series it is not clear whether the level rises or falls: the slope is \(Format.number(slope.value)) in each step (\(limits))."))
        }
        if form.changesCoefficients {
            for path in fit.paths where path.kind == .coefficient {
                guard let first = path.values.first ?? nil, let last = path.values.last ?? nil else { continue }
                s.append(String(localized: "The coefficient of \(path.name) goes from \(Format.number(first)) at the start to \(Format.number(last)) at the end."))
            }
        }
        let still = fit.estimates.filter { $0.part == .deviation && $0.value == 0 && $0.name != "Irregular part" }.map(\.name)
        if !still.isEmpty { s.append(String(localized: "The step size of these parts is estimated as zero, so they do not change over time: \(still.formatted(.list(type: .and, width: .narrow))).")) }
        return s
    }

    private var hasLongRun: Bool { fit.estimates.contains { $0.part == .longRun } }

    /// What the long-run relation means.
    private var longRun: [String] {
        var s: [String] = []
        let name = fit.data.name
        for e in fit.estimates where e.part == .longRun && fit.data.predictorNames.contains(e.name) {
            // The error correction model has no standard errors here.
            if let p = e.pValue, p >= 0.05 { continue }
            s.append(e.value > 0 ? String(localized: "In the long run \(name) rises by \(Format.number(e.value)) if \(e.name) rises by 1 and stays there.")
                     : String(localized: "In the long run \(name) falls by \(Format.number(-e.value)) if \(e.name) rises by 1 and stays there."))
        }
        if let pull = fit.estimates.first(where: { $0.part == .adjustment }), let upper = pull.upper, upper < 0 {
            s.append(pull.value > -0.95 ? String(localized: "About \(Format.percent(-pull.value)) of a gap to the long-run relation closes in each step.") : String(localized: "A gap to the long-run relation closes almost completely within one step."))
        }
        return s
    }

    private func sentence(_ check: SeriesCheck) -> String? {
        let name = fit.data.name
        switch check.kind {
        case .relatedErrors:
            guard let p = check.pValue else { return nil }
            if fit.model.isExplanation {
                return p < 0.05 ? String(localized: "The errors depend on earlier ones (Breusch–Godfrey p \(Self.p(p))). The standard errors allow for that.")
                    : String(localized: "There is no clear sign that the errors depend on earlier ones (Breusch–Godfrey p \(Self.p(p))).")
            }
            return p < 0.05 ? nil : String(localized: "There is no clear sign of structure left in the residuals (Breusch–Godfrey p \(Self.p(p))).")
        case .bounds:
            guard let l = check.limits.first(where: { $0.level == 0.05 }) else { return nil }
            return check.statistic > l.integrated ? String(localized: "\(name) and its predictors keep together in the long run (bounds test, F = \(Format.number(check.statistic)), above the 5% limits).")
                : check.statistic < l.stationary ? String(localized: "There is no clear sign of a long-run relation (bounds test, F = \(Format.number(check.statistic)), below the 5% limits). Do not rely on the long-run effects.")
                : String(localized: "The bounds test is undecided about a long-run relation (F = \(Format.number(check.statistic)), between the 5% limits).")
        case .cointegration:
            guard let p = check.pValue else { return nil }
            return p < 0.05 ? String(localized: "\(name) and its predictors keep together in the long run (Engle–Granger p \(Self.p(p))).")
                : String(localized: "There is no clear sign of a long-run relation (Engle–Granger p \(Self.p(p))). This model may not suit these series.")
        case .relatedErrorsOfAll:
            guard let p = check.pValue, p >= 0.05 else { return nil }
            return String(localized: "There is no clear sign of structure left in the residuals of the series (portmanteau test p \(Self.p(p))).")
        case .linearity:
            guard let p = check.pValue else { return nil }
            return p < 0.05 ? String(localized: "One equation for the whole series is not enough (Hansen’s test p \(Self.p(p))).")
                : String(localized: "There is no clear sign that the series needs a threshold (Hansen’s test p \(Self.p(p))). An ordinary AR model may do as well.")
        case .unevenErrors:
            guard let p = check.pValue else { return nil }
            return p < 0.05 ? String(localized: "The size of the errors still depends on that of the errors before (ARCH test p \(Self.p(p))). Try another model of the variance.")
                : String(localized: "There is no clear sign that the size of the errors still follows a pattern (ARCH test p \(Self.p(p))).")
        }
    }

    private static func p(_ p: Double) -> String { p < 0.001 ? "< 0.001" : "= \(Format.p(p))" }

    var warnings: [String] { fit.warnings.map(Self.text) }

    static func text(_ warning: SeriesFit.Warning) -> String {
        switch warning {
        case .movingAverageAtLimit: String(localized: "A moving average coefficient is at its limit. One difference too many is a common reason: try a smaller d or D.")
        case .autoregressionNearLimit: String(localized: "The autoregressive part is close to a random walk. Consider one more difference.")
        case .relatedErrors: String(localized: "The residuals still depend on each other (p < 0.05). The intervals may be too narrow. Try another model or more lags.")
        case .predictorsHeld(let steps): String(localized: "For \(steps) forecasts the data hold no values of the predictors. Their last values were used. To use other values, add rows after the end with the predictors only.")
        case .volatilityNeverSettles: String(localized: "In this model a shock to the variance never fades, so there is no long-run volatility. A jump in the level of the swings is a common reason. Forecasts far ahead are not reliable.")
        case .systemWanders: String(localized: "The model does not return to fixed levels: its largest inverse root is 1 or more. The series wander. Use the vector error correction model instead.")
        case .systemStaysAroundLevels: String(localized: "The trace test rejects every number of relations, which means that the series vary around fixed levels. A vector autoregression suits them better.")
        case .countsNeverSettle: String(localized: "The effects of earlier counts and means add up to 1 or more, so the counts do not return to a fixed mean. Forecasts far ahead are not reliable.")
        case .fewValues: String(localized: "There are fewer than 30 values, so the estimates are uncertain.")
        }
    }

    var tables: [ExportTable] { shownTables + (fit.forecasts.isEmpty ? [] : [forecasts]) + (fit.system.map(longTables) ?? []) + [values] }

    /// Without the long lists of forecasts and values.
    var shownTables: [ExportTable] { ([model] as [ExportTable?] + (fit.system.map(tables) ?? []) + [SeriesEstimate.Part.share, .effect, .longRun, .adjustment, .regression, .finish, .deviation, .shortRun, .spread, .transition, .dispersion, .variance, .arma, .smoothing, .start].flatMap(estimates) + [bounds, accuracy, candidates]).compactMap { $0 } }

    private typealias V = ExportTable.Value
    private static func optional(_ x: Double?) -> V { x.map(V.number) ?? .text("") }

    private var model: ExportTable {
        let d = fit.data, variables = fit.system?.names.formatted(.list(type: .and)) ?? d.name
        var rows: [[V]] = [[.text(String(localized: "Model")), .text(fit.name)], [.text(String(localized: "Variable")), .text(d.usesLogarithm ? String(localized: "logarithm of \(variables)") : variables)],
                           [.text(String(localized: "Values")), .text(String(localized: "\(d.count), from \(d.labels[0]) to \(d.labels[d.count - 1])"))]]
        func add(_ name: String, _ x: Double) { rows.append([.text(name), .number(x)]) }
        add(String(localized: "Values in the likelihood"), Double(fit.observations))
        add(String(localized: "Parameters, with the variance"), Double(fit.parameterCount))
        if intervention?.errors == .related {
            // It cannot compare models with different variables, so there is no AIC.
            add(String(localized: "Restricted log-likelihood"), fit.logLikelihood)
        } else {
            add(String(localized: "Log-likelihood"), fit.logLikelihood)
            add("AIC", fit.aic); add("AICc", fit.aicc); add("BIC", fit.bic)
        }
        if let name = d.comparisonName { rows.append([.text(String(localized: "Comparison series")), .text(name)]) }
        add(String(localized: "Variance of the errors"), fit.variance)
        if let r = fit.rSquared { add(String(localized: "R²"), r) }
        for f in fit.figures { add(Self.title(f.kind), f.value) }
        for check in fit.checks {
            if case .relatedErrorsOfAll(let lags, let df) = check.kind {
                add(String(localized: "Portmanteau Q, \(lags) lags, \(df) df"), check.statistic)
                if let p = check.pValue { rows.append([.text(String(localized: "p-value")), .text(Format.p(p))]) }
                continue
            }
            if case .linearity(let replicates) = check.kind {
                add(String(localized: "Hansen’s test for a threshold, F"), check.statistic)
                if let p = check.pValue { rows.append([.text(String(localized: "p-value, from \(replicates.formatted()) simulated series")), .text(Format.p(p))]) }
                continue
            }
            let (title, lags) = switch check.kind {
            case .relatedErrors(let lags): (String(localized: "Breusch–Godfrey χ²"), lags)
            case .cointegration(let lags): (String(localized: "Engle–Granger τ"), lags)
            case .unevenErrors(let lags): (String(localized: "ARCH test χ²"), lags)
            case .bounds, .relatedErrorsOfAll, .linearity: ("", 0)
            }
            guard check.kind != .bounds else { continue }
            add(String(localized: "\(title), \(lags) lags"), check.statistic)
            if let p = check.pValue { rows.append([.text(String(localized: "p-value")), .text(Format.p(p))]) }
        }
        if let box = fit.ljungBox {
            add(String(localized: "Ljung–Box Q, \(box.lags) lags, \(box.df) df"), box.statistic)
            rows.append([.text(String(localized: "Ljung–Box p-value")), .text(Format.p(box.pValue))])
        }
        var notes: [String] = []
        if d.filled > 0 { notes.append(String(localized: "\(d.filled) missing values were filled in along a straight line.")) }
        if d.leftOut > 0 { notes.append(String(localized: "\(d.leftOut) rows at the start or end without a value were left out.")) }
        if d.usesLogarithm, !fit.forecasts.isEmpty { notes.append(String(localized: "Forecasts are turned back from logarithms. They are medians, not means.")) }
        return ExportTable(title: String(localized: "Model"), headers: [String(localized: "Item"), String(localized: "Value")], rows: rows, notes: notes)
    }

    /// One table for each equation or regime.
    private func estimates(_ part: SeriesEstimate.Part) -> [ExportTable?] {
        var groups: [String?] = []
        for e in fit.estimates where e.part == part && !groups.contains(e.group) { groups.append(e.group) }
        return groups.map { estimates(part, $0) }
    }

    private func estimates(_ part: SeriesEstimate.Part, _ group: String?) -> ExportTable? {
        let list = fit.estimates.filter { $0.part == part && $0.group == group }
        let kind = switch part {
        case .regression: String(localized: "Regression")
        case .effect: fit.data.usesLogarithm ? String(localized: "Effect on the logarithm") : String(localized: "Effect, in the unit of the series")
        case .share: fit.data.comparison == nil ? String(localized: "Effect in per cent of what was expected") : String(localized: "Effect in per cent, against the comparison series")
        case .arma: intervention == nil ? String(localized: "ARMA coefficients") : String(localized: "How errors depend on the one before")
        case .smoothing: String(localized: "Smoothing parameters")
        case .start: String(localized: "First state")
        case .longRun: String(localized: "Long-run relation")
        case .adjustment: String(localized: "Return to the long-run relation")
        case .shortRun: String(localized: "Short-run effects")
        case .variance: String(localized: "Equation of the variance")
        case .finish: String(localized: "At the end of the series")
        case .spread: String(localized: "Standard deviation of the errors")
        case .transition: String(localized: "Chances from one step to the next")
        case .dispersion: String(localized: "Extra variation")
        case .deviation: String(localized: "Step sizes (standard deviations)")
        }
        let title = group.map { "\(kind): \($0)" } ?? kind, usesT = part != .longRun || group == nil
        let name = String(localized: "Parameter"), estimate = String(localized: "Estimate")
        guard list.contains(where: { $0.standardError != nil }) else {
            return ExportTable(title: title, headers: [name, estimate], rows: list.map { [.text($0.name), .number($0.value)] },
                               notes: part == .smoothing ? [String(localized: "Near 0 a part hardly changes over time, and near 1 it follows the latest value.")]
                                   : part == .longRun ? [String(localized: "For series that wander, least squares gives good estimates here but no valid standard errors, so none are shown.")] : [])
        }
        // Where no value stands out as "no effect" there is no test.
        guard list.contains(where: { $0.statistic != nil }) else {
            return ExportTable(title: title, headers: [name, estimate, String(localized: "Std. error"), String(localized: "95% low"), String(localized: "95% high")],
                               rows: list.map { [.text($0.name), .number($0.value), Self.optional($0.standardError), Self.optional($0.lower), Self.optional($0.upper)] },
                               notes: part == .share ? [String(localized: "The test of the effect is in the next table.")] : part == .deviation ? [String(localized: "How far each part moves in one step. Zero means that it stays as it is.")]
                                   : part == .dispersion ? [String(localized: "The variance is the mean plus the squared mean divided by φ. A large φ is close to Poisson.")] : [])
        }
        // Where each estimate has its own degrees of freedom, they get a column.
        if list.contains(where: { $0.degreesOfFreedom != nil }) {
            return ExportTable(title: title, headers: [name, estimate, String(localized: "Std. error"), "t", "df", String(localized: "p-value"), String(localized: "95% low"), String(localized: "95% high")],
                               rows: list.map { [.text($0.name), .number($0.value), Self.optional($0.standardError), Self.optional($0.statistic), Self.optional($0.degreesOfFreedom), Self.optional($0.pValue), Self.optional($0.lower), Self.optional($0.upper)] },
                               notes: part == .regression ? [String(localized: "Trends are per step of time. The constant is the level one step before the series starts.")] : [])
        }
        return ExportTable(title: title, headers: [name, estimate, String(localized: "Std. error"), fit.degreesOfFreedom.flatMap { usesT ? "t, \($0) df" : nil } ?? "z", String(localized: "p-value"), String(localized: "95% low"), String(localized: "95% high")],
                           rows: list.map { [.text($0.name), .number($0.value), Self.optional($0.standardError), Self.optional($0.statistic), Self.optional($0.pValue), Self.optional($0.lower), Self.optional($0.upper)] },
                           notes: fit.paths.contains { $0.kind == .coefficient } && part == .regression ? [String(localized: "The coefficients change over time. These are their values at the end of the series.")] : [])
    }

    private static func title(_ kind: SeriesFigure.Kind) -> String {
        switch kind {
        case .persistence: String(localized: "Persistence of the variance")
        case .halfLife: String(localized: "Steps until half of a shock is gone")
        case .longRunDeviation: String(localized: "Standard deviation in the long run")
        case .largestRoot: String(localized: "Largest inverse root")
        case .threshold: String(localized: "Threshold")
        case .thresholdLow: String(localized: "Threshold, 95% low")
        case .thresholdHigh: String(localized: "Threshold, 95% high")
        case .delay: String(localized: "Delay")
        case .lowerShare: String(localized: "Share of the values in regime 1")
        case .plainAICc: String(localized: "AICc with a single regime")
        case .memory: String(localized: "Sum of the effects of earlier counts and means")
        case .dispersion: String(localized: "Variation of the errors, 1 if the distribution fits")
        }
    }

    static func title(_ path: SeriesPath) -> String {
        switch path.kind {
        case .volatility: String(localized: "Volatility")
        case .level: String(localized: "Level")
        case .slope: String(localized: "Slope")
        case .season: String(localized: "Season")
        case .coefficient: String(localized: "Coefficient of \(path.name)")
        case .probability: String(localized: "Chance of \(path.name)")
        case .expected: String(localized: "Expected without the change")
        case .effect: String(localized: "Effect over time")
        }
    }

    /// With two regimes the chance of one says it all. What was expected is part of the main plot.
    var shownPaths: [SeriesPath] { intervention != nil ? fit.paths.filter { $0.kind == .effect } : fit.paths.count == 2 && fit.paths[0].kind == .probability ? [fit.paths[1]] : fit.paths }

    private var bounds: ExportTable? {
        guard let check = fit.checks.first(where: { $0.kind == .bounds }) else { return nil }
        return ExportTable(title: String(localized: "Bounds test for a long-run relation"), headers: [String(localized: "Level"), "F", String(localized: "Lower limit"), String(localized: "Upper limit")],
                           rows: check.limits.map { [.text($0.level.formatted(.percent)), .number(check.statistic), .number($0.stationary), .number($0.integrated)] },
                           notes: [String(localized: "Above the upper limit there is a long-run relation. Below the lower limit there is no sign of one. Between them the test does not decide. The limits are for long series, and a little too low for short ones.")])
    }

    private var accuracy: ExportTable? {
        guard intervention == nil else { return nil }
        let rows = [(String(localized: "One step ahead, within the series"), fit.accuracy), (String(localized: "Values kept aside"), fit.holdoutAccuracy)]
            .compactMap { name, a in a.map { [V.text(name), .number($0.rootMeanSquare), .number($0.meanAbsolute), $0.meanAbsolutePercent.map { .text(Format.percent($0)) } ?? .text("–"), Self.optional($0.scaled)] } }
        guard !rows.isEmpty else { return nil }
        return ExportTable(title: String(localized: "Accuracy"), headers: [String(localized: "Forecasts"), "RMSE", "MAE", "MAPE", "MASE"], rows: rows,
                           notes: [fit.season > 1 ? String(localized: "MASE compares with repeating the value of \(fit.season) steps before. Below 1 is better than that.") : String(localized: "MASE compares with repeating the last value. Below 1 is better than that.")])
    }

    private var candidates: ExportTable? {
        guard !fit.candidates.isEmpty else { return nil }
        return ExportTable(title: String(localized: "Best models tried"), headers: [String(localized: "Model"), String(localized: "Parameters"), "AICc", String(localized: "Difference")],
                           rows: fit.candidates.map { [.text($0.name), .number(Double($0.parameters)), .number($0.aicc), .number($0.aicc - fit.candidates[0].aicc)] },
                           notes: [String(localized: "Models within about 2 of the best one describe the series almost as well.")])
    }

    var forecasts: ExportTable {
        let kept = fit.forecasts.contains { $0.observed != nil }
        // What is known about the time after the series beside the value itself.
        let paths = fit.paths.filter { $0.ahead.count == fit.forecasts.count }
        let headers = [fit.data.timeName ?? String(localized: "Time"), String(localized: "Forecast"), String(localized: "80% low"), String(localized: "80% high"), String(localized: "95% low"), String(localized: "95% high")]
        return ExportTable(title: String(localized: "Forecasts"), headers: headers + paths.map(Self.title) + (kept ? [String(localized: "Observed")] : []),
                           rows: fit.forecasts.map { f in [.text(f.label), .number(f.mean), .number(f.lower80), .number(f.upper80), .number(f.lower95), .number(f.upper95)] + paths.map { .number($0.ahead[f.id - 1]) } + (kept ? [Self.optional(f.observed)] : []) },
                           notes: (isSimulated ? [String(localized: "The intervals come from \(10_000.formatted()) simulated futures.")] : []) + [String(localized: "The intervals take the estimates as known, so they are a little too narrow for short series.")])
    }

    private var values: ExportTable {
        let d = fit.data
        return ExportTable(title: String(localized: "Fitted values"), headers: [d.timeName ?? String(localized: "Time"), d.name, String(localized: "Fitted"), String(localized: "Residual")] + fit.paths.map(Self.title),
                           rows: d.original.indices.map { i in [.text(d.labels[i]), .number(d.original[i]), Self.optional(fit.fitted[i]), Self.optional(fit.residuals[i])] + fit.paths.map { p in Self.optional(p.values[i]) } }, notes: isVolatility ? [String(localized: "The residuals are divided by the volatility.")] : [])
    }

    var residualCorrelations: [Double] {
        let e = fit.residuals.compactMap { $0 }
        return SeriesCorrelation.autocorrelations(e, lags: Self.lags(e.count, fit.season))
    }

    /// As many lags as are useful to see: two seasons, if the series is long enough for them.
    static func lags(_ count: Int, _ season: Int) -> Int { max(1, min(count / 3, max(season > 1 ? 2 * season : 0, Int(10 * log10(Double(max(2, count))))))) }
}
