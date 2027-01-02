import Foundation
import OASData
import OASDistributions
import OASModels
import Observation

/// The choices and the results of the Distribution Fitter.
@ScreenActor
@Observable
final class DistributionFitter {
    enum Scope: CaseIterable {
        case popular, all, custom
    }

    /// The choices that results belong to.
    struct Choice: Equatable {
        var variable: Int?
        var scope = Scope.popular
        var custom: Set<DistributionKind> = [.normal, .gamma, .weibull, .lognormal, .poisson, .negativeBinomial]
        /// Nil to go by the values.
        var areCounts: Bool?
    }

    enum PValue: Equatable {
        case running, done(DistributionBootstrap), failed
    }

    /// A finished comparison with what the screen and the report say about it.
    struct Report {
        let name: String
        let missing: Int
        let comparison: DistributionComparison
    }

    /// How many of the best fits get their p-values at once. Every other one has a button.
    static let automatic = 5

    var choice = Choice() { didSet { if choice != oldValue { problem = nil } } }
    var criterion = DistributionComparison.Criterion.aicc
    /// The fit whose details are shown.
    var shown: DistributionKind?
    private(set) var report: Report?
    private(set) var problem: LocalizedStringResource?
    private(set) var isFitting = false
    private(set) var pValues: [DistributionKind: PValue] = [:]

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var simulation: Task<Void, Never>?
    @ObservationIgnored private var signal = StopSignal()

    func reset() {
        stop()
        (choice, criterion, shown, report, problem, pValues) = (Choice(), .aicc, nil, nil, nil, [:])
    }

    /// Keeps the variable only while it is numeric, and fills in the first one that is no identifier.
    func makeSuitable(_ variables: [Variable]) {
        let numeric = variables.filter { $0.column.kind == .numeric }
        if choice.variable == nil || !numeric.contains(where: { $0.id == choice.variable }) {
            choice.variable = (numeric.first { !$0.column.hints.contains(.looksLikeIdentifier) && !$0.column.hints.contains(.constant) } ?? numeric.first)?.id
            choice.areCounts = nil
        }
    }

    static func values(_ column: DataColumn) -> [Double] { (column.numbers ?? []).compactMap { $0 }.filter(\.isFinite) }

    /// Whether counts are possible at all, and whether the values look like them.
    static func counts(_ values: [Double]) -> (arePossible: Bool, areLikely: Bool) {
        (values.allSatisfy { $0 >= 0 && $0 == $0.rounded() && $0 < 1e9 }, DistributionComparison.looksLikeCounts(values))
    }

    func kinds(areCounts: Bool) -> [DistributionKind] {
        DistributionKind.allCases.filter { kind in
            kind.isCount == areCounts && (choice.scope == .all || (choice.scope == .popular ? kind.isPopular : choice.custom.contains(kind)))
        }
    }

    func fit(_ column: DataColumn) {
        stop()
        let values = Self.values(column), counts = Self.counts(values), areCounts = counts.arePossible && (choice.areCounts ?? counts.areLikely)
        let kinds = kinds(areCounts: areCounts), signal = StopSignal()
        guard !kinds.isEmpty else { return problem = "Choose at least one distribution." }
        self.signal = signal
        (isFitting, problem) = (true, nil)
        task = Task {
            let outcome = await Task.detached(priority: .userInitiated) { Result { try DistributionComparison(kinds, values, areCounts: areCounts, isCancelled: { signal.isSet }) } }.value
            guard !Task.isCancelled else { return }
            isFitting = false
            switch outcome {
            case .success(let new) where !new.fits.isEmpty:
                report = Report(name: column.name, missing: column.cells.count - values.count, comparison: new)
                (criterion, shown, pValues) = (.aicc, new.fits[0].kind, [:])
                if !areCounts { simulate(new.fits.prefix(Self.automatic).map(\.kind)) }
            case .success(let new): (report, problem) = (nil, new.skipped.first?.problem.text ?? "None of the distributions could be fitted.")
            case .failure(let error): (report, problem) = (nil, (error as? DistributionProblem)?.text ?? "None of the distributions could be fitted.")
            }
        }
    }

    /// Works out p-values one distribution after another, because each already uses several processor cores.
    func simulate(_ kinds: [DistributionKind]) {
        guard let report else { return }
        let fits = report.comparison.fits.filter { kinds.contains($0.kind) && pValues[$0.kind] == nil }, signal = signal, before = simulation
        for fit in fits { pValues[fit.kind] = .running }
        simulation = Task {
            await before?.value
            for fit in fits {
                guard !signal.isSet else { return }
                let p = await Task.detached(priority: .utility) { DistributionBootstrap(fit, isCancelled: { signal.isSet }) }.value
                guard !signal.isSet else { return }
                pValues[fit.kind] = p.map(PValue.done) ?? .failed
            }
        }
    }

    func stop() {
        task?.cancel()
        signal.set()
        simulation = nil
        isFitting = false
        pValues = pValues.filter { $0.value != .running }
    }

    /// The p-value shown in the ranking: Anderson–Darling, or Cramér–von Mises where that has none, and chi-squared for counts.
    func p(_ fit: FittedDistribution) -> Double? {
        if let c = fit.chiSquared { return c.p }
        if case .done(let b) = pValues[fit.kind] { return b.main }
        return nil
    }
}

extension DistributionFitter.Scope {
    var title: LocalizedStringResource {
        switch self {
        case .popular: "Popular"
        case .all: "All suitable"
        case .custom: "My choice"
        }
    }
}

// MARK: Words and tables

extension DistributionFitter {
    /// The result in a few sentences.
    var sentences: [String] {
        guard let c = report?.comparison, let best = c.fits.first else { return [] }
        let name = String(localized: best.kind.title), others = c.top.dropFirst().map { String(localized: $0.kind.title) }
        var lines: [String] = []
        if c.fits.count == 1 { lines.append(String(localized: "Only the \(name) distribution could be fitted, so there is nothing to compare it with.")) }
        else if others.isEmpty { lines.append(String(localized: "Of the \(c.fits.count) distributions that were fitted, \(name) describes the values best. The next one is \(Format.statistic(c.difference(c.fits[1]))) AICc units behind.")) }
        else { lines.append(String(localized: "\(name) has the lowest AICc of the \(c.fits.count) distributions that were fitted, but the data cannot clearly tell it from \(others.formatted(.list(type: .and))), which are within 2 units.")) }
        if let p = p(best) {
            let shown = p < 0.001 ? String(localized: "p is below 0.001") : "p = \(Format.p(p))"
            lines.append(p < 0.05 ? String(localized: "Even \(name) does not fit perfectly (\(shown)). With many rows small differences are enough for that, so look at the plots to judge whether they matter.")
                         : String(localized: "The test finds no clear sign that the values do not come from it (\(shown)). That does not prove that they do."))
        }
        return lines
    }

    var tables: [ExportTable] {
        typealias V = ExportTable.Value
        guard let report else { return [] }
        let c = report.comparison, p = String(localized: "p-value"), criteria = DistributionComparison.Criterion.all(counts: c.areCounts)
        func optional(_ x: Double?) -> V { x.map(V.number) ?? .text("") }
        let test = c.areCounts ? String(localized: "The p-values are of the chi-squared test.")
            : String(localized: "The p-values are of the Anderson–Darling test, or of the Cramér–von Mises test where that has none, from 999 simulated samples. They are empty where they were not calculated.")
        // Two tables, because all columns together are too wide for a page.
        let ranked = c.ranked(by: criterion), name = String(localized: "Distribution"), main: DistributionComparison.Criterion = c.areCounts ? .chiSquared : .andersonDarling
        let others = criteria.filter { $0 != .aicc && $0 != main }
        var tables = [ExportTable(title: String(localized: "Ranking"),
            headers: [name, String(localized: "Parameters"), String(localized: "AICc"), String(localized: "Difference"), String(localized: "Weight"), String(localized: main.title), p],
            rows: ranked.map { f in
                let fit: [V] = [.text(String(localized: f.kind.title)), .number(Double(f.estimates.count)), .number(f.aicc), .number(c.difference(f)), .number(c.weight(f))]
                return fit + [optional(main.value(f)), optional(self.p(f))]
            }, notes: [String(localized: "\(c.values.count) values, \(report.missing) missing."), test])]
        tables.append(ExportTable(title: String(localized: "Other statistics of the fit"), headers: [name] + others.map { String(localized: $0.title) },
            rows: ranked.map { f in
                let values: [V] = others.map { optional($0.value(f)) }
                return [.text(String(localized: f.kind.title))] + values
            }))
        tables.append(ExportTable(title: String(localized: "Parameters"),
            headers: [String(localized: "Distribution"), String(localized: "Parameter"), String(localized: "Estimate"), String(localized: "Std. error"), String(localized: "95% low"), String(localized: "95% high")],
            rows: c.ranked(by: criterion).flatMap { f in f.estimates.map { [.text(String(localized: f.kind.title)), .text(Self.name($0)), .number($0.value), optional($0.standardError), optional($0.lower), optional($0.upper)] } }))
        if !c.skipped.isEmpty {
            tables.append(ExportTable(title: String(localized: "Not fitted"), headers: [String(localized: "Distribution"), String(localized: "Reason")],
                rows: c.skipped.map { [.text(String(localized: $0.kind.title)), .text(String(localized: $0.problem.text))] }))
        }
        return tables
    }

    /// The tests of one distribution.
    func tests(_ fit: FittedDistribution) -> [(name: String, value: Double, p: Double?)] {
        if let c = fit.chiSquared { return [(String(localized: "Chi-squared") + (c.df.map { " (df = \($0))" } ?? ""), c.statistic, c.p)] }
        guard let d = fit.distances else { return [] }
        var b: DistributionBootstrap?
        if case .done(let done) = pValues[fit.kind] { b = done }
        return (d.andersonDarling.map { [(String(localized: "Anderson–Darling"), $0, b?.andersonDarling)] } ?? [])
            + [(String(localized: "Cramér–von Mises"), d.cramerVonMises, b?.cramerVonMises), (String(localized: "Kolmogorov–Smirnov"), d.kolmogorovSmirnov, b?.kolmogorovSmirnov)]
    }

    static func name(_ e: FittedDistribution.Estimate) -> String { "\(String(localized: e.role.title)) (\(e.symbol))" }
}
