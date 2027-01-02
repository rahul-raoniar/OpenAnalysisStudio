#if os(Windows)
import Foundation
import OASData
import OASModels

/// What the Results screen shows of a model: the section, and the choices inside it. They end with the model.
struct ResultChoices: Sendable {
    enum Stability: Sendable { case notAsked, running(StopSignal), done(StabilityCheck), failed(String) }
    var section = ResultSection.coefficients
    var stability = Stability.notAsked
    var effects = MarginalEffectDesign()
    /// The variable of the predicted probabilities.
    var along: Int?
    var values: [Int: FittedModel.Value] = [:]
}

/// The choices on the Model screen, the fit that goes on, and its results. The same steps as in the Mac app's AppModel.
@ScreenActor
final class ModelDesk {
    var draft = ModelDraft(), series = SeriesDraft()
    /// Choices that are not part of the model: a pair before it is added, and the answer about related rows.
    var pair: (first: Variable.ID?, second: Variable.ID?) = (nil, nil), hasGroups: Bool?

    private(set) var fitted: [FittedEntry] = []
    /// Those that are put side by side.
    private(set) var ticked: Set<FittedEntry.ID> = []
    static let mostSideBySide = 5
    private var fittedCount = 0
    private(set) var result: ModelResult?, comparison: ComparisonResult?
    private(set) var report: SeriesReport?, seriesComparison: SeriesComparison?
    var criterion = ModelComparison.Criterion.aic
    var choices = ResultChoices(), seriesView = SeriesView()
    /// Counts the results that were put on screen, so that the window knows when to show them.
    private(set) var presented = 0

    private(set) var isFitting = false, error: String?
    private(set) var since = Date.now, progress = FitProgress(), position: FittingProgress?
    /// What is said during the fit of a time series model, which does not count its steps.
    private(set) var activity: String?
    private var stopSignal = StopSignal(), fitting: Task<Void, Never>?
    /// Slow to find, so kept until the data change.
    private var starts: [Int: [(label: String, place: Double)]] = [:], varying: [Int: [Int: Int]] = [:]
    private var seen: (choice: SeriesChoice, data: Result<SeriesData, SeriesProblem>)?

    nonisolated init() {}

    func reset() {
        stop()
        if case .running(let signal) = choices.stability { signal.set() }
        (series, report, seriesComparison, seriesView) = (SeriesDraft(), nil, nil, SeriesView())
        (draft, pair, hasGroups, fitted, fittedCount, ticked) = (ModelDraft(), (nil, nil), nil, [], 0, [])
        (result, comparison, error, choices) = (nil, nil, nil, ResultChoices())
        kindsChanged([])
    }

    /// Choices that no longer suit the types of the variables end.
    func kindsChanged(_ variables: [Variable]) {
        (starts, varying, seen) = ([:], [:], nil)
        if !variables.isEmpty { draft.removeUnsuitable(variables); series.makeSuitable(variables) }
        error = nil
    }

    func forgetError() { error = nil }

    /// The time series with the choices made so far, or why there is none.
    func preview(_ variables: [Variable]) -> Result<SeriesData, SeriesProblem>? {
        guard let choice = series.choice else { return nil }
        if let seen, seen.choice == choice { return seen.data }
        let new = Result { try SeriesData(choice, columns: variables.map(\.column)) }.mapError { $0 as? SeriesProblem ?? SeriesProblem($0.localizedDescription) }
        seen = (choice, new)
        return new
    }

    func startTimes(_ variable: Variable) -> [(label: String, place: Double)] {
        if let known = starts[variable.id] { return known }
        let new = BeforeAfterForm.starts(variable.column)
        starts[variable.id] = new
        return new
    }

    /// The number of groups in which the variable has more than one value.
    func groupsWith(_ variable: Variable, _ group: Variable) -> Int {
        if let known = varying[variable.id]?[group.id] { return known }
        let new = groupsWithVariation(variable.column.levelIndices, group.column.levelIndices)
        varying[variable.id, default: [:]][group.id] = new
        return new
    }

    // MARK: Fitting

    func fit(_ variables: [Variable]) {
        if series.kind != nil {
            guard let data = try? preview(variables)?.get(), let specifications = series.specifications(data) else { return }
            return fit(specifications, variables.map(\.column), series.isAutomatic ? "Fitting and comparing models" : "Fitting the model")
        }
        if draft.isComparison { return compare(variables) }
        if let specification = draft.specification(variables) { fit(specification, variables.map(\.column)) }
    }

    func refit(draws: Int, _ kind: DrawKind) {
        guard let result else { return }
        var specification = result.fit.specification
        (specification.draws, specification.drawKind) = (draws, kind)
        fit(specification, result.columns)
    }

    func refit(as family: ModelFamily) {
        guard let result else { return }
        var specification = result.fit.specification
        specification.family = family
        fit(specification, result.columns)
    }

    private nonisolated static func work(_ specification: ModelSpecification, _ columns: [DataColumn], _ told: FitProgress, _ signal: StopSignal) async -> Result<ModelResult, any Error> {
        await Task.detached(priority: .userInitiated) {
            Result { ModelResult(try FittedModel(specification, columns: columns, progress: told, isCancelled: { signal.isSet }), columns: columns) }
        }.value
    }

    private func fit(_ specification: ModelSpecification, _ columns: [DataColumn]) {
        let signal = start(), told = progress
        fitting = Task { @ScreenActor in
            let outcome = await Self.work(specification, columns, told, signal)
            guard !signal.isSet else { return }
            isFitting = false
            switch outcome {
            case .success(let new): remember(.model(new)); present(.model(new))
            case .failure(let problem): error = problem.localizedDescription
            }
        }
    }

    /// Fits a time series model, or both kinds of forecast models to see which one is better.
    private func fit(_ specifications: [SeriesSpecification], _ columns: [DataColumn], _ activity: String) {
        let signal = start()
        self.activity = activity
        fitting = Task { @ScreenActor in
            var outcomes: [Result<SeriesReport, ComparisonResult.Problem>] = []
            for specification in specifications {
                let outcome = await Task.detached(priority: .userInitiated) { Result { SeriesReport(fit: try SeriesFit.fit(specification, columns: columns, isCancelled: { signal.isSet }), columns: columns) } }.value
                guard !signal.isSet else { return }
                outcomes.append(outcome.mapError { .init(message: $0.localizedDescription) })
            }
            (isFitting, self.activity) = (false, nil)
            let reports = outcomes.compactMap { try? $0.get() }
            guard !reports.isEmpty else {
                if case .failure(let problem) = outcomes[0] { error = problem.message }
                return
            }
            reports.forEach { remember(.series($0)) }
            if outcomes.count == 1 { present(.series(reports[0])) } else { present(nil, series: SeriesComparison(entries: zip([SeriesKind.arima, .smoothing], outcomes).map { .init(kind: $0, outcome: $1) })) }
        }
    }

    /// Fits a model that was checked on the last values again, with the same orders and with all values.
    func forecastAhead() {
        guard let report, !isFitting else { return }
        var specification = report.fit.specification
        (specification.model, specification.holdout) = (report.fit.model, 0)
        fit([specification], report.columns, "Fitting the model")
    }

    /// Fits one model after another, because each already uses several processor cores.
    private func compare(_ variables: [Variable]) {
        guard let specifications = draft.comparison(variables) else { return }
        let columns = variables.map(\.column), signal = start()
        fitting = Task { @ScreenActor in
            var entries: [ComparisonResult.Entry] = []
            for (i, specification) in specifications.enumerated() {
                position = FittingProgress(family: specification.family, position: i + 1, count: specifications.count)
                progress = FitProgress()
                let outcome = await Self.work(specification, columns, progress, signal)
                guard !signal.isSet else { return }
                entries.append(.init(family: specification.family, outcome: outcome.mapError { .init(message: $0.localizedDescription) }))
            }
            (isFitting, position) = (false, nil)
            let compared = ComparisonResult(outcomeName: columns.first { $0.id == specifications[0].outcome }!.name, entries: entries)
            guard !compared.fits.isEmpty else { error = compared.commonProblem ?? "None of the models could be fitted."; return }
            compared.fits.forEach { remember(.model($0)) }
            criterion = .aic
            present(nil, models: compared)
        }
    }

    /// Ends the calculation and leaves everything else as it was before it started.
    func stop() {
        fitting?.cancel()
        stopSignal.set()
        (isFitting, position, activity) = (false, nil, nil)
    }

    private func start() -> StopSignal {
        stop()
        (stopSignal, progress, since, isFitting, error) = (StopSignal(), FitProgress(), .now, true, nil)
        return stopSignal
    }

    private func remember(_ new: KeptResult) {
        fittedCount += 1
        fitted.append(FittedEntry(id: fittedCount, name: "\(fittedCount). \(new.title)", result: new))
    }

    /// Models that were saved with the data.
    func take(_ saved: [LoadedFile.Saved]) {
        for model in saved {
            fittedCount += 1
            fitted.append(FittedEntry(id: fittedCount, name: model.name, result: model.result))
        }
        if fitted.count == 1 { present(fitted[0].result) }
    }

    /// A choice on the Fitted Models screen, as what is done and the model it is for.
    func setFitted(_ field: String, _ value: String) {
        let parts = field.split(separator: ".")
        guard parts.count == 2, let id = Int(parts[1]), let i = fitted.firstIndex(where: { $0.id == id }) else { return }
        switch parts[0] {
        case "tick": if value == "true" { if ticked.count < Self.mostSideBySide { ticked.insert(id) } } else { ticked.remove(id) }
        case "name": fitted[i].name = value
        case "remove": fitted.remove(at: i); ticked.remove(id)
        case "open": 
            let old = fitted[i].result
            present(old, models: comparison?.fits.contains { $0.id == old.id } == true ? comparison : nil, series: seriesComparison?.reports.contains { $0.id == old.id } == true ? seriesComparison : nil)
        default: break
        }
    }

    /// What is saved: the ticked models or all of them, or the one on the Results screen.
    func entries(onlyResult: Bool) -> [FittedEntry] {
        guard onlyResult else { return ticked.isEmpty ? fitted : fitted.filter { ticked.contains($0.id) } }
        // One that was removed from the list can still be saved.
        return shown.map { r in [fitted.first { $0.result.id == r.id } ?? FittedEntry(id: 0, name: r.title, result: r)] } ?? []
    }

    /// What the Results screen shows, unless it is a comparison.
    var shown: KeptResult? { result.map(KeptResult.model) ?? report.map(KeptResult.series) }

    private func present(_ new: KeptResult?, models: ComparisonResult? = nil, series: SeriesComparison? = nil) {
        (comparison, seriesComparison) = (models, series)
        open(new)
        presented += 1
    }

    /// Shows one model of the comparison, or the comparison again if nil.
    func open(_ new: KeptResult?) {
        if case .running(let signal) = choices.stability { signal.set() }
        (result, report, choices, seriesView) = (new?.model, new?.report, ResultChoices(), SeriesView())
    }

    var name: String { shown.map { r in fitted.first { $0.result.id == r.id }?.name ?? r.title } ?? "" }

    // MARK: Are the draws enough?

    var isChecking: Bool { if case .running = choices.stability { true } else { false } }

    func checkDraws() {
        guard let fit = result?.fit, fit.specification.effects == .randomParameters, !isChecking else { return }
        let signal = StopSignal()
        choices.stability = .running(signal)
        Task { @ScreenActor in
            let outcome = await Task.detached(priority: .userInitiated) { Result { try StabilityCheck(fit, isCancelled: { signal.isSet }) } }.value
            guard !signal.isSet else { return }
            choices.stability = switch outcome {
            case .success(let check): .done(check)
            case .failure(let problem): .failed(problem.localizedDescription)
            }
        }
    }

    func stopChecking() {
        if case .running(let signal) = choices.stability { signal.set(); choices.stability = .notAsked }
    }
}

/// How far the calculation is, for the panel above the buttons.
struct FitStatusView: Encodable {
    struct Stage: Encodable { let title: String, color: String, finished: Int, count: Int, isCurrent: Bool }
    let isFitting: Bool, isChecking: Bool, error: String?, presented: Int, kept: Int, elapsed: Double
    let model: String?, activity: String, steps: String?, stages: [Stage], climb: [Double], likelihood: String?, iteration: String?

    @ScreenActor init(_ desk: ModelDesk) {
        let p = desk.progress.snapshot
        (isFitting, isChecking, error, presented, kept, elapsed) = (desk.isFitting, desk.isChecking, desk.error, desk.presented, desk.fitted.count, max(0, Date.now.timeIntervalSince(desk.since)))
        model = desk.position.map { "Model \($0.position) of \($0.count): \(String(localized: $0.family.title))" }
        activity = desk.activity ?? p.stage.map { String(localized: $0.activity) } ?? (p.plannedCount == 0 ? "Preparing the data" : "Putting the results together")
        steps = p.plannedCount > 0 ? "\(p.finishedCount) of \(p.plannedCount) steps done" : nil
        stages = p.stages.map { Stage(title: String(localized: $0.title), color: $0.color.hex, finished: p.finished[$0, default: 0], count: p.planned[$0] ?? 0, isCurrent: $0 == p.stage) }
        // The first steps rise so steeply that the rest would look flat, so the line follows the last 30.
        climb = p.climb.suffix(30).filter(\.isFinite)
        likelihood = p.climb.last.map { "Log-likelihood \($0.formatted(.number.precision(.fractionLength(2))))" }
        iteration = p.steps > 0 ? "Iteration \(p.steps)" : nil
    }
}

/// The Results screen: one model, a comparison, or nothing yet.
struct ResultsView: Encodable {
    struct Option: Encodable { let id: String, title: String }
    /// Changes with the model and the section, and not with a choice inside it.
    let key: String
    let title: String, name: String, isComparison: Bool, canGoBack: Bool, sections: [Option], section: String, top: [PartView], notes: [CardView], cards: [CardView]

    /// What is needed to draw the screen away from where the choices live.
    struct Source: Sendable {
        let report: SeriesReport?, seriesComparison: SeriesComparison?, seriesView: SeriesView
        let result: ModelResult?, comparison: ComparisonResult?, criterion: ModelComparison.Criterion, choices: ResultChoices, name: String, isFitting: Bool, error: String?

        @ScreenActor init(_ d: ModelDesk) {
            (report, seriesComparison, seriesView) = (d.report, d.seriesComparison, d.seriesView)
            (result, comparison, criterion, choices, name, isFitting, error) = (d.result, d.comparison, d.criterion, d.choices, d.name, d.isFitting, d.error)
        }
    }

    init?(_ s: Source) {
        if let report = s.report {
            let content = SeriesCards(report: report)
            (key, title, name, isComparison, canGoBack, sections, section) = ("\(report.id)", report.name, s.name, false, s.seriesComparison != nil, [], "")
            (top, notes, cards) = (content.header, content.ahead(isFitting: s.isFitting, s.error.map { .warning("\($0)") }), content.cards(s.seriesView))
            return
        }
        if s.result == nil, let compared = s.seriesComparison {
            (key, title, name, isComparison, canGoBack, sections, section) = ("\(compared.id)", "Model comparison", "", true, false, [], "")
            (top, notes, cards) = (compared.header, [], compared.cards)
            return
        }
        guard let result = s.result else {
            guard let comparison = s.comparison else { return nil }
            (key, title, name, isComparison, canGoBack, sections, section) = ("\(comparison.id)", "Model comparison", "", true, false, [], "")
            (top, notes, cards) = (Self.header(comparison), [], Self.cards(comparison, s.criterion))
            return
        }
        let fit = result.fit, content = ResultCards(fit: fit), sections = ResultSection.allCases.filter { section in
            switch section {
            case .effects: !fit.marginalEffects.isEmpty
            // The form asks for one value of each column, which means little for the columns of a comparison of two groups.
            case .prediction: fit.beforeAfter == nil
            default: true
            }
        }
        let shown = sections.contains(s.choices.section) ? s.choices.section : .coefficients
        (key, title, name, isComparison, canGoBack) = ("\(result.id) \(caseName(shown))", String(localized: fit.family.title), s.name, false, s.comparison != nil)
        (self.sections, section) = (sections.map { Option(id: caseName($0), title: String(localized: $0.title)) }, caseName(shown))
        top = content.header + [content.statistics]
        let problem = s.error.map { PartView.warning("\($0)") }
        var notes: [CardView] = []
        if let poisson = PoissonFit(fit) {
            notes.append(CardView("\(poisson.title)", [.text("\(poisson.text)"), s.isFitting ? nil : .button("refit.family", poisson.ratio > 1 ? "Fit Negative Binomial Instead" : "Fit CMP Instead",
                help: "Fits the same variables to the same rows. This model stays in Fitted Models, so you can compare the two."), problem], tint: "orange"))
        }
        let isUnstable = if case .done(let check) = s.choices.stability { !check.isStable } else { false }
        if MoreDraws.isNeeded(fit) || isUnstable {
            let old = fit.specification, next = MoreDraws.next(after: old.draws, old.drawKind)
            if next != nil || old.drawKind == .halton {
                notes.append(CardView("Fit again with more draws", s.isFitting ? [] : [
                    old.drawKind == .halton ? .button("refit.placed", "Fit with 1,024 Placed Draws", help: "Places most of the draws where they fit the data of each \(old.panel == nil ? "row" : "unit"), so far fewer are needed.") : nil,
                    next.map { .button("refit.more", old.drawKind == .halton ? "Fit with \($0) Halton Draws" : "Fit with \($0) Draws") }, problem,
                ], tint: "orange"))
            }
        }
        self.notes = notes
        cards = switch shown {
        case .coefficients: content.beforeAfter + [content.plainWords].compactMap { $0 } + content.coefficients + (fit.specification.effects == .randomParameters ? [Self.stability(fit, s.choices.stability)] : [])
        case .tests: content.testCards
        case .effects: [content.marginalPlot(s.choices.effects)] + content.marginalTables
        case .plots: content.plots(result, along: s.choices.along)
        case .prediction: content.prediction(s.choices.values)
        }
    }

    private static func changed(_ check: StabilityCheck) -> [PartView.Row] {
        var rows = check.changes.map { c in
            PartView.Row(name: c.name, values: [Format.number(c.before), Format.number(c.after), Format.statistic(c.inErrors)], isStrong: abs(c.inErrors) > StabilityCheck.limit)
        }
        rows.append(PartView.Row(name: "Simulated log-likelihood", values: [Format.number(check.logLikelihood.before), Format.number(check.logLikelihood.after), "–"]))
        return rows
    }

    private static func stability(_ fit: FittedModel, _ status: ResultChoices.Stability) -> CardView {
        let draws = fit.specification.draws, parts: [PartView?]
        let ask: [PartView] = [.text("This fits the model again with \(2 * draws) draws and shows how much the results change."), .button("draws.check", "Check with \(2 * draws) Draws")]
        switch status {
        case .notAsked: parts = ask
        case .failed(let message): parts = [.warning("\(message)")] + ask
        case .running: parts = [.text("Fitting with \(2 * draws) draws…"), .button("draws.stop", "Stop")]
        case .done(let check):
            parts = [
                check.largest.isNaN ? .warning("The changes cannot be judged, because this model has no standard errors.")
                    : check.isStable ? .good("The results hardly change: no estimate moved by more than a quarter of its standard error.")
                    : .warning("Some results change by more than a quarter of their standard error. Fit the model with more draws."),
                .table(["\(check.draws.before) draws", "\(check.draws.after) draws", "Change / std. error"], changed(check)),
            ]
        }
        return CardView("Are \(draws.formatted()) draws enough?", parts)
    }

    // MARK: Comparison

    private static func header(_ comparison: ComparisonResult) -> [PartView] {
        var parts: [PartView] = [.large("Outcome: \(comparison.outcomeName)")]
        guard let fit = comparison.fits.first?.fit else { return parts }
        parts += ResultCards(fit: fit).randomEffects
        if fit.specification.effects == .randomParameters {
            parts.append(.info("Every model has the same random parameters and the same \(fit.specification.draws.formatted()) draws. Their log-likelihoods are simulated, so a difference of 1 or 2 means little. Open a model to see its warnings."))
        }
        parts.append(.info("Every model uses the same \(fit.observations.formatted()) rows."))
        if fit.design.droppedRows > 0 { parts.append(.info("\(fit.design.droppedRows.formatted()) rows with missing values were left out.")) }
        return parts
    }

    private static func cards(_ comparison: ComparisonResult, _ criterion: ModelComparison.Criterion) -> [CardView] {
        let results = comparison.fits, fits = results.map(\.fit), criteria = ModelComparison.Criterion.allCases.filter { c in fits.contains { c.value($0) != nil } }
        let ranked = ModelComparison.ranking(fits, by: criterion).map { results[$0] }, best = ranked.first.flatMap { criterion.value($0.fit) }
        var cards = [CardView("Ranking", [
            .form([.choice("criterion", "Sort by", caseName(criterion), criteria.map { (caseName($0), String(localized: $0.title)) })]),
            .table("Rank", ["Model", "Parameters"] + criteria.map(\.title) + ["From best"], ranked.enumerated().map { place, r in
                let first: [String] = [String(localized: r.fit.family.title) + (place == 0 ? " (best)" : ""), r.fit.parameterCount.formatted()]
                let gap = best.flatMap { b in criterion.value(r.fit).map { criterion.text(abs($0 - b)) } } ?? "–"
                return .init(name: "\(place + 1)", values: first + criteria.map { c in c.value(r.fit).map(c.text) ?? "–" } + [gap], isStrong: place == 0)
            }, opens: ranked.map { "\($0.id)" }),
            .note(criterion.note),
        ])]
        let others = comparison.entries.filter { $0.result == nil || !ModelComparison.canRank($0.family) }
        if !others.isEmpty {
            cards.append(CardView("Not ranked", others.flatMap { e -> [PartView] in
                let title = PartView.heading(e.family.title)
                return switch e.outcome {
                case .success(let r): [title, .text("Its likelihood leaves the shape over time open, so it is on a different scale and cannot be ranked with the others."), .button("open.\(r.id)", "Open")]
                case .failure(let problem): [title, .text("\(problem.message)")]
                }
            }))
        }
        return cards
    }
}

extension ModelDesk {
    /// A choice on the Results screen.
    func setResult(_ field: String, _ value: String) {
        func hidden(_ names: [String]) -> Set<String> {
            let shown = Set(value.split(separator: ",").compactMap { Int($0) })
            // Something always stays on the plot.
            return shown.isEmpty ? [] : Set(names.indices.filter { !shown.contains($0) }.map { names[$0] })
        }
        switch field {
        case "section": choices.section = named(value) ?? choices.section
        case "back": open(nil)
        case "open":
            if let r = comparison?.fits.first(where: { "\($0.id)" == value }) { open(.model(r)) } else if let r = seriesComparison?.reports.first(where: { "\($0.id)" == value }) { open(.series(r)) }
        case "ahead": forecastAhead()
        case "series.isNear": seriesView.isNear = value == "true"
        case "series.shock", "series.explained", "series.other":
            guard let i = Int(value), let names = report?.fit.system?.names, names.indices.contains(i) else { return }
            if field == "series.shock" { seriesView.shock = i } else if field == "series.explained" { seriesView.explained = i } else if i > 0 { seriesView.other = i }
        case "criterion": criterion = named(value) ?? criterion
        case "along": choices.along = Int(value)
        case "draws.check": checkDraws()
        case "draws.stop": stopChecking()
        case "refit.family": if let problem = result.flatMap({ PoissonFit($0.fit) }) { refit(as: problem.alternative) }
        case "refit.placed": refit(draws: 1024, .placed)
        case "refit.more": if let old = result?.fit.specification, let draws = MoreDraws.next(after: old.draws, old.drawKind) { refit(draws: draws, old.drawKind) }
        case "effect.marks": choices.effects.marks = value == "bars" ? .bars : .points
        case "effect.isSorted": choices.effects.isSorted = value == "true"
        case "effect.showsValues": choices.effects.showsValues = value == "true"
        case "effect.palette": choices.effects.palette = PlotPalette(rawValue: value) ?? .standard
        case "effect.color": choices.effects.color = Color(hex: value)
        case "effect.rows": if let fit = result?.fit { choices.effects.hiddenRows = hidden(MarginalEffectLayout.rows(fit)) }
        case "effect.categories": if let fit = result?.fit { choices.effects.hiddenCategories = hidden(MarginalEffectLayout.categories(fit)) }
        case let f where f.hasPrefix("open."): setResult("open", String(f.dropFirst(5)))
        case let f where f.hasPrefix("p."): if let id = Int(f.dropFirst(2)) { choices.values[id] = Double(value).map { .number($0) } }
        case let f where f.hasPrefix("l."): if let id = Int(f.dropFirst(2)) { choices.values[id] = .level(value) }
        default: break
        }
    }
}
#endif
