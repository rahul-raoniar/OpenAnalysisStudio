#if os(Windows)
import Foundation
import OASData
import OASModels

/// What the Results screen shows of a time series model. It ends with the model.
struct SeriesView: Sendable {
    /// Only the last part of a long series, in which the forecasts can be seen.
    var isNear = true
    /// The series of a system in each of its three plots.
    var shock = 0, explained = 0, other = 1
}

/// The cards of a time series model on the Model screen, in the order of the Mac app's SeriesCards.swift.
@ScreenActor
struct SeriesForm {
    let draft: SeriesDraft, kind: SeriesKind, variables: [Variable], preview: Result<SeriesData, SeriesProblem>?

    private var data: SeriesData? { try? preview?.get() }
    private var numeric: [Variable] { variables.filter { $0.column.kind == .numeric && $0.id != draft.time } }
    private func name(_ i: Int?) -> String { variables.first { $0.id == i }?.column.name ?? "the outcome" }

    var sections: [FormSection] {
        [outcome, time] + (kind == .interrupted ? [intervention, comparison] : []) + (kind.takesPredictors ? [predictors] : []) + [settings] + (kind.forecasts ? [forecast] : [])
    }

    private var outcome: FormSection {
        guard !numeric.isEmpty else { return .init(title: "Outcome", fields: [.note("This sheet has no numeric variable. If one should be numeric, change its type on the Data Types screen.")]) }
        var section = FormSection(title: "Outcome", fields: [.variable("s.value", "Variable", none: "Choose…", numeric, draft.value)])
        if let data {
            section.plots = [SeriesPlots.forecast(data)]
            let n = data.values.count, r = SeriesCorrelation.autocorrelations(data.values, lags: SeriesReport.lags(n, data.suggestedSeason ?? 1))
            if !r.isEmpty { (section.moreTitle, section.more) = ("Autocorrelations of the series", [SeriesPlots.correlations(r, n), SeriesPlots.correlations(SeriesCorrelation.partial(r), n, "Partial autocorrelation")]) }
        }
        return section
    }

    private var time: FormSection {
        var fields: [FormField] = [.variable("s.time", "Date or order", none: "Order of the sheet", variables.filter { [.date, .numeric].contains($0.column.kind) && $0.id != draft.value }, draft.time)]
        if let t = draft.time, variables.indices.contains(t), variables[t].column.kind == .date {
            let chosen = switch draft.spacing { case .automatic: "automatic"; case .rows: "rows"; case .period(let p): caseName(p) }
            var found = ""
            if draft.spacing == .automatic, let period = data?.period { found = " (\(String(localized: period.title)))" }
            fields.append(.choice("s.spacing", "One value per", chosen, [("automatic", "Found from the dates" + found), ("rows", "Row")] + TimePeriod.allCases.map { (caseName($0), String(localized: $0.title)) }))
            if case .period = draft.spacing { fields.append(.choice("s.measure", "Rows put together by", caseName(draft.measure), [("mean", "Mean"), ("sum", "Sum"), ("count", "Count of rows")])) }
        }
        fields += [.toggle("s.fillsGaps", "Fill gaps from missing values along a straight line", draft.fillsGaps),
                   .toggle("s.usesLogarithm", "Use the logarithm", draft.usesLogarithm, help: "For a series whose ups and downs grow with its level. All values must be above 0. Forecasts are turned back.")]
        if case .failure(let problem) = preview { fields.append(.warning("\(problem.message)")) }
        return .init(title: "Time", fields: fields)
    }

    private var intervention: FormSection {
        guard let data, data.count > 4 else { return .init(title: "What was introduced, and when", fields: [.note("Choose the outcome and the time first.")]) }
        // At least two values are needed on both sides.
        let places = (2..<(data.count - 1)).map { (label: data.labels[$0], place: data.places[$0]) }
        return .init(title: "What was introduced, and when", fields: [
            .start("s.start", draft.start.flatMap { data.places.contains($0) ? $0 : nil }, places),
            .choice("s.change", "What may change", caseName(draft.change), [("levelAndSlope", "The level and the trend"), ("level", "Only the level, at once"), ("slope", "Only the trend, little by little")]),
            .stepper("s.transition", "Times while it was being introduced: \(draft.transition)", draft.transition, 0...12),
            .note("Decide what may change before you look at the results. Times while it was being introduced count neither as before nor as after."),
        ])
    }

    private var comparison: FormSection {
        .init(title: "Comparison series (optional)", fields: [
            .note("A similar series without the change, such as another region. What both have in common is then not counted as an effect. It must have the same unit and the same times."),
            .variable("s.comparison", "Series without the change", none: "None", numeric.filter { $0.id != draft.value }, draft.comparison),
        ])
    }

    private var predictors: FormSection {
        let suitable = numeric.filter { $0.id != draft.value && (kind != .interrupted || $0.id != draft.comparison) }
        var fields: [FormField] = suitable.isEmpty ? [.note("There is no other numeric variable.")] : suitable.flatMap { FormField.predictor($0, isOn: draft.predictors.contains($0.id), reference: nil, "s.x") }
        if variables.contains(where: { [.binary, .categorical].contains($0.column.kind) }) {
            fields.append(.note("Time series models take numeric variables only. To use a category, add a column with 1 where it applies and 0 elsewhere."))
        }
        if kind.isSystem {
            if !draft.predictors.isEmpty {
                let order = ([draft.value].compactMap { $0 } + draft.predictors).map(name).formatted(.list(type: .and, width: .narrow))
                fields.append(.note("Order: \(order). In the study of shocks a series reacts at once only to those before it. To change the order, clear the series and choose them again."))
            }
        } else if kind.forecasts, !draft.predictors.isEmpty {
            fields.append(.note("Forecasts need later values of these variables. Put them in rows after the end, with the outcome left empty. Without them, the last known values are used."))
        }
        return .init(title: kind.isSystem ? "Other series" : kind.needsPredictors ? "Explanatory variables" : "Explanatory variables (optional)", fields: fields)
    }

    // MARK: Settings

    private func number(_ id: String, _ title: String, _ value: Int, _ range: ClosedRange<Int>) -> FormField { .stepper(id, "\(title): \(value)", value, range) }

    private var settings: FormSection {
        var fields: [FormField] = [.note(kind.use)]
        if [.arima, .smoothing, .volatility].contains(kind) { fields.append(.choice("s.findsForm", "Settings", "\(draft.findsForm)", [("true", "Find the best"), ("false", "Set them myself")])) }
        let own: [FormField] = switch kind {
        case .arima: draft.findsForm ? [] : arima
        case .smoothing: draft.findsForm ? [] : smoothing
        case .structural: structure
        case .relatedErrors: [number("s.errorP", "Autoregressive order of the errors, p", draft.errorP, 0...8), number("s.errorQ", "Moving average order of the errors, q", draft.errorQ, 0...8)]
        case .neweyWest, .ardl, .errorCorrection, .vector: lags
        case .vectorCorrection:
            lags + [.toggle("s.findsRank", "Find the number of long-run relations with the Johansen test", draft.findsRank)]
                + (draft.findsRank ? [] : [number("s.rank", "Number of relations", min(draft.rank, max(1, draft.predictors.count)), 0...max(1, draft.predictors.count))])
        case .volatility: volatility
        case .regimes: regimes
        case .threshold:
            [number("s.threshold.lags", "Earlier values", draft.threshold.lags, 1...12), .toggle("s.findsDelay", "Find how many steps back the value is that decides", draft.findsDelay)]
                + (draft.findsDelay ? [] : [number("s.threshold.delay", "Steps back", draft.threshold.delay ?? 1, 1...12)])
        case .counts: counts
        case .interrupted: interrupted
        case .best: []
        }
        fields += own
        if draft.usesSeason {
            var season = FormField.number("s.season", "Length of the season", draft.season.map(Double.init), prompt: draft.season(data).map { "\($0)" } ?? "Required")
            season.note = draft.seasonIsOptional ? "12 for months, 4 for quarters, 7 for days. 1 means no season." : "12 for months, 4 for quarters, 7 for days."
            fields.append(season)
        }
        return .init(title: "Model settings", fields: fields + [.button("guide", "Guide")])
    }

    private var arima: [FormField] {
        var f = [number("s.p", "Autoregressive order, p", draft.p, 0...8), number("s.d", "Differences, d", draft.d, 0...2), number("s.q", "Moving average order, q", draft.q, 0...8),
                 FormField.toggle("s.hasSeasonalPart", "Add a seasonal part", draft.hasSeasonalPart)]
        if draft.hasSeasonalPart {
            f += [number("s.seasonalP", "Seasonal autoregressive, P", draft.seasonalP, 0...2), number("s.seasonalD", "Seasonal differences, D", draft.seasonalD, 0...1), number("s.seasonalQ", "Seasonal moving average, Q", draft.seasonalQ, 0...2)]
        }
        if draft.differences < 2 { f.append(.toggle("s.hasConstant", draft.differences == 0 ? "Estimate the mean" : "Estimate a steady drift", draft.hasConstant)) }
        return f
    }

    private var smoothing: [FormField] {
        [.choice("s.trend", "Trend", caseName(draft.trend), [("none", "None"), ("additive", "Straight (Holt)"), ("damped", "Fades out")]),
         .choice("s.seasonal", "Season", caseName(draft.seasonal), [("none", "None"), ("additive", "Added: always the same size (Holt–Winters)"), ("multiplicative", "Multiplied: grows with the level (Holt–Winters)")])]
            + (draft.seasonal != .multiplicative ? [.toggle("s.hasRelativeErrors", "Let the errors grow with the level", draft.hasRelativeErrors)] : [])
    }

    private var structure: [FormField] {
        [.choice("s.structure.trend", "Level and slope", caseName(draft.structure.trend), [("level", "A level that wanders, without a slope"), ("slope", "A level and a slope that both change"), ("smooth", "A smooth curve: only the slope changes")])]
            + (draft.predictors.isEmpty ? [] : [.toggle("s.structure.changes", "Let the coefficients change over time", draft.structure.changesCoefficients)])
    }

    private var volatility: [FormField] {
        let v = draft.volatility
        return (draft.findsForm ? [] : [
            .choice("s.volatility.kind", "Model of the variance", caseName(v.kind), [("garch", "ARCH and GARCH: falls and rises count the same"), ("gjr", "GJR-GARCH: falls can count for more"), ("egarch", "EGARCH: falls and rises differ, on a log scale")]),
            number("s.volatility.errors", "Earlier errors", v.errors, 1...4), number("s.volatility.variances", "Earlier variances (0 for ARCH)", v.variances, 0...4),
            .toggle("s.volatility.heavy", "Allow for rare large errors (Student’s t)", v.hasHeavyTails),
        ]) + [number("s.volatility.lags", "Earlier values in the mean", v.lags, 0...4)]
    }

    private var regimes: [FormField] {
        let r = draft.regimes
        return [number("s.regimes.regimes", "Regimes", r.regimes, 2...3), number("s.regimes.lags", "Earlier values", r.lags, 0...4), .toggle("s.regimes.variance", "The spread of the errors differs between the regimes", r.switchesVariance)]
            + (r.lags > 0 || !draft.predictors.isEmpty ? [.toggle("s.regimes.coefficients", "The coefficients differ between the regimes", r.switchesCoefficients)] : [])
    }

    private var counts: [FormField] {
        let c = draft.counts
        return [.choice("s.counts.negative", "Distribution", "\(c.isNegativeBinomial)", [("true", "Negative binomial: varies more than Poisson"), ("false", "Poisson: the variance equals the mean")]),
                .choice("s.counts.log", "Effects", "\(c.isLog)", [("true", "Multiply the mean (log-linear)"), ("false", "Add to the mean (linear)")]),
                number("s.counts.counts", "Earlier counts", c.counts, 1...8), number("s.counts.means", "Earlier means", c.means, 0...4)]
    }

    private var interrupted: [FormField] {
        let errors = draft.errors(data)
        return [.choice("s.errors", "Related errors", caseName(errors), [("related", "Each depends on the one before (advised)"), ("neweyWest", "Newey–West errors: for long series"), ("independent", "Independent: for 12 values or fewer")])]
            + (errors == .neweyWest ? lags : []) + (draft.errorNote(data).map { [.note($0)] } ?? [])
    }

    /// How many steps back the model looks.
    private var lags: [FormField] {
        let isErrors = kind == .neweyWest || kind == .interrupted
        let ask = FormField.toggle("s.findsLags", isErrors ? "Use the usual number of lags for this length" : "Find the best number of lags", draft.findsLags)
        if draft.findsLags { return [ask] + (kind == .ardl ? [number("s.mostLags", "Most lags to try", draft.mostLags, 1...12)] : []) }
        switch kind {
        case .ardl: return [ask, number("s.lags", "Lags of \(name(draft.value))", max(1, draft.lags), 1...12)] + draft.predictors.map { number("s.lag.\($0)", "Lags of \(name($0))", draft.predictorLags[$0] ?? 1, 0...12) }
        case .vector: return [ask, number("s.lags", "Number of lags", max(1, draft.lags), 1...12)]
        default: return [ask, number("s.lags", kind == .vectorCorrection ? "Lags of the changes" : "Number of lags", draft.lags, 0...(isErrors ? 60 : 12))]
        }
    }

    private var forecast: FormSection {
        let most = max(1, (data?.count ?? 2) / 2), kept = draft.keptAside(data)
        var fields = [number("s.horizon", "Steps ahead", draft.horizon, 1...120)]
        if kind != .best { fields.append(.toggle("s.keeps", "Keep the last values aside to check the forecasts", draft.holdout > 0)) }
        if kept > 0 {
            fields += [number("s.holdout", "Last values kept aside", kept, 1...most),
                       .note("The model is fitted without these values, and its forecasts are compared with them. **Forecast Ahead** in the results then uses all values.")]
        }
        return .init(title: "Forecast", fields: fields)
    }
}

extension SeriesDraft {
    /// A choice on the Model screen, without the "s." of its name.
    mutating func set(_ field: String, _ value: String, _ variables: [Variable], _ data: SeriesData?) {
        let parts = field.split(separator: ".").map(String.init), isOn = value == "true", number = Double(value).flatMap { abs($0) < 1e6 ? Int($0) : nil }
        func whole(_ path: WritableKeyPath<SeriesDraft, Int>) { if let number { self[keyPath: path] = number } }
        switch field {
        case "value": self.value = number; makeSuitable(variables)
        case "time": setTime(number, variables)
        case "comparison": comparison = number; makeSuitable(variables)
        case "spacing": spacing = value == "automatic" ? .automatic : value == "rows" ? .rows : named(value).map { .period($0) } ?? spacing
        case "measure": measure = [.mean, .sum, .count].first { caseName($0) == value } ?? measure
        case "fillsGaps": fillsGaps = isOn
        case "usesLogarithm": usesLogarithm = isOn
        case "start": start = Double(value)
        case "change": change = named(value) ?? change
        case "transition": whole(\.transition)
        case "findsForm": findsForm = isOn
        case "p": whole(\.p)
        case "d": whole(\.d)
        case "q": whole(\.q)
        case "hasSeasonalPart": hasSeasonalPart = isOn
        case "seasonalP": whole(\.seasonalP)
        case "seasonalD": whole(\.seasonalD)
        case "seasonalQ": whole(\.seasonalQ)
        case "hasConstant": hasConstant = isOn
        case "trend": trend = named(value) ?? trend
        case "seasonal": seasonal = named(value) ?? seasonal
        case "hasRelativeErrors": hasRelativeErrors = isOn
        case "structure.trend": structure.trend = named(value) ?? structure.trend
        case "structure.changes": structure.changesCoefficients = isOn
        case "errorP": whole(\.errorP)
        case "errorQ": whole(\.errorQ)
        case "findsLags": findsLags = isOn
        case "mostLags": whole(\.mostLags)
        case "lags": whole(\.lags)
        case "findsRank": findsRank = isOn
        case "rank": whole(\.rank)
        case "volatility.kind": volatility.kind = named(value) ?? volatility.kind
        case "volatility.errors": whole(\.volatility.errors)
        case "volatility.variances": whole(\.volatility.variances)
        case "volatility.heavy": volatility.hasHeavyTails = isOn
        case "volatility.lags": whole(\.volatility.lags)
        case "regimes.regimes": whole(\.regimes.regimes)
        case "regimes.lags": whole(\.regimes.lags)
        case "regimes.variance": regimes.switchesVariance = isOn
        case "regimes.coefficients": regimes.switchesCoefficients = isOn
        case "threshold.lags": whole(\.threshold.lags)
        case "findsDelay": findsDelay = isOn
        case "threshold.delay": threshold.delay = number ?? threshold.delay
        case "counts.negative": counts.isNegativeBinomial = isOn
        case "counts.log": counts.isLog = isOn
        case "counts.counts": whole(\.counts.counts)
        case "counts.means": whole(\.counts.means)
        case "errors": chosenErrors = named(value)
        case "season": season = number.map { max(1, $0) }
        case "horizon": if let number { horizon = min(max(1, number), 120) }
        case "keeps": holdout = isOn ? suggestedHoldout(data) : 0
        case "holdout": if let number { holdout = max(1, number) }
        default:
            guard parts.count == 2, let id = Int(parts[1]), variables.contains(where: { $0.id == id }) else { return }
            if parts[0] == "lag", let number { predictorLags[id] = number }
            if parts[0] == "x", predictors.contains(id) != isOn { if isOn { predictors.append(id) } else { predictors.removeAll { $0 == id } } }
        }
    }
}

// MARK: Results

extension CardView {
    init(_ table: ExportTable) { self.init("\(table.title)", [PartView(kind: .table, table: TableView("", table.shown))] + table.notes.map { .note("\($0)") }) }
}

/// A time series model on the Results screen, in the order of the Mac app's SeriesResults.swift.
struct SeriesCards {
    let report: SeriesReport

    var header: [PartView] {
        let fit = report.fit, data = fit.data
        return [fit.system.map { .large("Series: \($0.names.formatted(.list(type: .and)))") } ?? .large("Outcome: \(data.name)"),
                .info("\(data.count.formatted()) values, from \(data.labels[0]) to \(data.labels[data.count - 1]).")]
    }

    /// A model that was checked on the last values does not use them, and says nothing about the time after them.
    func ahead(isFitting: Bool, _ problem: PartView?) -> [CardView] {
        guard report.fit.holdoutAccuracy != nil else { return [] }
        return [CardView("Forecast what comes next", isFitting ? [.text("Fitting the model…")] : [
            .text("Fits the same model to all values and forecasts \(report.fit.specification.horizon) steps after the last one."), .button("ahead", "Forecast Ahead"), problem,
        ])]
    }

    func cards(_ view: SeriesView) -> [CardView] {
        let fit = report.fit, data = fit.data
        var main = SeriesPlots.main(report, isNear: view.isNear)
        if fit.forecasts.isEmpty {
            if fit.model.isInterrupted { main.notes = ["The vertical line is the first time with the change. Orange: what was expected without it\(data.comparison == nil ? ", with its 95% interval" : "")."] }
        } else { main.notes = ["The darker band is the 80% interval and the lighter one the 95% interval."] }
        var cards = [CardView(main, above: fit.forecasts.isEmpty ? [] : [.form([.toggle("series.isNear", "Show only the last part of the series", view.isNear)])])]
        cards += report.shownPaths.map { CardView(SeriesPlots.path(fit, $0, isNear: view.isNear)) }
        if let system = fit.system { cards += self.system(system, view) }
        cards.append(CardView("In plain words", report.sentences.map { .text("\($0)") } + report.warnings.map { .warning("\($0)") }))
        if !fit.forecasts.isEmpty { cards.append(CardView(report.forecasts)) }
        return cards + report.shownTables.map { CardView($0) } + [CardView(SeriesPlots.residuals(fit)), CardView(SeriesPlots.residualCorrelations(report))]
    }

    private func system(_ system: SeriesSystem, _ view: SeriesView) -> [CardView] {
        func picker(_ id: String, _ title: String, _ value: Int, _ range: Range<Int>) -> [PartView] { [.form([.choice(id, title, "\(value)", range.map { ("\($0)", system.names[$0]) })])] }
        let count = system.names.count
        var cards = [CardView(SeriesPlots.responses(system, view.shock), above: picker("series.shock", "Shock to", view.shock, 0..<count)),
                     CardView(SeriesPlots.shares(system, view.explained), above: picker("series.explained", "Forecast of", view.explained, 0..<count))]
        if let first = system.forecasts.first, !first.isEmpty { cards.append(CardView(SeriesPlots.other(report.fit, system, view.other), above: count > 2 ? picker("series.other", "Series", view.other, 1..<count) : [])) }
        return cards
    }

    /// The plots of a report.
    var plots: [(ResultPlot, height: Double)] {
        let fit = report.fit, usual = Double(Report.plotSize.height)
        var all = [(SeriesPlots.main(report, isNear: false), height: usual)] + report.shownPaths.map { (SeriesPlots.path(fit, $0, isNear: false), height: usual) }
        all += [(SeriesPlots.residuals(fit), height: usual), (SeriesPlots.residualCorrelations(report), height: usual)]
        if let system = fit.system {
            all += system.names.indices.map { i in
                let p = SeriesPlots.responses(system, i)
                return (ResultPlot("Responses to a shock to \(system.names[i])", p.plot), height: min(560, max(usual, p.plot.height * 0.8)))
            }
            all += system.names.indices.dropFirst().filter { !system.forecasts[$0 - 1].isEmpty }.map { (ResultPlot("Forecast of \(system.names[$0])", SeriesPlots.other(fit, system, $0).plot), height: usual) }
        }
        return all
    }
}

extension SeriesComparison {
    var header: [PartView] {
        guard let fit = reports.first?.fit else { return [] }
        return [.large("Outcome: \(fit.data.name)"), .info("The models were fitted to \(fit.data.count) values, without the last \(fit.forecasts.count).")]
    }

    var cards: [CardView] {
        [CardView("Ranking", SeriesRanks(reports.map { ($0.name, $0) }).parts(canOpen: true) + [.text("Open a model and click **Forecast Ahead** to fit it to all values and forecast what comes next.")])]
            + entries.compactMap { e in
                guard case .failure(let problem) = e.outcome else { return nil }
                return CardView("Not ranked", [.heading(e.kind.title), .text("\(problem.message)")])
            }
    }
}

extension SeriesRanks {
    func parts(canOpen: Bool) -> [PartView] {
        [.table("Rank", Self.headers.dropFirst().map { "\($0)" }, lines.enumerated().map { place, l in
            .init(name: "\(place + 1)", values: [l.name + (place == 0 && lines.count > 1 ? " (best)" : "")] + Self.values(l.accuracy), isStrong: place == 0)
        }, opens: canOpen ? lines.map { "\($0.report.id)" } : []), .note(note)]
    }
}
#endif
