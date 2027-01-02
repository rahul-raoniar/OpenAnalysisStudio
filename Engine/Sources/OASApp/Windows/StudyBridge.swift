#if os(Windows)
import Foundation
import OASData
import OASModels

/// The choices on the Before and After screen, and the result they gave last.
@ScreenActor
final class StudyDesk {
    private(set) var choice = StudyChoice()
    private(set) var showsAllUnits = false
    /// Counts changes of the data, because the same choices then give another result.
    private(set) var version = 0
    private var known: (version: Int, form: CountStudyForm, study: CountStudy)?

    nonisolated init() {}

    func reset(_ new: StudyChoice = StudyChoice()) { (choice, showsAllUnits, known) = (new, false, nil); version += 1 }
    func kindsChanged(_ variables: [Variable]) { choice.makeSuitable(variables); known = nil; version += 1 }

    func study(_ form: CountStudyForm) -> CountStudy? { known?.version == version && known?.form == form ? known?.study : nil }
    func keep(_ study: CountStudy, _ version: Int) { if version == self.version { known = (version, study.form, study) } }

    func set(_ field: String, _ value: String, _ variables: [Variable]) {
        let parts = field.split(separator: ".").map(String.init), variable = Int(value).flatMap { variables.indices.contains($0) ? variables[$0] : nil }
        let own = parts.count > 1 ? Int(parts[1]).flatMap { variables.indices.contains($0) ? variables[$0] : nil } : nil
        /// Choosing the same variable again would clear the value that goes with it.
        func role(_ role: WritableKeyPath<StudyChoice, Variable.ID?>) { if choice[keyPath: role] != variable?.id { choice.set(role, variable) } }
        switch parts.first ?? "" {
        case "method": choice.method = named(value) ?? choice.method
        case "outcome": role(\.outcome)
        case "exposure": role(\.exposure)
        case "group": role(\.group)
        case "time": role(\.time)
        case "unit": role(\.unit)
        case "expected": role(\.expected)
        case "length": role(\.length)
        case "treated": choice.treated = value.isEmpty ? nil : value
        case "after": choice.after = value.isEmpty ? nil : value
        case "start": choice.start = Double(value)
        case "source": choice.source = switch value { case "before": .before; case "given": .given; default: .others }
        case "alpha": choice.alpha = Double(value)
        case "x": if let own, choice.predictors.contains(own.id) != (value == "true") { choice.toggle(own) }
        case "xref": if let own { choice.references[own.id] = value }
        case "periods": choice.hasPeriodLevels = value == "true"
        case "modelError": choice.hasModelError = value == "true"
        case "confidence": choice.confidence = Double(value) ?? choice.confidence
        case "limits": choice.limits = named(value) ?? choice.limits
        case "variance": choice.variance = named(value) ?? choice.variance
        case "allUnits": showsAllUnits.toggle()
        default: break
        }
    }
}

struct StudyStateView: Encodable {
    let form: [FormSection]

    @ScreenActor init(_ desk: StudyDesk, _ variables: [Variable], starts: (Variable) -> [(label: String, place: Double)]) {
        let c = desk.choice, isBayes = c.method == .empiricalBayes, numbers = variables.filter(StudyChoice.isNumber)
        let differences = [("linear", "a Measurement"), ("logit", "Yes or No"), ("poisson", "a Count")].map { FormField.button("differences.\($0.0)", "Open in Model for \($0.1)") }
        var form = [FormSection(title: "Choose a method", fields: [
            .init(id: "method", kind: .radio, title: "Counts of events, such as crashes, falls or infections", value: caseName(c.method),
                  options: CountStudyForm.Method.allCases.map { .init(id: caseName($0), title: String(localized: $0.title), help: String(localized: $0.use)) }),
            .note("Models for these and other outcomes, on the Model screen"),
            .info("Difference-in-differences", "Units with and without the intervention, seen before and after, with explanatory variables. For measurements, yes or no outcomes and counts."),
        ] + differences + [.info("Interrupted time series", "One series of values over time, such as monthly admissions, with a change at a known time."), .button("series", "Open in Model")])]

        // Whether every unit in the data may have the intervention.
        let canBeAll = c.method == .totals || isBayes && c.isGiven
        var setup: [FormField] = [.variable("outcome", "Counts", none: "Choose…", numbers, c.outcome),
                                  .variable("group", "Which units get the intervention", none: canBeAll ? "None: all of them" : "Choose…", variables.filter(StudyChoice.isTwoValued), c.group)]
        if let id = c.group, variables.indices.contains(id) {
            setup += [.level("treated", "They have the value", of: variables[id], c.treated),
                      .note(canBeAll ? "The same in all rows of a unit, also in those from before the start. The other units are left out." : "The same in all rows of a unit, also in those from before the start.")]
        }
        setup.append(.variable("time", "Time", none: "Choose…", variables.filter(BeforeAfterChoice.canBeTime), c.time))
        if let id = c.time, variables.indices.contains(id) {
            setup.append(variables[id].column.kind == .binary ? .level("after", "After the start when the value is", of: variables[id], c.after) : .start("start", c.start, starts(variables[id])))
        }
        setup += [.variable("unit", "Unit", none: isBayes ? "Choose…" : "None: take all rows of a group together", variables.filter(ModelDraft.canBeCluster), c.unit),
                  .note("The place, person or other unit that was counted again and again.")]
        if !(isBayes && c.isGiven) {
            setup += [.variable("exposure", "Exposure (optional)", none: "None: every row covers the same", numbers, c.exposure), .note("How long or how much each row was observed, such as months or residents.")]
        }
        form.append(.init(title: String(localized: c.method.title), fields: setup))
        if isBayes { form.append(Self.reference(c, variables, numbers)) }
        form.append(.init(title: "Limits", fields: [
            .choice("confidence", "Confidence", "\(c.confidence)", [0.9, 0.95, 0.99].map { ("\($0)", $0.formatted(.percent)) }),
            .choice("limits", "Limits of the ratio", caseName(c.limits), [("logarithm", "On the log scale (recommended)"), ("normal", "Estimate ± standard errors")]),
            .choice("variance", "Variance formula", caseName(c.variance), [("hauer", "Hauer (1997)"), ("manual", "Highway Safety Manual (2010)")]),
            .note("The formula changes the standard error, and the limits if they are not on the log scale. The ratio stays the same. This app is independent and not endorsed by AASHTO, the publisher of the manual."),
        ]))
        self.form = form
    }

    private static func reference(_ c: StudyChoice, _ variables: [Variable], _ numbers: [Variable]) -> FormSection {
        var fields = [FormField(id: "source", kind: .radio, title: "Expected numbers", value: c.source == .others ? "others" : c.source == .before ? "before" : "given", options: [
            .init(id: "others", title: "The other units, before and after the start"), .init(id: "before", title: "All units before the start"), .init(id: "given", title: "A model made elsewhere"),
        ])]
        if c.isGiven {
            fields += [.variable("expected", "Expected number in each row", none: "Choose…", numbers, c.expected),
                       .note("What the model expects for that unit in that period without the intervention, also in the periods after the start."),
                       .number("alpha", "Overdispersion α", c.alpha, prompt: ""),
                       .variable("length", "α is for one unit of (optional)", none: "None: the same for every unit", numbers, c.length),
                       .note("α says how much units differ beyond the model: variance = mean + α × mean². For road segments it is often given for one mile or kilometre, and then the length belongs here. The app has no crash prediction models of its own.")]
            return .init(title: "What is usual for such units", fields: fields)
        }
        fields += [.note(c.source == .before
            ? "A negative binomial model is fitted to the periods before the start, of all units. The other units then show what changed for everybody after the start. Use this if the chosen units were picked from the same list, above all if every unit with a high count got the intervention."
            : "A negative binomial model is fitted to the units without the intervention."), .note("Tick what explains why some units have more events than others.")]
        fields += variables.filter(c.canExplain).flatMap { FormField.predictor($0, isOn: c.predictors.contains($0.id), reference: c.reference(of: $0), "x") }
        if c.source == .others { fields.append(.toggle("periods", "A level for every period, instead of one before and one after", c.hasPeriodLevels)) }
        fields += [.toggle("modelError", "Include the error of this model in the limits (recommended)", c.hasModelError),
                   .note("The usual method takes the model as exact. With few units behind it, its limits are then much too narrow.")]
        if c.source == .others {
            fields.append(.note("The other units should include some with counts as high as those of the chosen ones. If every unit with a high count got the intervention, the rest looks too safe, and the effect comes out too small. Then choose “All units before the start”."))
        }
        return .init(title: "What is usual for such units", fields: fields)
    }
}

/// The result of the choices, or what is still missing.
struct StudyResultView: Encodable {
    let canSave: Bool, cards: [CardView]
    private static let most = 25

    init(hint: String) { (canSave, cards) = (false, [CardView("Result", [.info("\(hint)")])]) }

    /// Counts without decimals.
    private static func number(_ x: Double) -> String { x == x.rounded() && abs(x) < 1e15 ? x.formatted(.number.precision(.fractionLength(0))) : Format.number(x) }

    init(_ s: CountStudy, showsAllUnits: Bool) {
        canSave = true
        let e = s.effect
        let parts: [PartView] = [
            .large("\(s.effectLine)"),
            .table("Effect", ["Estimate", "Std. error", "z", "p-value", "\(s.percent) low", "\(s.percent) high"], [
                .init(name: "Effect ratio", values: [Format.number(e.ratio), Format.number(e.standardError), Format.statistic(e.statistic), Format.p(e.pValue), Format.number(e.lower), Format.number(e.upper)], isStrong: e.pValue < 1 - s.form.confidence),
            ]),
            .note("An effect ratio of 0.80 means 20% fewer than expected. For crashes it is known as the crash modification factor (CMF)."), .note("\(s.assumption)"),
        ]
        var cards = [CardView("Effect of the intervention", parts + [s.driftLine.map { .note("\($0)") }].compactMap { $0 } + s.warningLines.map { .warning("\($0)") })]
        if s.periods.count > 1 { cards.append(CardView(ResultPlot.study(s))) }
        cards.append(CardView("Numbers behind it", [.table("Quantity", ["Value"], s.details.map { .init(name: $0.name, values: [Self.number($0.value)]) })]))
        if s.form.unit != nil { cards.append(Self.units(s, showsAllUnits)) }
        if let model = s.model {
            cards.append(CardView("\(s.modelTitle)", [
                .table(["Coefficient", "Std. error", "p-value"], model.coefficients.map { c in
                    .init(name: CountStudy.name(c), detail: c.reference.map { "compared with \($0)" }, values: [Format.number(c.value), Format.number(c.standardError), Format.p(c.pValue)], isStrong: c.pValue < 0.05)
                }),
                .note("Negative binomial, fitted to \(model.observations) rows. The standard errors allow for the rows of a unit being alike."),
            ]))
        }
        self.cards = cards
    }

    private static func units(_ s: CountStudy, _ showsAll: Bool) -> CardView {
        let isBayes = s.form.method == .empiricalBayes, shown = showsAll ? s.units : Array(s.units.prefix(most))
        return CardView("Units with the intervention", [
            .table("Unit", isBayes ? ["Before", "Model before", "Weight", "Expected before", "Expected after", "After"] : ["Before", "Expected after", "After"], shown.map { u in
                let more = isBayes ? [u.modelBefore, u.weight, u.estimate].map { $0.map(Format.number) ?? "" } : []
                return .init(name: u.name, values: [number(u.before)] + more + [Format.number(u.expected), number(u.after)])
            }),
            s.units.count > most ? .button("allUnits", showsAll ? "Show Fewer" : "Show All \(s.units.count) Units") : nil,
            isBayes ? .note("The expected number before lies between the count and the model. The weight is the share of the model: it is small where the model expects many events.") : nil,
        ])
    }
}
#endif
