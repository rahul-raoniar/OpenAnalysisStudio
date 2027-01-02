import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The choices on the Before and After screen.
struct StudyChoice: Equatable, Sendable {
    var method = CountStudyForm.Method.comparison
    var outcome: Variable.ID?
    var exposure: Variable.ID?
    var group: Variable.ID?
    var treated: String?
    var time: Variable.ID?
    var start: Double?
    var after: String?
    var unit: Variable.ID?
    enum Reference: Hashable, Sendable { case others, before, given }
    /// Empirical Bayes: a model fitted to the other units, or to all units before the start, or expected numbers from elsewhere.
    var source = Reference.others
    var isGiven: Bool { source == .given }
    var predictors: [Variable.ID] = []
    var references: [Variable.ID: String] = [:]
    var hasPeriodLevels = false
    var hasModelError = true
    var expected: Variable.ID?
    var alpha: Double?
    var length: Variable.ID?
    var variance = CountStudyForm.Variance.hauer
    var limits = CountStudyForm.Limits.logarithm
    var confidence = 0.95

    private var roles: [Variable.ID?] { [outcome, exposure, group, time, unit, expected, length] }

    static func isNumber(_ v: Variable) -> Bool { v.column.numbers != nil && v.column.kind != .empty && v.column.kind != .date }
    static func isTwoValued(_ v: Variable) -> Bool { v.column.levels.count == 2 }

    func reference(of v: Variable) -> String? { v.column.kind == .numeric ? nil : references[v.id] ?? v.column.levels.first }

    /// A variable has one role, so a new role ends the old one.
    mutating func set(_ role: WritableKeyPath<StudyChoice, Variable.ID?>, _ v: Variable?) {
        if let id = v?.id {
            for other in [\StudyChoice.outcome, \.exposure, \.group, \.time, \.unit, \.expected, \.length] where self[keyPath: other] == id { self[keyPath: other] = nil }
            predictors.removeAll { $0 == id }
        }
        self[keyPath: role] = v?.id
        func obvious(_ words: [String]) -> String? { v?.column.levels.first { words.contains($0.lowercased()) } }
        if role == \.group { treated = obvious(["1", "yes", "true", "treated"]) }
        if role == \.time { (start, after) = (nil, v?.column.kind == .binary ? obvious(["after", "1", "yes", "true"]) : nil) }
        if group == nil { treated = nil }
        if time == nil { (start, after) = (nil, nil) }
    }

    mutating func toggle(_ v: Variable) { if predictors.contains(v.id) { predictors.removeAll { $0 == v.id } } else { predictors.append(v.id) } }

    func canExplain(_ v: Variable) -> Bool { [.numeric, .binary, .categorical].contains(v.column.kind) && v.column.levels.count > 1 && !roles.contains(v.id) }

    /// Drops what no longer fits after a change of a variable's type.
    mutating func makeSuitable(_ variables: [Variable]) {
        func fits(_ id: Variable.ID?, _ test: (Variable) -> Bool) -> Bool { id.map { variables.indices.contains($0) && test(variables[$0]) } ?? true }
        if !fits(outcome, Self.isNumber) { outcome = nil }
        if !fits(exposure, Self.isNumber) { exposure = nil }
        if !fits(expected, Self.isNumber) { expected = nil }
        if !fits(length, Self.isNumber) { length = nil }
        if !fits(group, Self.isTwoValued) { (group, treated) = (nil, nil) }
        if !fits(time, BeforeAfterChoice.canBeTime) { (time, start, after) = (nil, nil, nil) }
        if !fits(unit, ModelDraft.canBeCluster) { unit = nil }
        if let id = time, variables.indices.contains(id) { if variables[id].column.kind == .binary { start = nil } else { after = nil } }
        let kept = predictors.filter { fits($0, canExplain) }
        predictors = kept
    }

    /// What is still to be chosen, or nil.
    var missing: LocalizedStringResource? {
        if outcome == nil { return "Choose the variable with the counts." }
        if time == nil { return "Choose the time." }
        if start == nil, after == nil { return "Choose when the intervention started." }
        if method == .comparison || method == .empiricalBayes && !isGiven {
            if group == nil { return "Choose the variable that says which units get the intervention." }
        }
        if group != nil, treated == nil { return "Choose the value of the units that get the intervention." }
        if method == .empiricalBayes {
            if unit == nil { return "Choose the variable that names the units." }
            if isGiven, expected == nil { return "Choose the variable with the expected numbers." }
            if isGiven, alpha == nil { return "Type the overdispersion α of the model." }
        }
        return nil
    }

    func form(_ variables: [Variable]) -> CountStudyForm? {
        guard missing == nil, let outcome, let time else { return nil }
        var form = CountStudyForm(method, outcome: outcome, time: time)
        (form.exposure, form.start, form.after, form.unit) = (exposure, start, after, unit)
        (form.group, form.treated) = (group, treated)
        (form.variance, form.limits, form.confidence) = (variance, limits, confidence)
        if method == .empiricalBayes {
            if isGiven {
                form.exposure = nil
                form.source = .given(expected: expected!, alpha: alpha!, length: length)
            } else {
                let terms = predictors.map { ModelSpecification.Predictor(column: $0, reference: reference(of: variables[$0])) }
                form.source = source == .before ? .fittedBefore(predictors: terms, hasModelError: hasModelError) : .fitted(predictors: terms, hasPeriodLevels: hasPeriodLevels, hasModelError: hasModelError)
            }
        }
        return form
    }
}

extension CountStudyForm.Method {
    var title: LocalizedStringResource {
        switch self {
        case .totals: "Before and after only"
        case .comparison: "Comparison group"
        case .empiricalBayes: "Empirical Bayes"
        }
    }
    var use: LocalizedStringResource {
        switch self {
        case .totals: "A first look at counts before and after. Everything that changed over time counts as effect, so this cannot show what the intervention did."
        case .comparison: "Compares the change with that of similar units without the intervention. Use it if the units were not chosen because their counts were high."
        case .empiricalBayes: "For units that were chosen because their counts were high, such as crash black spots. High counts tend to fall again by themselves. A model of other units says what is usual, and takes that fall out of the effect."
        }
    }
}

extension CountStudy {
    var title: String { String(localized: "Before and after: \(String(localized: form.method.title))") }
    var percent: String { form.confidence.formatted(.percent.precision(.fractionLength(0...1))) }
    private var p: String { effect.pValue < 0.001 ? "p < 0.001" : "p = \(Format.p(effect.pValue))" }
    private func count(_ x: Double) -> String { x.formatted(.number.precision(.fractionLength(0...1))) }

    var effectLine: String {
        let limits = "\(Format.ratio(effect.lower)) to \(Format.ratio(effect.upper))", change = Format.percent(abs(effect.ratio - 1))
        let start = String(localized: "After the start there were \(count(after)) \(outcomeName), and about \(count(expected)) were expected without the intervention.")
        let end = String(localized: "The effect ratio is \(Format.ratio(effect.ratio)), with \(percent) limits of \(limits) (\(p)).")
        if effect.pValue >= 1 - form.confidence { return "\(start) \(end) " + String(localized: "It is not clear from these data that the intervention changed anything.") }
        return "\(start) \(end) " + (effect.ratio < 1 ? String(localized: "That is \(change) fewer.") : String(localized: "That is \(change) more."))
    }

    var assumption: String {
        switch form.method {
        case .totals: String(localized: "This is not the effect of the intervention alone. It includes everything else that changed over time, and the fall back to normal of units that were chosen for their high counts.")
        case .comparison: String(localized: "This is the effect of the intervention only if both groups would have changed alike without it, if it did not change the comparison group too, and if the units were not chosen for their high counts.")
        case .empiricalBayes where trend != nil: String(localized: "This is the effect of the intervention only if both groups would have changed alike without it, if every unit keeps its own level over the years, and if the intervention did not change the other units too.")
        case .empiricalBayes: String(localized: "This is the effect of the intervention only if the other units are like the chosen ones, if every unit keeps its own level over the years, and if nothing else happened to the chosen ones alone.")
        }
    }

    /// What the periods before the start say about the comparison group.
    var driftLine: String? {
        guard let d = comparison?.drift else { return nil }
        let text = "\(Format.ratio(d.mean)) (\(percent) limits \(Format.ratio(d.lower)) to \(Format.ratio(d.upper)))"
        return d.lower > 1 || d.upper < 1 ? String(localized: "From one period to the next before the start, the change of the two groups had a mean ratio of \(text). It should be close to 1.")
            : String(localized: "From one period to the next before the start, the change of the two groups had a mean ratio of \(text), which agrees with 1. That does not prove that they would have gone on alike.")
    }

    var warningLines: [String] {
        var lines = warnings.map { w -> String in
            switch w {
            case .fewEvents: String(localized: "There are fewer than \(Int(Self.enoughEvents)) events in one of the totals, so the limits are rough.")
            case .driftUnknown: String(localized: "There are fewer than three periods with events in both groups before the start. The data cannot show whether the groups drift apart, and if they do, the limits are too narrow.")
            case .groupsMovedApart: String(localized: "The groups did not change alike before the start, so this comparison group is doubtful.")
            case .outsideReference(let name, let units): String(localized: "\(units) units have a “\(name)” that lies outside the range of the units behind the model. The model is then only a guess for them.")
            case .fewReferenceUnits(let n): String(localized: "Only \(n) units are behind the model of what is usual. That is few.")
            case .withoutModelError: String(localized: "The limits take the model of what is usual as exact. Its own error is left out, so they are too narrow.")
            }
        }
        if form.method == .comparison, comparison?.drift != nil { lines.append(String(localized: "The limits allow for drift that comes and goes. If the groups steadily move apart, they are too narrow.")) }
        if unitsLeftOut > 0 { lines.append(String(localized: "\(unitsLeftOut) units were left out, because they have no rows before or none after the start.")) }
        if rowsLeftOut > 0 { lines.append(String(localized: "\(rowsLeftOut) rows with a missing value were left out.")) }
        return lines
    }

    var lines: [String] { [effectLine, assumption] + [driftLine].compactMap { $0 } + warningLines }

    /// The numbers behind the ratio.
    var details: [(name: String, value: Double)] {
        var rows = [(String(localized: "Events before"), before), (String(localized: "Events after"), after), (String(localized: "Expected after"), expected), (String(localized: "Std. error of the expected number"), expectedVariance.squareRoot())]
        if let c = comparison {
            rows += [(String(localized: "Comparison group, before"), c.before), (String(localized: "Comparison group, after"), c.after), (String(localized: "Change of its rate"), c.change)]
            if let d = c.drift { rows.append((String(localized: "Variance from drift"), d.variance)) }
        }
        if let t = trend { rows += [(String(localized: "Other units, events after"), t.after), (String(localized: "Other units, expected without a general trend"), t.usual), (String(localized: "General trend"), t.change)] }
        if let alpha { rows.append((String(localized: "Overdispersion α"), alpha)) }
        if let m = modelVariance { rows.append((String(localized: "Share of the variance from the model"), m / expectedVariance)) }
        return rows.map { (name: $0.0, value: $0.1) }
    }

    var modelTitle: String { trend == nil ? String(localized: "Model of the other units") : String(localized: "Model of all units before the start") }

    var periodTitle: String { exposureName.map { String(localized: "\(outcomeName) per unit of \($0)") } ?? String(localized: "\(outcomeName) per row") }

    var periodNote: String {
        form.method == .empiricalBayes ? String(localized: "The dashed line is what was expected in the units with the intervention without it. Before the start it lies below high counts that were partly chance.") : String(localized: "Straight from the data.")
    }

    var tables: [ExportTable] {
        typealias V = ExportTable.Value
        func optional(_ x: Double?) -> V { x.map(V.number) ?? .text("") }
        var tables = [
            ExportTable(title: String(localized: "Effect of the intervention"), headers: [String(localized: "Quantity"), String(localized: "Estimate"), String(localized: "Std. error"), "z", String(localized: "p-value"), String(localized: "\(percent) low"), String(localized: "\(percent) high")],
                        rows: [[.text(String(localized: "Effect ratio")), .number(effect.ratio), .number(effect.standardError), .number(effect.statistic), .number(effect.pValue), .number(effect.lower), .number(effect.upper)]],
                        notes: [String(localized: "Method: \(String(localized: form.method.title))\(trend == nil ? "" : String(localized: ", with a model of all units before the start")). Variance formula: \(form.variance == .hauer ? "Hauer (1997)" : "Highway Safety Manual (2010)"). Limits: \(form.limits == .logarithm ? String(localized: "log scale") : String(localized: "estimate ± standard errors")).")]),
            ExportTable(title: String(localized: "Numbers behind it"), headers: [String(localized: "Quantity"), String(localized: "Value")], rows: details.map { [.text($0.name), .number($0.value)] }),
        ]
        if form.unit != nil {
            let isBayes = form.method == .empiricalBayes
            tables.append(ExportTable(title: String(localized: "Units with the intervention"),
                headers: [String(localized: "Unit"), String(localized: "Before"), String(localized: "After"), String(localized: "Expected after")] + (isBayes ? [String(localized: "Model before"), String(localized: "Model after"), String(localized: "Weight of the model"), String(localized: "Expected before")] : []),
                rows: units.map { [.text($0.name), .number($0.before), .number($0.after), .number($0.expected)] + (isBayes ? [$0.modelBefore, $0.modelAfter, $0.weight, $0.estimate].map(optional) : []) }))
        }
        if periods.count > 1 {
            tables.append(ExportTable(title: periodTitle, headers: [String(localized: "Time"), String(localized: "With the intervention"), String(localized: "Other units"), String(localized: "Expected")],
                rows: periods.map { [.text($0.label), optional($0.treated), optional($0.others), optional($0.expected)] }))
        }
        if let model {
            tables.append(ExportTable(title: modelTitle, headers: [String(localized: "Variable"), String(localized: "Coefficient"), String(localized: "Std. error"), String(localized: "p-value")],
                rows: model.coefficients.map { [.text(Self.name($0)), .number($0.value), .number($0.standardError), .number($0.pValue)] }))
        }
        return tables
    }

    static func name(_ e: Estimate) -> String { e.isConstant ? String(localized: "Constant") : e.variable + (e.level.map { ": \($0)" } ?? "") }
}
