#if os(Windows)
import Foundation
import OASData
import OASModels

private func text(_ x: LocalizedStringResource) -> String { String(localized: x).replacing("**", with: "") }

/// The Model screen: the groups of models, a card for each kind of choice, and the bar with the button.
struct ModelStateView: Encodable {
    struct Model: Encodable { let id: String, title: String, text: String, note: String, isStrong: Bool, isSelected: Bool }
    struct Group: Encodable { let id: String, title: String, color: String, names: String, isLocked: Bool, models: [Model]; var takesSeveral = true }
    let groups: [Group], hint: String, type: String?, hasOutcome: Bool, chosen: String, form: [FormSection], button: String, isReady: Bool, summary: String?, advice: String, error: String?

    @ScreenActor init(_ desk: ModelDesk, _ variables: [Variable]) {
        let draft = desk.draft, series = desk.series
        var groups = OutcomeType.allCases.map { type in
            let selected = type.families.filter(draft.families.contains)
            return Group(id: caseName(type), title: text(type.title), color: type.color.hex, names: (selected.isEmpty ? type.families : selected).map { text($0.title) }.formatted(.list(type: .and)),
                         isLocked: series.kind != nil || draft.type != nil && draft.type != type, models: type.families.map { f in
                Model(id: caseName(f), title: text(f.title), text: text(f.explanation), note: text(f.randomEffectsLabel), isStrong: f.offers(.mixed) || f.offers(.randomParameters), isSelected: draft.families.contains(f))
            })
        }
        groups.append(Group(id: "series", title: text(SeriesKind.groupTitle), color: SeriesKind.color.hex, names: (series.kind.map { [$0] } ?? SeriesKind.allCases).map { text($0.title) }.formatted(.list(type: .and)),
                            isLocked: draft.type != nil, models: SeriesKind.allCases.map { Model(id: "series.\($0)", title: text($0.title), text: text($0.short), note: text($0.purpose), isStrong: true, isSelected: series.kind == $0) }, takesSeveral: false))
        self.groups = groups
        error = desk.error
        if let kind = series.kind {
            let preview = desk.preview(variables), data = try? preview?.get()
            hint = "Select another model of this group to change it. To use another group, clear the selection first."
            (type, hasOutcome, chosen) = ("series", series.value != nil, text(kind.title))
            form = SeriesForm(draft: series, kind: kind, variables: variables, preview: preview).sections
            button = kind == .best ? "Compare 2 Models" : "Fit Model"
            (isReady, summary) = (data != nil && series.specifications(data) != nil, data.map { "\(text(kind.title)) for \($0.name), \($0.count) values" })
            advice = text(series.hint(preview))
            return
        }
        hint = draft.type == nil ? "Open a group, then select one model to fit or several to compare."
            : draft.type?.families.count == 1 ? "To use another group, clear the selection first." : "Select more models to compare them. To use another group, clear the selection first."
        (type, hasOutcome) = (draft.type.map(caseName), draft.outcome != nil)
        chosen = draft.type.map { t in t.families.filter(draft.families.contains).map { text($0.title) }.formatted(.list(type: .and)) } ?? ""
        form = draft.families.isEmpty ? [] : ModelForm(desk: desk, draft: draft, variables: variables).sections
        button = draft.isComparison ? "Compare \(draft.families.count) Models" : "Fit Model"
        (isReady, summary) = (!draft.families.isEmpty && draft.specification(variables) != nil, draft.families.isEmpty ? nil : draft.summary(variables))
        advice = draft.families.isEmpty ? "Choose a model first." : draft.missingChoice(variables).map(text) ?? "Rows with a missing value in any chosen variable are left out."
    }
}

/// The cards below the choice of models, in the order of the Mac app's ModelScreen.swift.
@ScreenActor
private struct ModelForm {
    let desk: ModelDesk, draft: ModelDraft, variables: [Variable]

    var sections: [FormSection] {
        [outcome, role, predictors, beforeAfter, interactions, second, cluster, random].compactMap { $0 }
    }

    // MARK: Parts

    private func note(_ x: LocalizedStringResource) -> FormField { .note(x) }
    private func warning(_ x: LocalizedStringResource) -> FormField { .warning(x) }
    private func button(_ id: String, _ title: String) -> FormField { .button(id, title) }
    private func pick(_ id: String, _ title: String, none: String, _ options: [Variable], _ value: Int?) -> FormField { .variable(id, title, none: none, options, value) }
    private func levels(_ id: String, _ title: String, _ variable: Int, _ value: String?) -> FormField { .level(id, title, of: variables[variable], value) }
    private func uses(_ needed: Int, _ word: String = "uses") -> String { needed > 1 ? "\(word) \(needed)" : "" }

    // MARK: Outcome

    private var outcome: FormSection {
        let suitable = variables.filter { ModelDraft.canBeOutcome($0, for: draft.family) }, family = draft.family
        guard !suitable.isEmpty else {
            return .init(title: "Outcome", fields: [note(family.isBinary ? "This sheet has no binary variable. If one should be binary, change its type on the Data Types screen."
                : family.isCategorical ? "This sheet has no categorical variable. If one should be categorical, such as a severity code, change its type on the Data Types screen."
                : "This sheet has no numeric variable. If one should be numeric, change its type on the Data Types screen.")])
        }
        var fields = [pick("outcome", "Variable", none: "Choose…", suitable, draft.outcome)]
        if let id = draft.outcome {
            if family.isBinary { fields.append(levels("event", "Predict the probability of", id, draft.event)) }
            if family.isOrdered {
                let names = variables[id].column.levels, isDone = draft.order.count == names.count
                fields.append(.init(id: "order", kind: .numberedChips, title: isDone ? "Order, from lowest to highest" : "Click the categories from lowest to highest", value: draft.order.compactMap { names.firstIndex(of: $0) }.map { "\($0)" }.joined(separator: ","),
                                    options: names.enumerated().map { .init(id: "\($0)", title: $1) }))
                if !draft.order.isEmpty { fields.append(button("orderAgain", "Start again")) }
            }
            if family.isMultinomial { fields.append(levels("base", "Compare other outcomes with", id, draft.baseOutcome(variables))) }
        }
        return .init(title: "Outcome", fields: fields)
    }

    /// The extra variable some models need: exposure or status.
    private var role: FormSection? {
        func candidates(_ kind: ColumnKind) -> [Variable] { variables.filter { $0.column.kind == kind && $0.id != draft.outcome } }
        if draft.family.isCount {
            return .init(title: "Exposure (optional)", fields: [pick("exposure", "Variable", none: "None", candidates(.numeric), draft.exposure),
                note("Such as time observed, area or population. The expected count is proportional to it, so results are rates.")])
        }
        guard draft.family.isSurvival else { return nil }
        return .init(title: "Did each duration end?", fields: [pick("status", "Variable", none: "All durations ended", candidates(.binary), draft.status)]
            + (draft.status.map { [levels("event", "Ended when the value is", $0, draft.event)] } ?? [])
            + [note("Durations still running when recording stopped are censored. They count as lasting at least that long.")])
    }

    // MARK: Variables

    private func rows(_ chosen: Set<Variable.ID>, _ prefix: String) -> [FormField] {
        variables.filter(draft.isAvailable).flatMap { FormField.predictor($0, isOn: chosen.contains($0.id), reference: draft.reference(of: $0), prefix) }
    }

    private var predictors: FormSection { .init(title: "Explanatory variables", fields: rows(draft.predictors, "x")) }

    private var second: FormSection? {
        let zeros = draft.families.contains(where: \.isZeroInflated), dispersion = draft.families.contains(.heterogeneousCMP)
        guard zeros || dispersion else { return nil }
        return .init(title: !dispersion ? "Variables for the extra zeros (optional)" : !zeros ? "Variables for the dispersion" : "Variables for the extra zeros and the dispersion", fields: [
            note(!dispersion ? "These explain why some rows are zero for a separate reason, such as places where the event cannot happen or goes unrecorded. With none chosen, that chance is the same in every row."
                : !zeros ? "These explain how much counts vary around their expected value. They can be the same variables as above."
                : "The zero-inflated models use these for the extra zeros, and heterogeneous CMP for the dispersion. They can be the same variables as above."),
        ] + rows(draft.secondPredictors, "z"))
    }

    private var interactions: FormSection? {
        guard draft.offersInteractions else { return nil }
        var fields = [note("Add one if the effect of a variable may depend on another, such as a treatment that works better for some people, or a change that is larger at treated sites.")]
        let chosen = variables.filter { draft.predictors.contains($0.id) }
        if draft.effects != .none { fields.append(note("Interactions are not available together with random effects yet.")) }
        else if chosen.count < 2 { fields.append(note("Choose at least two explanatory variables first.")) }
        else {
            for (i, pair) in draft.interactions.enumerated() { fields.append(button("pairRemove.\(i)", "Remove \(variables[pair.first].column.name) × \(variables[pair.second].column.name)")) }
            // A variable can have been removed from the model since it was picked.
            let a = desk.pair.first.flatMap { id in chosen.first { $0.id == id }?.id }, b = desk.pair.second.flatMap { id in chosen.first { $0.id == id && $0.id != a }?.id }
            fields.append(pick("pair1", "First variable", none: "Choose…", chosen, a))
            fields.append(pick("pair2", "× second variable", none: "Choose…", chosen.filter { $0.id != a }, b))
            var add = button("pairAdd", "Add")
            add.isOff = !draft.canPair(a, b)
            fields.append(add)
            if !draft.canPair(a, b), a != nil, b != nil { fields.append(note("This pair is in the model already.")) }
        }
        return .init(title: "Interactions (optional)", fields: fields)
    }

    private var cluster: FormSection? {
        guard draft.offersClusters else { return nil }
        var fields = [note("Choose a variable here if several rows come from the same place, person or other unit, such as a site seen in many months. The coefficients stay the same. The standard errors and p-values then allow for rows of one unit being alike.")]
        if draft.effects != .none { fields.append(note("Not needed with random effects, which allow for related rows in their own way.")) }
        else {
            fields.append(pick("cluster", "Rows are related within", none: "None: every row is independent", variables.filter(draft.canCluster), draft.cluster))
            if let id = draft.cluster {
                let count = Set(variables[id].column.levelIndices.compactMap(\.self)).count
                if count < Design.enoughClusters { fields.append(note("There are \(count) groups of related rows. With fewer than about \(Design.enoughClusters), the standard errors can be too small.")) }
            }
        }
        return .init(title: "Related rows (optional)", fields: fields)
    }

    // MARK: Before and after

    private var beforeAfter: FormSection? {
        guard draft.offersBeforeAfter else { return nil }
        var fields = [note("For an intervention that only some places, people or other units got. It compares how much they changed with how much the others changed over the same time. This is called a difference-in-differences.")]
        if draft.effects != .none { fields.append(note("Not available together with random effects.")) }
        else {
            fields.append(.toggle("ba", "Estimate the effect of an intervention", draft.chosenComparison != nil))
            if let c = draft.chosenComparison { fields += comparison(c) }
        }
        return .init(title: "Before and after with a comparison group (optional)", fields: fields)
    }

    private func comparison(_ c: BeforeAfterChoice) -> [FormField] {
        func free(_ isSuitable: (Variable) -> Bool) -> [Variable] { variables.filter { isSuitable($0) && $0.id != draft.outcome && $0.id != draft.exposure } }
        var fields = [pick("ba.group", "Which units get it", none: "Choose…", free { $0.column.kind == .binary }, c.group)]
        if let id = c.group { fields.append(levels("ba.treated", "Gets it when the value is", id, c.treated)) }
        fields.append(note("It has two values, and every row of a unit has the same one, also in the rows from before the start."))
        fields.append(pick("ba.time", "Time", none: "Choose…", free(BeforeAfterChoice.canBeTime), c.time))
        if let id = c.time {
            if variables[id].column.kind == .binary { fields.append(levels("ba.after", "After the start when the value is", id, c.after)) } else {
                fields.append(.start("ba.start", c.start, desk.startTimes(variables[id])))
            }
        }
        fields.append(pick("ba.unit", "Unit", none: "None: every row is another unit", free(ModelDraft.canBeCluster), c.unit))
        fields.append(note("The place, person or other unit that is seen again and again. The standard errors then allow for its rows being alike. You can change that under Related rows."))
        fields.append(.toggle("ba.periods", "A level for every period, instead of one before and one after", c.hasPeriodLevels))
        if draft.offersUnitLevels {
            var units = FormField.toggle("ba.units", "A level for every unit, instead of one for each group", c.hasUnitLevels)
            units.isOff = c.unit == nil && !c.hasUnitLevels
            fields.append(units)
        }
        return fields + [note("Add explanatory variables only if the intervention itself cannot have changed them.")]
    }

    // MARK: Random effects

    private var random: FormSection {
        var fields: [FormField] = [.init(id: "hasGroups", kind: .choice, title: "Do several rows come from the same person, place or other group?", value: desk.hasGroups.map { "\($0)" } ?? "",
                                         options: (desk.hasGroups == nil ? [.init(id: "", title: "Choose…")] : []) + [.init(id: "true", title: "Yes"), .init(id: "false", title: "No")])]
        if let has = desk.hasGroups {
            fields.append(note(has ? draft.hasInterceptOnly ? "Use a random intercept, and choose the variable that names the person, place or group. Rows of one group are alike, and ignoring that usually makes standard errors too small."
                    : "Use a random intercept, and choose the variable that names the person, place or group. Add random slopes only if the effect of a variable may differ between groups."
                : draft.supports(.randomParameters) ? "You need none. Choose random parameters only if you expect the effect of a variable to differ from row to row, and have many rows." : "You need none."))
            if draft.effects != (has ? .mixed : .none), draft.supports(has ? .mixed : .none) { fields.append(button("effectsAdvised", has ? "Use a Random Intercept" : "Use None")) }
        }
        fields.append(.init(id: "effects", kind: .radio, title: "Random effects", value: caseName(draft.effects), options: RandomEffects.allCases.map { e in
            let isAvailable = draft.supports(e), hasSlopes = !draft.hasInterceptOnly
            return .init(id: caseName(e), title: text(e.title(hasSlopes: hasSlopes)), help: isAvailable ? text(e.explanation(hasSlopes: hasSlopes)) : draft.isComparison ? "Not every selected model has this yet." : "Not available for this model yet.", isOff: !isAvailable)
        }))
        if draft.effects == .mixed { fields += mixed }
        if draft.effects == .randomParameters { fields += parameters }
        return .init(title: "Random effects (optional)", fields: fields)
    }

    /// Warns when few groups contain more than one value of a variable, because its random slope is then hard to estimate.
    private func variation(_ v: Variable, _ group: Int?, isPanel: Bool = false, enough: Int = 20) -> FormField? {
        guard let group else { return nil }
        let count = desk.groupsWith(v, variables[group])
        guard count < enough else { return nil }
        return warning(isPanel ? "\(v.column.name) varies within only \(count) units, so this is hard to estimate."
                       : count == 0 ? "\(v.column.name) never varies within a group, so its random slope is poorly identified."
                       : "\(v.column.name) varies within only \(count) groups. Fewer than \(enough) give an unreliable random slope.")
    }

    private var mixed: [FormField] {
        var fields = [pick("group", "Groups", none: "Choose…", variables.filter { [.numeric, .binary, .categorical].contains($0.column.kind) && $0.id != draft.outcome }, draft.group)]
        if draft.hasInterceptsByPart {
            fields += [.toggle("intercept", "Random intercept of the expected count", draft.hasRandomIntercept), .toggle("zeroIntercept", "Random intercept of the chance of an extra zero", draft.hasRandomZeroIntercept),
                       note("Tick the first if some groups have higher counts than others, and the second if some have more extra zeros. With both, the two are independent of each other, and a fit takes several times as long.")]
            if draft.isComparison { fields.append(note("What you choose for the extra zeros is used only by the zero-inflated models.")) }
        } else if draft.canHaveSlopes { fields.append(.toggle("intercept", "Random intercept", draft.hasRandomIntercept)) }
        if draft.families.contains(.cox) {
            fields.append(note(draft.isComparison ? "In the Cox model the random intercept is a shared frailty: durations of some groups end sooner than those of others. It has no random slopes, so they can be chosen only without it."
                : "In the Cox model the random intercept is a shared frailty: at any moment, durations of some groups are more likely to end than those of others, by the same factor for all rows of a group."))
        } else if draft.type == .duration, draft.hasRandomIntercept {
            fields.append(note("For durations the random intercept is a shared frailty on the log-time scale: all durations of a group are longer or shorter by the same factor."))
        }
        if draft.canHaveSlopes { fields += slopes }
        if draft.hasCategoryEffects { fields += categoryEffects }
        return fields
    }

    private var slopes: [FormField] {
        let most = ModelSpecification.mostRandomEffects, count = draft.randomEffectCount(variables)
        func choices(_ chosen: Set<Variable.ID>, isForZeros: Bool) -> [FormField] {
            variables.filter { chosen.contains($0.id) }.flatMap { v -> [FormField] in
                let isOn = (isForZeros ? draft.randomZeroSlopes : draft.randomSlopes).contains(v.id), needed = ModelDraft.randomEffects(of: v)
                var toggle = FormField.toggle("\(isForZeros ? "zslope" : "slope").\(v.id)", v.column.name, isOn)
                (toggle.detail, toggle.isOff) = (uses(needed), !isOn && count + needed > most)
                return [toggle] + (isOn ? [variation(v, draft.group, enough: isForZeros ? 50 : 20)].compactMap { $0 } : [])
            }
        }
        var fields: [FormField] = [.init(id: "", kind: .info, title: "Random slopes", value: "Effects that differ between groups")]
        if draft.predictors.isEmpty { fields.append(note("Choose explanatory variables first.")) } else {
            if draft.hasInterceptsByPart { fields.append(note("On the expected count")) }
            fields += choices(draft.predictors, isForZeros: false)
        }
        if draft.hasInterceptsByPart, !draft.secondPredictors.isEmpty {
            fields += [note("On the chance of an extra zero")] + choices(draft.secondPredictors, isForZeros: true) + [note("Data say little about which zeros are extra ones, so these need 50 or more groups.")]
        }
        fields.append(note("Up to \(most) random effects for each group, counting the intercept: \(count) chosen. A categorical variable uses one for each category except the reference. Data can rarely tell more apart."))
        if draft.family != .linear { fields.append(note("Each further random effect multiplies the calculation time.")) }
        if !draft.randomSlopes.isEmpty && !draft.hasRandomIntercept || !draft.randomZeroSlopes.isEmpty && !draft.hasRandomZeroIntercept {
            fields.append(warning("Without a random intercept, all groups are assumed to be equal where these variables are 0. That is seldom true."))
        }
        fields.append(correlated("correlates", "Random effects of a group are", count > 1 && draft.correlatesRandomEffects, isOff: count < 2))
        if draft.hasInterceptsByPart, count > 1 { fields.append(note("This holds within each part. Random effects of the expected count and of the extra zeros are always independent of each other.")) }
        fields.append(note(count < 2 ? "Correlation needs at least two random effects: tick a variable above, or the random intercept as well."
            : draft.correlatesRandomEffects ? "Groups with a higher intercept may also have stronger or weaker slopes. This is the usual choice."
            : "Simpler, but the results then depend on where each variable has its zero. Use it when the correlations cannot be estimated."))
        return fields
    }

    private func correlated(_ id: String, _ title: String, _ value: Bool, isOff: Bool) -> FormField {
        var field = FormField.choice(id, title, "\(value)", [("true", "Correlated"), ("false", "Independent")])
        field.isOff = isOff
        return field
    }

    /// Random intercepts and slopes of the multinomial models, where each outcome category but the base has its own.
    private var categoryEffects: [FormField] {
        let categories = draft.comparedCategories(variables), base = draft.baseOutcome(variables) ?? "", chosen = draft.randomCategoryEffects(variables)
        let most = ModelSpecification.mostRandomEffects, count = draft.randomEffectCount(variables)
        var fields = [note("What differs between groups, for each outcome category compared with \(base)")]
        func row(_ v: Variable?) -> [FormField] {
            let needed = v.map(ModelDraft.randomEffects) ?? 1, on = categories.indices.filter { chosen.contains(.init(variable: v?.id, category: categories[$0])) }
            return [.init(id: "cat.\(v.map { "\($0.id)" } ?? "c")", kind: .chips, title: (v?.column.name ?? "Intercept") + (needed > 1 ? " (each uses \(needed))" : ""), value: on.map { "\($0)" }.joined(separator: ","),
                          options: categories.enumerated().map { i, c in .init(id: "\(i)", title: c, isOff: !on.contains(i) && count + needed > most) })]
                + (on.isEmpty ? [] : [v.flatMap { variation($0, draft.group) }].compactMap { $0 })
        }
        if categories.isEmpty { fields.append(note("Choose an outcome to see its categories here.")) } else { fields += row(nil) + variables.filter { draft.predictors.contains($0.id) }.flatMap(row) }
        if draft.predictors.isEmpty { fields.append(note("Choose explanatory variables to see them here.")) }
        fields.append(note("Up to \(most) random effects for each group: \(count) chosen. A categorical variable uses one for each category except the reference. Each further one multiplies the calculation time."))
        if count >= most || categories.count > most { fields.append(note("To have more, choose Random parameters above, with the group as the panel variable. That allows up to \(ModelSpecification.mostRandomParameters).")) }
        fields += categories.filter { c in chosen.contains { $0.category == c && $0.variable != nil } && !chosen.contains(.init(variable: nil, category: c)) }
            .map { warning("Without a random intercept for \($0), all groups are assumed to be equal where its variables with random effects are 0. That is seldom true.") }
        fields.append(correlated("correlates", "Random effects of a group are", count > 1 && draft.correlatesRandomEffects, isOff: count < 2))
        fields.append(note(count < 2 ? "Correlation needs at least two random effects." : draft.correlatesRandomEffects ? "Groups in which one category is more common may also have more, or fewer, of another. This is the usual choice."
            : "Simpler, but the results then depend on the base category, and on where each variable has its zero."))
        if !chosen.isEmpty, !CategoryCoefficient.areFreeOfBase(chosen, categories: categories, areCorrelated: draft.correlatesRandomEffects) {
            fields.append(note("With these choices, the results depend on \(base) being the base. The same random effects in every category, correlated with each other, give the same model with any base."))
            if draft.sameEffects(variables) != nil { fields.append(button("catSame", "Use the Same Random Effects in Every Category, Correlated")) }
        }
        return fields
    }

    // MARK: Random parameters

    private func distribution(_ id: String, _ title: String, _ choices: [CoefficientDistribution], _ value: CoefficientDistribution?, isOff: Bool) -> FormField {
        var field = FormField.choice(id, title, value.map(caseName) ?? "", [("", "Fixed")] + choices.map { (caseName($0), text($0.title)) })
        field.isOff = isOff
        return field
    }

    private var parameters: [FormField] {
        let most = draft.mostRandomParameters, count = draft.randomParameterCount(variables), hasPanel = draft.panel != nil, correlated = draft.correlatedParameterCount(variables)
        let isCorrelated = draft.correlatesRandomParameters && correlated > 1, pairs = correlated * (correlated - 1) / 2
        let spreads = count + (isCorrelated ? pairs : 0), units = RandomParameterWarning.unitsPerSpread * spreads, isMultinomial = draft.family.isMultinomial
        var fields = [pick("panel", "Panel variable (optional)", none: "None: every row has its own coefficients", variables.filter { [.numeric, .binary, .categorical].contains($0.column.kind) && $0.id != draft.outcome }, draft.panel),
                      note("If the same person, site or household appears in several rows, choose the variable that names it. Those rows then share their coefficients.")]
        let free: [CoefficientDistribution] = [.normal, .uniform, .triangular]
        if isMultinomial { fields += categoryParameters(most, count, free) } else {
            fields.append(.init(id: "", kind: .info, title: "Coefficient of", value: "Differs between \(hasPanel ? "units" : "rows")"))
            fields.append(distribution("rp.c", "Constant", free, draft.randomConstant, isOff: false))
            for v in variables.filter({ draft.predictors.contains($0.id) }) {
                let needed = ModelDraft.randomEffects(of: v), chosen = draft.randomCoefficients[v.id]
                fields.append(distribution("rp.\(v.id)", v.column.name + (needed > 1 ? " (uses \(needed))" : ""), CoefficientDistribution.allCases, chosen, isOff: chosen == nil && count + needed > most))
                if chosen != nil, let w = variation(v, draft.panel, isPanel: true) { fields.append(w) }
            }
        }
        if draft.families.contains(where: \.isZeroInflated) {
            fields.append(note("In a zero-inflated model these are the coefficients of the expected count. Those of the extra zeros are the same for everyone. If groups may differ there too, choose Random intercept and slopes above."))
        }
        if draft.predictors.isEmpty { fields.append(note("Choose explanatory variables to see them here.")) }
        fields.append(note(hasPanel ? "Up to \(most) random parameters: \(count) chosen." : "Up to \(most) random parameters, or \(ModelSpecification.mostRandomParameters) with a panel variable: \(count) chosen."))
        if count > ModelSpecification.mostWithHaltonDraws {
            fields.append(warning(isCorrelated ? "A model with \(count) correlated random parameters has \(spreads) numbers to estimate for their spread. It needs about \(units.formatted()) units or more, and can take many minutes."
                : "A model with \(count) random parameters needs about \(units.formatted()) units or more, and can take several minutes. Leave coefficients fixed if you have no reason to expect a difference."))
        }
        fields.append(note("A categorical variable uses one for each category except the reference. A lognormal coefficient has the same sign for everyone; the others can be positive for some and negative for others."))
        fields.append(self.correlated("rpCorrelates", "Random parameters are", isCorrelated, isOff: correlated < 2))
        fields.append(note(correlated < 2 ? "Correlation needs at least two normal or lognormal coefficients."
            : isCorrelated ? "Those on whom one variable has a strong effect may also react more, or less, to another. The correlations to estimate (\(pairs) here) need a lot of data: with 100 units each can easily be off by 0.2. Only normal and lognormal coefficients are correlated."
            : isMultinomial ? "The coefficients vary separately. The results then depend on which category is the base."
            : "The coefficients vary separately. With a random constant, the results then depend on where each variable has its zero."))
        return fields + parameterWarnings(count, isCorrelated: isCorrelated) + draws(count)
    }

    private func parameterWarnings(_ count: Int, isCorrelated: Bool) -> [FormField] {
        guard draft.panel == nil else { return [] }
        var fields: [FormField] = []
        if isCorrelated { fields.append(warning("Without a panel variable, correlations are hard to estimate. The result may be very uncertain.")) }
        if draft.hasConstantWithoutPanel(variables) {
            fields.append(warning("Without a panel variable, random constants of a multinomial model cannot be estimated reliably, even from thousands of rows. Choose a panel variable, or leave the constants fixed."))
        } else if draft.family.isMultinomial, count > 0 {
            fields.append(warning("Without a panel variable, the spread of a coefficient is hard to estimate in a multinomial model and needs a large sample. Check the results with more draws."))
        }
        if draft.isRandomConstantBlocked {
            fields.append(warning(draft.families.contains(.negativeBinomialLindley)
                ? "Without a panel variable, a random constant cannot be told apart from the two terms for extra variation that a negative binomial–Lindley model already has. Choose Fixed, or a panel variable."
                : "Without a panel variable, a normal constant cannot be told apart from the error of a linear, probit, ordered probit or log-normal model. Choose Fixed, or a panel variable."))
        } else if draft.randomConstant != nil, draft.families.contains(where: \.absorbsRandomConstant) {
            fields.append(warning("Without a panel variable, a random constant is hard to tell apart from the variation these models already have. The result may be very uncertain."))
        }
        if draft.families.contains(.linear), draft.randomCoefficients.keys.contains(where: { variables[$0].column.levels.count > 2 }) {
            fields.append(warning("Without a panel variable, a random coefficient in linear regression shows only in an error that grows with the variable. Other causes of such an error look the same, so choose a panel variable if you have one."))
        }
        let chosen = draft.family.isMultinomial ? Set(draft.randomCategoryCoefficients(variables).keys.compactMap(\.variable)) : Set(draft.randomCoefficients.keys)
        let twoValued = variables.filter { chosen.contains($0.id) && $0.column.levels.count <= 2 }.map(\.column.name)
        if !twoValued.isEmpty { fields.append(warning("Without a panel variable, the random coefficient of a variable with two values is hard to estimate: \(twoValued.formatted(.list(type: .and))).")) }
        return fields
    }

    private func draws(_ count: Int) -> [FormField] {
        let needsPlaced = draft.needsPlacedDraws(variables), kind = draft.drawKind(variables), unit = draft.panel == nil ? "row" : "unit", range = ModelSpecification.drawRange
        var choice = FormField.choice("drawKind", "Draws are", caseName(kind), [("halton", "Halton"), ("placed", "Placed")])
        choice.isOff = needsPlaced
        var fields = [choice]
        if needsPlaced { fields.append(note(draft.families.contains(.linear) ? "Linear regression always uses placed draws. Halton draws are not precise enough for it." : "More than \(ModelSpecification.mostWithHaltonDraws) random parameters need placed draws.")) }
        if kind == .placed {
            fields.append(.choice("placed", "Placed draws for each \(unit)", "\(draft.placedDraws(variables))", ModelSpecification.placedDraws.map { ("\($0)", $0.formatted()) }))
            fields.append(note("Placed draws lie mostly where they fit the data of each \(unit), so far fewer are needed. \(draft.startsPlaced && count <= ModelSpecification.mostWithHaltonDraws ? "512" : "1,024") is usually enough. The same choices always give the same results."))
        } else {
            let common = [200, 500, 1000, 2000, 3000, 5000], isCommon = common.contains(draft.haltonDraws)
            fields.append(.number("halton", "Halton draws for each \(unit)", draft.haltonDraws == 0 ? nil : Double(draft.haltonDraws), prompt: ""))
            fields.append(.choice("haltonCommon", "Common numbers", isCommon ? "\(draft.haltonDraws)" : "", (isCommon ? [] : [("", "Choose…")]) + common.map { ("\($0)", $0.formatted()) }))
            if !range.contains(draft.haltonDraws) { fields.append(warning("Enter a whole number from \(range.lowerBound) to \(range.upperBound).")) }
            fields.append(note("More draws are more precise and take longer. 500 is often enough, but counts, durations and units with many rows can need 2,000 or more, or placed draws. The results say so if too few draws fit the data. The same choices always give the same results, but sorting the file differently changes them slightly."))
        }
        return fields
    }

    /// A multinomial model has a coefficient of every variable for each outcome category but the base, and each can be random.
    private func categoryParameters(_ most: Int, _ count: Int, _ free: [CoefficientDistribution]) -> [FormField] {
        let categories = draft.comparedCategories(variables), base = draft.baseOutcome(variables) ?? "", chosen = draft.randomCategoryCoefficients(variables)
        guard !categories.isEmpty else { return [note("Choose an outcome to see its categories here.")] }
        func row(_ v: Variable?) -> [FormField] {
            let needed = v.map(ModelDraft.randomEffects) ?? 1, name = v?.column.name ?? "Constant"
            let fields = categories.enumerated().map { i, c in
                let value = chosen[.init(variable: v?.id, category: c)]
                return distribution("rpc.\(v.map { "\($0.id)" } ?? "c").\(i)", "\(name), \(c)" + (needed > 1 ? " (uses \(needed))" : ""), v == nil ? free : CoefficientDistribution.allCases, value,
                                    isOff: value == nil && (count + needed > most || v == nil && draft.panel == nil))
            }
            let isAnyRandom = categories.contains { chosen[.init(variable: v?.id, category: $0)] != nil }
            return fields + (isAnyRandom ? [v.flatMap { variation($0, draft.panel, isPanel: true) }].compactMap { $0 } : [])
        }
        var fields = row(nil) + variables.filter { draft.predictors.contains($0.id) }.flatMap(row)
        fields.append(note("Each choice is for one outcome category compared with \(base). Its coefficients are learned mostly from the rows with that outcome, so a rare one needs more data."))
        if draft.panel == nil { fields.append(note("Random constants need a panel variable. Without one, even thousands of rows cannot tell how much they differ.")) }
        let isFree = categories.count == 1 || chosen.values.allSatisfy { $0 == .normal } && CategoryCoefficient.areFreeOfBase(chosen.keys, categories: categories, areCorrelated: draft.correlatesRandomParameters)
        if !chosen.isEmpty, !isFree {
            fields.append(note("With these choices, the results depend on \(base) being the base. Normal coefficients in every category, correlated with each other, give the same model with any base."))
            if categories.count > 1, draft.sameParameters(variables) != nil { fields.append(button("rpcSame", "Make Them Normal in Every Category and Correlated")) }
        }
        return fields
    }
}

private extension ModelDraft {
    /// The same random effects in a model that does not depend on the base, if the limit allows it.
    func sameEffects(_ variables: [Variable]) -> ModelDraft? {
        var new = self
        let categories = comparedCategories(variables)
        new.setRandomEffects(Set(randomCategoryEffects(variables).flatMap { key in categories.map { CategoryCoefficient(variable: key.variable, category: $0) } }))
        new.correlatesRandomEffects = true
        return new.randomEffectCount(variables) <= ModelSpecification.mostRandomEffects ? new : nil
    }

    func sameParameters(_ variables: [Variable]) -> ModelDraft? {
        var new = self
        for variable in Set(randomCategoryCoefficients(variables).keys.map(\.variable)) { for c in comparedCategories(variables) { new.setRandomCoefficient(.normal, of: .init(variable: variable, category: c)) } }
        new.correlatesRandomParameters = true
        return new.randomParameterCount(variables) <= new.mostRandomParameters ? new : nil
    }

    /// A variable can have only one of the three roles, so a new role ends the old one.
    mutating func changeComparison(_ edit: (inout BeforeAfterChoice) -> Void) {
        let old = chosenComparison ?? BeforeAfterChoice()
        var new = old
        edit(&new)
        for id in [new.group != old.group ? new.group : nil, new.time != old.time ? new.time : nil, new.unit != old.unit ? new.unit : nil].compactMap({ $0 }) {
            if new.group == id, old.group == id { (new.group, new.treated) = (nil, nil) }
            if new.time == id, old.time == id { (new.time, new.start, new.after) = (nil, nil, nil) }
            if new.unit == id, old.unit == id { new.unit = nil }
        }
        setComparison(new)
    }
}

extension ModelDesk {
    /// A choice on the Model screen.
    func set(_ field: String, _ value: String, _ variables: [Variable]) {
        forgetError()
        let parts = field.split(separator: ".").map(String.init), variable = Int(value).flatMap { variables.indices.contains($0) ? variables[$0] : nil }, isOn = value == "true"
        let own = parts.count > 1 ? Int(parts[1]).flatMap { variables.indices.contains($0) ? variables[$0] : nil } : nil
        func obvious(_ v: Variable?, _ words: [String]) -> String? { v?.column.levels.first { words.contains($0.lowercased()) } }
        let chosenLevels = value.split(separator: ",").compactMap { Int($0) }
        switch parts.first ?? "" {
        case "s": series.set(String(field.dropFirst(2)), value, variables, try? preview(variables)?.get())
        case "family" where value.hasPrefix("series."):
            let kind: SeriesKind? = named(String(value.dropFirst(7)))
            series.kind = series.kind == kind ? nil : kind
            series.makeSuitable(variables)
        // From the Before and After screen.
        case "interrupted":
            draft.clearModels()
            series.kind = .interrupted
            series.makeSuitable(variables)
        case "family": if let f: ModelFamily = named(value) { draft.toggle(f, variables) }
        case "all": if let t: OutcomeType = named(value) { draft.selectAll(t, variables) }
        case "clear": draft.clearModels(); series.kind = nil
        // Difference-in-differences, from the Before and After screen.
        case "differences": if let f: ModelFamily = named(value) {
            series.kind = nil
            if draft.families != [f] { draft.clearModels(); draft.toggle(f, variables) }
            draft.setEffects(.none)
            if draft.chosenComparison == nil { draft.setComparison(BeforeAfterChoice()) }
        }
        // Choosing the same one again would clear the order of its categories.
        case "outcome": if draft.outcome != variable?.id { draft.setOutcome(variable) }
        case "event": draft.event = value.isEmpty ? nil : value
        case "order": if let id = draft.outcome { let names = variables[id].column.levels; draft.order = chosenLevels.filter(names.indices.contains).map { names[$0] } }
        case "orderAgain": draft.order = []
        case "base": draft.chosenBase = value
        case "exposure": draft.setExposure(variable)
        case "status": draft.setStatus(variable)
        case "x": if let own, draft.predictors.contains(own.id) != isOn { draft.toggle(own) }
        case "z": if let own, draft.secondPredictors.contains(own.id) != isOn { draft.toggleSecond(own) }
        case "xref", "zref": if let own { draft.references[own.id] = value }
        case "pair1": pair.first = variable?.id
        case "pair2": pair.second = variable?.id
        case "pairAdd":
            if let a = pair.first, let b = pair.second, draft.canPair(a, b) { draft.addInteraction(a, b) }
            pair = (nil, nil)
        case "pairRemove": if parts.count > 1, let i = Int(parts[1]), draft.interactions.indices.contains(i) { draft.removeInteraction(draft.interactions[i]) }
        case "cluster": draft.setCluster(variable)
        case "ba" where parts.count == 1: draft.setComparison(isOn ? BeforeAfterChoice() : nil)
        case "ba":
            draft.changeComparison { c in
                switch parts[1] {
                // Suggest the value only where the coding makes it obvious.
                case "group": (c.group, c.treated) = (variable?.id, obvious(variable, ["1", "yes", "true"]))
                case "treated": c.treated = value
                case "time": (c.time, c.start, c.after) = (variable?.id, nil, variable?.column.kind != .binary ? nil : obvious(variable, ["after", "1", "yes", "true"]))
                case "after": c.after = value
                case "start": c.start = Double(value)
                case "unit": c.unit = variable?.id
                case "periods": c.hasPeriodLevels = isOn
                default: c.hasUnitLevels = isOn
                }
            }
        case "hasGroups": hasGroups = value.isEmpty ? nil : isOn
        case "effectsAdvised": if let hasGroups { draft.setEffects(hasGroups ? .mixed : .none) }
        case "effects": if let e: RandomEffects = named(value), draft.supports(e) { draft.setEffects(e) }
        case "group": draft.setGroup(variable)
        case "intercept": draft.hasRandomIntercept = isOn
        case "zeroIntercept": draft.hasRandomZeroIntercept = isOn
        case "slope": if let own, draft.randomSlopes.contains(own.id) != isOn { draft.toggleSlope(own) }
        case "zslope": if let own, draft.randomZeroSlopes.contains(own.id) != isOn { draft.toggleZeroSlope(own) }
        case "correlates": draft.correlatesRandomEffects = isOn
        case "cat" where parts.count > 1:
            let categories = draft.comparedCategories(variables), id = own?.id, old = draft
            draft.setRandomEffects(draft.randomCategoryEffects(variables).filter { $0.variable != id }.union(chosenLevels.filter(categories.indices.contains).map { CategoryCoefficient(variable: id, category: categories[$0]) }))
            if draft.randomEffectCount(variables) > max(ModelSpecification.mostRandomEffects, old.randomEffectCount(variables)) { draft = old }
        case "catSame": draft = draft.sameEffects(variables) ?? draft
        case "panel": draft.setPanel(variable)
        case "rp" where parts.count > 1: if let own { draft.setRandomCoefficient(named(value), of: own) } else { draft.randomConstant = named(value) }
        case "rpc" where parts.count > 2:
            let categories = draft.comparedCategories(variables)
            if let i = Int(parts[2]), categories.indices.contains(i) { draft.setRandomCoefficient(named(value), of: CategoryCoefficient(variable: own?.id, category: categories[i])) }
        case "rpcSame": draft = draft.sameParameters(variables) ?? draft
        case "rpCorrelates": draft.correlatesRandomParameters = isOn
        case "drawKind": draft.prefersPlacedDraws = value == "placed"
        case "placed": draft.chosenPlacedDraws = Int(value)
        case "halton", "haltonCommon": draft.haltonDraws = Double(value).map { Int(min(999_999, max(0, $0))) } ?? 0
        default: break
        }
    }
}
#endif
