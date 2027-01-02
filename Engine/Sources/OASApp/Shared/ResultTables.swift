import Foundation
import OASData
import OASModels

/// Every table of a fitted model with all its digits, to save as a file.
enum ResultTables {
    typealias Value = ExportTable.Value

    static func all(_ fit: FittedModel, name: String) -> [ExportTable] {
        var tables = [summary(fit, name: name), estimates(fit.shownCoefficients, title: String(localized: "Coefficients"), fit, ratio: fit.family.ratioName.map { String(localized: $0) }, notes: fit.unitLevelNote.map { [$0] } ?? [])]
        if let result = fit.beforeAfter { tables.insert(contentsOf: beforeAfter(result, fit), at: 1) }
        if !fit.secondCoefficients.isEmpty {
            tables.append(estimates(fit.secondCoefficients, title: fit.family.isZeroInflated ? String(localized: "Extra zeros") : String(localized: "Dispersion"),
                                    fit, ratio: fit.family.isZeroInflated ? String(localized: "Odds ratio") : String(localized: "Ratio of ν")))
        }
        if !fit.randomCoefficients.isEmpty {
            tables.append(ExportTable(
                title: String(localized: "Random parameters"),
                headers: [String(localized: "Coefficient"), String(localized: "Distribution"), String(localized: "Mean"), String(localized: "Std. deviation"), String(localized: "Share above 0")],
                rows: fit.randomCoefficients.map { [.text($0.name), .text(String(localized: $0.distribution.title)), .number($0.mean), .number($0.deviation), .number($0.sharePositive)] }))
        }
        if !fit.randomSlopes.isEmpty {
            tables.append(ExportTable(
                title: String(localized: "Random slopes"), headers: [String(localized: "Variable"), String(localized: "Average"), String(localized: "Std. deviation"), String(localized: "Share above 0")],
                rows: fit.randomSlopes.map { [.text($0.name), .number($0.mean), .number($0.deviation), .number($0.sharePositive)] }))
        }
        if !fit.zeroRandomSlopes.isEmpty {
            tables.append(ExportTable(
                title: String(localized: "Random slopes, extra zeros"), headers: [String(localized: "Variable"), String(localized: "Average"), String(localized: "Std. deviation"), String(localized: "Share above 0")],
                rows: fit.zeroRandomSlopes.map { [.text($0.name), .number($0.mean), .number($0.deviation), .number($0.sharePositive)] }))
        }
        if !fit.categoryEffects.isEmpty {
            tables.append(ExportTable(
                title: String(localized: "Random effects"),
                headers: [String(localized: "Random effect"), String(localized: "Average"), String(localized: "Std. deviation"), String(localized: "Share above 0"), String(localized: "Intraclass correlation"), String(localized: "95% low"), String(localized: "95% high")],
                rows: fit.categoryEffects.map { e -> [Value] in
                    let share = e.intraclass.map { [$0.value, $0.lower, $0.upper].map(Value.number) } ?? [.text(""), .text(""), .text("")]
                    return [.text(e.name), .number(e.mean), .number(e.deviation), .number(e.sharePositive)] + share
                }))
        }
        if !fit.extraParameters.isEmpty {
            tables.append(ExportTable(
                title: String(localized: "Other parameters"),
                headers: [String(localized: "Parameter"), String(localized: "Estimate"), String(localized: "Std. error"), String(localized: "95% low"), String(localized: "95% high")],
                rows: fit.extraParameters.map { [.text(fit.title($0)), .number($0.value), .number($0.standardError), .number($0.lower), .number($0.upper)] }))
        }
        tables.append(tests(fit))
        if !fit.marginalEffects.isEmpty { tables.append(estimates(fit.marginalEffects, title: String(localized: "Average marginal effects"), fit, ratio: nil)) }
        let groups = (fit.groupEffects.isEmpty ? [] : [(name: fit.family.isZeroInflated ? String(localized: "Expected count") : String(localized: "Intercept"), effects: fit.groupEffects)])
            + (fit.zeroGroupEffects.isEmpty ? [] : [(name: String(localized: "Extra zeros"), effects: fit.zeroGroupEffects)]) + fit.randomSlopes.map { (name: $0.name, effects: $0.groups) }
            + fit.zeroRandomSlopes.map { (name: String(localized: "\($0.name), extra zeros"), effects: $0.groups) } + fit.categoryEffects.map { (name: $0.name, effects: $0.groups) }
        if !groups.isEmpty {
            tables.append(ExportTable(
                title: String(localized: "Group effects"), headers: [String(localized: "Effect"), String(localized: "Group"), String(localized: "Rows"), String(localized: "Value")],
                rows: groups.flatMap { group in group.effects.map { [.text(group.name), .text($0.name), .number(Double($0.rows)), .number($0.value)] } },
                notes: fit.randomSlopes.isEmpty && fit.zeroRandomSlopes.isEmpty && !fit.categoryEffects.contains { $0.variable != nil } ? []
                    : [String(localized: "For an intercept, the value is how far the group lies from the average. For a variable, it is the group's own effect.")]))
        }
        return tables
    }

    private static func summary(_ fit: FittedModel, name: String) -> ExportTable {
        let spec = fit.specification
        var rows: [[Value]] = [[.text(String(localized: "Name")), .text(name)], [.text(String(localized: "Model")), .text(String(localized: fit.family.title))],
                               [.text(String(localized: "Outcome")), .text(fit.outcomeName)]]
        func add(_ title: String, _ value: Double?) { if let value { rows.append([.text(title), .number(value)]) } }
        func add(_ title: String, _ value: String?) { if let value { rows.append([.text(title), .text(value)]) } }
        if fit.family.isBinary { add(String(localized: "Probability of"), spec.event) }
        if fit.family.isMultinomial { add(String(localized: "Base category"), fit.design.categories.first) }
        add(String(localized: "Exposure"), fit.design.exposureName)
        add(String(localized: "Groups"), fit.design.groupVariable)
        add(String(localized: "Panel"), fit.design.panelVariable)
        if spec.effects == .randomParameters {
            add(spec.drawKind == .placed ? String(localized: "Placed draws") : String(localized: "Halton draws"), Double(spec.draws))
            add(String(localized: "Random parameters are"), fit.correlationTest == nil ? String(localized: "Independent") : String(localized: "Correlated"))
        }
        add(String(localized: "Rows used"), Double(fit.observations))
        add(String(localized: "Rows left out"), Double(fit.design.droppedRows))
        add(String(localized: "Parameters"), Double(fit.parameterCount))
        add(spec.effects == .randomParameters ? String(localized: "Simulated log-likelihood") : String(localized: "Log-likelihood"), fit.logLikelihood)
        add("AIC", fit.aic)
        add("BIC", fit.bic)
        add("R²", fit.rSquared)
        add(String(localized: "Adjusted R²"), fit.adjustedRSquared)
        add(String(localized: "Residual std. error"), fit.residualStandardError)
        add("McFadden R²", fit.pseudoRSquared)
        add(String(localized: "ROC area"), fit.areaUnderROC)
        add(String(localized: "Share correct"), fit.shareCorrect)
        add(String(localized: "Pearson χ²/df"), fit.pearsonDispersion)
        add(String(localized: "Extra zeros"), fit.extraZeroShare)
        add(String(localized: "Intraclass correlation"), fit.intraclassCorrelation)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        return ExportTable(title: String(localized: "Model"), headers: [String(localized: "Item"), String(localized: "Value")], rows: rows,
                           notes: fit.design.notes + (fit.clusterLine.map { [$0] } ?? []) + fit.clusterWarningTexts + [String(localized: "Open Analysis Studio \(version)")])
    }

    private static func estimates(_ estimates: [Estimate], title: String, _ fit: FittedModel, ratio: String?, notes: [String] = []) -> ExportTable {
        let hasCategory = estimates.contains { $0.category != nil }
        let statistic = fit.inferenceDF != nil ? "t" : "z"
        let headers = (hasCategory ? [String(localized: "Outcome category")] : [])
            + [String(localized: "Variable"), String(localized: "Category"), String(localized: "Compared with"), String(localized: "Estimate"), String(localized: "Std. error"),
               statistic, String(localized: "p-value"), String(localized: "95% low"), String(localized: "95% high")] + (ratio.map { [$0] } ?? [])
        return ExportTable(title: title, headers: headers, rows: estimates.map { e in
            let names: [Value] = (hasCategory ? [.text(e.category ?? "")] : []) + [.text(e.variable), .text(e.level ?? ""), .text(e.reference ?? "")]
            let numbers: [Value] = [e.value, e.standardError, e.statistic, e.pValue, e.lower, e.upper].map(Value.number)
            return names + numbers + (ratio == nil ? [] : [e.isConstant ? .text("") : .number(exp(e.value))])
        }, notes: notes)
    }

    /// The effect of a difference-in-differences with its limits, the four means, and both groups over time.
    private static func beforeAfter(_ result: BeforeAfterResult, _ fit: FittedModel) -> [ExportTable] {
        let low = String(localized: "95% low"), high = String(localized: "95% high"), treated = result.treatedName, others = result.untreatedName
        var effects: [[Value]] = result.effects(fit).map { row in
            [.text(row.name)] + [row.effect.value, row.effect.standardError, row.effect.statistic, row.effect.pValue, row.effect.lower, row.effect.upper].map(Value.number)
        }
        if let t = result.gapTrend { effects.append([.text(String(localized: "Change of the gap per period before the start"))] + [t.value, t.standardError, t.statistic, t.pValue, t.lower, t.upper].map(Value.number)) }
        var tables = [
            ExportTable(title: String(localized: "Effect of the intervention"),
                        headers: [String(localized: "Effect"), String(localized: "Estimate"), String(localized: "Std. error"), fit.inferenceDF != nil ? "t" : "z", String(localized: "p-value"), low, high],
                        rows: effects, notes: result.lines(fit)),
            ExportTable(title: String(localized: "Averages before and after"), headers: [String(localized: "Group"), String(localized: "Time"), String(localized: "Rows"), result.outcomeTitle(fit)],
                        rows: result.cells.map { [.text($0.isTreated ? treated : others), .text($0.isAfter ? String(localized: "After") : String(localized: "Before")), .number(Double($0.rows)), .number($0.mean)] })]
        if result.periods.count > 2 {
            tables.append(ExportTable(title: String(localized: "Both groups over time"), headers: [String(localized: "Time"), treated, others, String(localized: "\(treated), expected without the intervention")],
                                      rows: result.periods.map { p in [.text(p.label)] + [p.treated, p.others, p.expected].map { $0.map(Value.number) ?? .text("") } }))
        }
        return tables
    }

    private static func tests(_ fit: FittedModel) -> ExportTable {
        var rows: [[Value]] = []
        func add(_ name: String, _ test: SignificanceTest?, vif: Double? = nil) {
            // A test that the number of groups does not allow has no values.
            guard let test, test.statistic.isFinite else { return }
            let note = switch test.reference {
            case .upperBound: String(localized: "The p-value is the largest possible one")
            case .unknown: String(localized: "The distribution of this statistic is not known")
            default: ""
            }
            rows.append([.text(name), .text(test.kind == .f ? "F" : "LR χ²"), .number(test.statistic), .number(Double(test.df)), test.residualDF.map { .number(Double($0)) } ?? .text(""),
                         .number(test.pValue), vif.map(Value.number) ?? .text(""), .text(note)])
        }
        add(String(localized: "Whole model"), fit.overallTest)
        add(fit.specification.effects == .randomParameters ? String(localized: "All random parameters")
            : fit.specification.effects == .mixed || fit.family == .mixed ? String(localized: "All random effects") : String(localized: "Compared with the simpler model"), fit.extraTest)
        add(String(localized: "Correlations"), fit.correlationTest)
        add(String(localized: "Random constant"), fit.randomConstantTest)
        for d in fit.diagnostics { add(d.testName, d.test, vif: d.vif) }
        for d in fit.diagnostics { add(String(localized: "Random coefficient of \(d.name)"), fit.slopeTests[d.id]) }
        for d in fit.secondDiagnostics { add(String(localized: "Random coefficient of \(d.name), extra zeros"), fit.zeroSlopeTests[d.id]) }
        add(String(localized: "Random intercept of the expected count"), fit.interceptTests[.groupDeviation])
        add(String(localized: "Random intercept of the extra zeros"), fit.interceptTests[.extraZeroDeviation])
        add(fit.family == .cmp ? String(localized: "Dispersion, compared with Poisson") : String(localized: "Dispersion, compared with CMP"), fit.interceptTests[.cmpDispersion])
        for e in fit.categoryEffects { add(String(localized: "Random effect of \(e.name)"), e.test) }
        for d in fit.secondDiagnostics { add(fit.family.isZeroInflated ? String(localized: "\(d.name), extra zeros") : String(localized: "\(d.name), dispersion"), d.test) }
        if let check = fit.assumption {
            let isCox = check.kind == .proportionalHazards
            func addCheck(_ name: String, _ t: SignificanceTest) { rows.append([.text(name), .text("χ²"), .number(t.statistic), .number(Double(t.df)), .text(""), .number(t.pValue), .text(""), .text("")]) }
            addCheck(isCox ? String(localized: "Proportional hazards, all variables") : String(localized: "Parallel lines, all variables"), check.overall)
            for v in check.variables { addCheck(isCox ? String(localized: "Proportional hazards, \(v.name)") : String(localized: "Parallel lines, \(v.name)"), v.test) }
        }
        return ExportTable(title: String(localized: "Tests"), headers: [String(localized: "Tested"), String(localized: "Test"), String(localized: "Statistic"), "df", String(localized: "Residual df"),
                                                                       String(localized: "p-value"), "VIF", String(localized: "Note")], rows: rows)
    }
}
