import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The choices for a difference-in-differences, some of which can still be open.
struct BeforeAfterChoice: Equatable {
    var group: Variable.ID?, treated: String?
    var time: Variable.ID?
    /// The first time with the intervention, or the value that means after.
    var start: Double?, after: String?
    var unit: Variable.ID?
    var hasPeriodLevels = false
    var hasUnitLevels = false

    static func canBeTime(_ variable: Variable) -> Bool { [.date, .numeric, .binary].contains(variable.column.kind) }

    mutating func remove(_ id: Variable.ID) {
        if group == id { (group, treated) = (nil, nil) }
        if time == id { (time, start, after) = (nil, nil, nil) }
        if unit == id { unit = nil }
    }

    func form(hasUnitLevels offers: Bool) -> BeforeAfterForm? {
        guard let group, let treated, let time else { return nil }
        var form = BeforeAfterForm(group: group, treated: treated, time: time)
        (form.start, form.after, form.unit, form.hasPeriodEffects, form.hasUnitEffects) = (start, after, unit, hasPeriodLevels, hasUnitLevels && offers)
        return form
    }
}

/// The choices on the Model screen, kept while the user moves between screens.
struct ModelDraft: Equatable {
    /// The selected models, all from one group. One is fitted; several are compared.
    private(set) var families: Set<ModelFamily> = []
    /// The selected model that needs the most choices. The screen asks for what it needs.
    private(set) var family = ModelFamily.linear
    private(set) var outcome: Variable.ID?
    /// Binary models: the outcome value to predict. Survival models: the status that means "ended".
    var event: String?
    /// Ordered models: the categories the user has placed so far, from lowest to highest.
    var order: [String] = []
    var chosenBase: String?
    private(set) var status: Variable.ID?
    /// Random effects added to the selected models.
    private(set) var effects = RandomEffects.none
    var hasRandomIntercept = true
    /// Zero-inflated models: whether the groups also differ in the chance of an extra zero.
    var hasRandomZeroIntercept = false
    var correlatesRandomEffects = true
    /// Variables whose effect differs between groups. Only those that are also explanatory variables count.
    private var slopes: Set<Variable.ID> = [], zeroSlopes: Set<Variable.ID> = []
    /// The same for the multinomial models, by outcome category. Nil until the user changes the suggested ones.
    private var categoryEffects: Set<CategoryCoefficient>?
    private(set) var group: Variable.ID?
    /// Random parameters: the coefficients that differ between rows, the rows that share them, and the number of draws.
    var randomConstant: CoefficientDistribution?
    private var distributions: [Variable.ID: CoefficientDistribution] = [:]
    /// The same for the multinomial models, where every category but the base has coefficients of its own.
    private var categoryDistributions: [CategoryCoefficient: CoefficientDistribution] = [:]
    var correlatesRandomParameters = false
    private(set) var panel: Variable.ID?
    /// Each kind keeps its own number of draws. More random parameters than Halton draws allow always use placed ones.
    var haltonDraws = 500
    /// Nil until the user chooses.
    var chosenPlacedDraws: Int?, prefersPlacedDraws: Bool?
    /// These models need far more Halton draws than others, so they start with placed ones. Docs/Maths.md, sections 16, 18, 19 and 21.
    var startsPlaced: Bool { families.contains { $0.isZeroInflated || $0.isCMP || $0 == .negativeBinomialLindley || $0 == .linear } }
    /// Halton draws are not offered for a linear model, or for many random parameters.
    func needsPlacedDraws(_ variables: [Variable]) -> Bool { families.contains(.linear) || randomParameterCount(variables) > ModelSpecification.mostWithHaltonDraws }
    func drawKind(_ variables: [Variable]) -> DrawKind {
        prefersPlacedDraws ?? startsPlaced || needsPlacedDraws(variables) ? .placed : .halton
    }
    func placedDraws(_ variables: [Variable]) -> Int {
        chosenPlacedDraws ?? (startsPlaced && randomParameterCount(variables) <= ModelSpecification.mostWithHaltonDraws ? 512 : 1024)
    }
    func draws(_ variables: [Variable]) -> Int { drawKind(variables) == .placed ? placedDraws(variables) : haltonDraws }
    /// The most random parameters with the choices made so far.
    var mostRandomParameters: Int { panel == nil ? ModelSpecification.mostWithHaltonDraws : ModelSpecification.mostRandomParameters }
    private(set) var exposure: Variable.ID?
    private(set) var predictors: Set<Variable.ID> = []
    /// Variables of the second part: for the chance of an extra zero, or for the dispersion.
    private(set) var secondPredictors: Set<Variable.ID> = []
    var references: [Variable.ID: String] = [:]

    /// Pairs of variables that the user wants to multiply. Only those of explanatory variables count.
    private var pairs: [Interaction] = []
    /// Every selected model can have interactions.
    var offersInteractions: Bool { families.allSatisfy(\.supportsInteractions) }
    var interactions: [Interaction] {
        offersInteractions && effects == .none ? pairs.filter { predictors.contains($0.first) && predictors.contains($0.second) } : []
    }

    /// Whether the two can be added: two different variables that are not paired yet.
    func canPair(_ first: Variable.ID?, _ second: Variable.ID?) -> Bool {
        guard let first, let second, first != second else { return false }
        return !interactions.contains { $0.contains(first) && $0.contains(second) }
    }

    mutating func addInteraction(_ first: Variable.ID, _ second: Variable.ID) {
        pairs.removeAll { $0.contains(first) && $0.contains(second) }
        pairs.append(Interaction(first, second))
    }

    mutating func removeInteraction(_ interaction: Interaction) { pairs.removeAll { $0 == interaction } }

    /// The variable whose values mark rows that are related, for standard errors that allow for it.
    private var chosenCluster: Variable.ID?
    /// Every selected model can have such standard errors. Random effects allow for related rows in their own way.
    var offersClusters: Bool { families.allSatisfy(\.supportsClusters) }
    var cluster: Variable.ID? { offersClusters && effects == .none ? chosenCluster : nil }

    static func canBeCluster(_ variable: Variable) -> Bool { [.numeric, .binary, .categorical].contains(variable.column.kind) }

    /// The outcome and the exposure cannot also say which rows are related.
    func canCluster(_ variable: Variable) -> Bool { Self.canBeCluster(variable) && variable.id != outcome && variable.id != exposure }

    mutating func setCluster(_ variable: Variable?) { chosenCluster = variable?.id }

    /// Before and after with a comparison group. Nil until the user asks for it.
    private(set) var chosenComparison: BeforeAfterChoice?
    /// Every selected model can have it, without random effects.
    var offersBeforeAfter: Bool { families.allSatisfy(\.supportsBeforeAfter) }
    var beforeAfter: BeforeAfterChoice? { offersBeforeAfter && effects == .none ? chosenComparison : nil }
    var offersUnitLevels: Bool { families.allSatisfy(\.supportsUnitEffects) }

    /// The unit also marks the related rows, unless the user has chosen something else for them.
    mutating func setComparison(_ new: BeforeAfterChoice?) {
        if new?.unit != chosenComparison?.unit, chosenCluster == nil || chosenCluster == chosenComparison?.unit { chosenCluster = new?.unit }
        chosenComparison = new
        removeSpecial()
    }

    static func canBeOutcome(_ variable: Variable, for family: ModelFamily) -> Bool {
        variable.column.kind == (family.isBinary ? .binary : family.isCategorical ? .categorical : .numeric)
    }

    static func canBePredictor(_ variable: Variable) -> Bool {
        [.numeric, .binary, .categorical].contains(variable.column.kind)
    }

    /// Columns with a role of their own, which cannot also be explanatory variables.
    private var special: Set<Variable.ID> { Set([outcome, status, group, panel, exposure, beforeAfter?.group, beforeAfter?.time, beforeAfter?.unit].compactMap { $0 }) }

    func isAvailable(_ variable: Variable) -> Bool {
        Self.canBePredictor(variable) && !special.contains(variable.id)
    }

    /// Whether every selected model can have these effects.
    func supports(_ effects: RandomEffects) -> Bool { families.allSatisfy { $0.offers(effects) } }

    /// The models need a variable that says which group each row belongs to.
    var usesGroups: Bool { effects == .mixed }

    /// The selected models can have slopes that differ between groups.
    var canHaveSlopes: Bool { usesGroups && !family.isMultinomial && families.allSatisfy(\.offersSlopes) }

    /// One of the selected models can have a random intercept but no slopes.
    var hasInterceptOnly: Bool { families.contains { $0.offers(.mixed) && !$0.offersSlopes } }

    /// In the zero-inflated models, groups can differ in the expected count, in the chance of an extra zero, or in both.
    var hasInterceptsByPart: Bool { family.isZeroInflated && effects == .mixed }

    /// In the multinomial models, the intercept and the effects of each outcome category can differ between groups.
    var hasCategoryEffects: Bool { family.isMultinomial && effects == .mixed }

    /// What differs between groups, for categories that are compared with the base and variables that are chosen.
    /// Until the user changes it, this is the intercept of every category, which gives the same model with any base.
    func randomCategoryEffects(_ variables: [Variable]) -> Set<CategoryCoefficient> {
        let categories = comparedCategories(variables)
        guard let categoryEffects else {
            return categories.count > ModelSpecification.mostRandomEffects ? [] : Set(categories.map { CategoryCoefficient(variable: nil, category: $0) })
        }
        return categoryEffects.filter { key in categories.contains(key.category) && key.variable.map(predictors.contains) ?? true }
    }

    mutating func setRandomEffects(_ new: Set<CategoryCoefficient>) { categoryEffects = new }

    var randomSlopes: Set<Variable.ID> { canHaveSlopes ? slopes.intersection(predictors) : [] }
    /// Random slopes of the chance of an extra zero.
    var randomZeroSlopes: Set<Variable.ID> { hasInterceptsByPart ? zeroSlopes.intersection(secondPredictors) : [] }

    /// How many random effects a variable needs: one for each category but the reference.
    static func randomEffects(of variable: Variable) -> Int {
        variable.column.kind == .numeric ? 1 : max(1, variable.column.levels.count - 1)
    }

    /// The random effects of each group with the current choices.
    func randomEffectCount(_ variables: [Variable]) -> Int {
        if hasCategoryEffects { return randomCategoryEffects(variables).reduce(0) { $0 + ($1.variable.map { Self.randomEffects(of: variables[$0]) } ?? 1) } }
        return (hasRandomIntercept ? 1 : 0) + (hasInterceptsByPart && hasRandomZeroIntercept ? 1 : 0)
            + [randomSlopes, randomZeroSlopes].joined().reduce(0) { $0 + Self.randomEffects(of: variables[$1]) }
    }

    mutating func toggleSlope(_ variable: Variable) {
        if slopes.remove(variable.id) == nil { slopes.insert(variable.id) }
    }

    mutating func toggleZeroSlope(_ variable: Variable) {
        if zeroSlopes.remove(variable.id) == nil { zeroSlopes.insert(variable.id) }
    }

    /// Only variables that are also explanatory variables count.
    var randomCoefficients: [Variable.ID: CoefficientDistribution] { distributions.filter { predictors.contains($0.key) } }

    /// Every outcome category but the base.
    func comparedCategories(_ variables: [Variable]) -> [String] {
        guard family.isMultinomial, let outcome else { return [] }
        let base = baseOutcome(variables)
        return variables[outcome].column.levels.filter { $0 != base }
    }

    /// Only those of explanatory variables and of categories that are compared with the base count.
    func randomCategoryCoefficients(_ variables: [Variable]) -> [CategoryCoefficient: CoefficientDistribution] {
        let categories = Set(comparedCategories(variables))
        return categoryDistributions.filter { key, _ in categories.contains(key.category) && key.variable.map(predictors.contains) ?? true }
    }

    mutating func setRandomCoefficient(_ distribution: CoefficientDistribution?, of coefficient: CategoryCoefficient) {
        categoryDistributions[coefficient] = distribution
    }

    /// Random constants of the multinomial models cannot be estimated without a panel variable. Docs/Maths.md, section 7.
    func hasConstantWithoutPanel(_ variables: [Variable]) -> Bool {
        panel == nil && randomCategoryCoefficients(variables).keys.contains { $0.variable == nil }
    }

    private func count(_ coefficients: [CategoryCoefficient: CoefficientDistribution], _ variables: [Variable]) -> Int {
        coefficients.keys.reduce(0) { $0 + ($1.variable.map { Self.randomEffects(of: variables[$0]) } ?? 1) }
    }

    func randomParameterCount(_ variables: [Variable]) -> Int {
        if family.isMultinomial { return count(randomCategoryCoefficients(variables), variables) }
        return (randomConstant == nil ? 0 : 1) + randomCoefficients.keys.reduce(0) { $0 + Self.randomEffects(of: variables[$1]) }
    }

    /// How many of them can be correlated with each other.
    func correlatedParameterCount(_ variables: [Variable]) -> Int {
        if family.isMultinomial { return count(randomCategoryCoefficients(variables).filter(\.value.canBeCorrelated), variables) }
        return (randomConstant?.canBeCorrelated == true ? 1 : 0)
            + randomCoefficients.filter(\.value.canBeCorrelated).keys.reduce(0) { $0 + Self.randomEffects(of: variables[$1]) }
    }

    /// A normal constant cannot be told apart from a normal error without a panel variable.
    var isRandomConstantBlocked: Bool {
        effects == .randomParameters && panel == nil
            && (randomConstant == .normal && families.contains(where: \.hasNormalError) || randomConstant != nil && families.contains(.negativeBinomialLindley))
    }

    mutating func setRandomCoefficient(_ distribution: CoefficientDistribution?, of variable: Variable) { distributions[variable.id] = distribution }

    mutating func setPanel(_ variable: Variable?) {
        panel = variable?.id
        removeSpecial()
    }

    /// The group of the selected models.
    var type: OutcomeType? { OutcomeType.allCases.first { !families.isDisjoint(with: $0.families) } }

    var isComparison: Bool { families.count > 1 }

    /// Does nothing if a model of another group is selected.
    mutating func toggle(_ model: ModelFamily, _ variables: [Variable]) {
        if families.remove(model) == nil {
            guard type?.families.contains(model) ?? true else { return }
            families.insert(model)
        }
        updateFamily(variables)
    }

    mutating func selectAll(_ type: OutcomeType, _ variables: [Variable]) {
        families = Set(type.families)
        updateFamily(variables)
    }

    mutating func clearModels() { families = [] }

    private mutating func updateFamily(_ variables: [Variable]) {
        let demanding = [ModelFamily.heterogeneousCMP, .zeroInflatedNegativeBinomial, .zeroInflatedPoisson]
        guard let new = (demanding + (type?.families ?? [])).first(where: families.contains) else { return }
        family = new
        if !new.isSurvival { status = nil }
        if !supports(effects) { effects = .none }
        if !usesGroups { group = nil }
        if effects != .randomParameters { panel = nil }
        if !new.isCount { exposure = nil }
        if !new.isBinary, status == nil { event = nil }
        removeUnsuitable(variables)
        if new.isBinary, event == nil, let outcome { event = Self.obviousEvent(variables[outcome]) }
    }

    /// The models to compare with the current choices. Nil until everything needed has been chosen.
    func comparison(_ variables: [Variable]) -> [ModelSpecification]? {
        guard isComparison, let type, let base = specification(variables) else { return nil }
        return ModelComparison.specifications(base, families: type.families.filter(families.contains))
    }

    mutating func setOutcome(_ variable: Variable?) {
        outcome = variable?.id
        order = []
        chosenBase = nil
        categoryDistributions = [:]
        categoryEffects = nil
        // Suggest the event only where the coding makes it obvious.
        if !family.isSurvival { event = family.isBinary ? variable.flatMap(Self.obviousEvent) : nil }
        if let id = outcome {
            if status == id { setStatus(nil) }
            if group == id { group = nil }
            if panel == id { panel = nil }
            if exposure == id { exposure = nil }
            chosenComparison?.remove(id)
        }
        removeSpecial()
    }

    mutating func setStatus(_ variable: Variable?) {
        status = variable?.id
        event = variable.flatMap(Self.obviousEvent)
        removeSpecial()
    }

    mutating func setEffects(_ new: RandomEffects) {
        effects = new
        if !usesGroups { group = nil }
        if new != .randomParameters { panel = nil }
        removeSpecial()
    }

    mutating func setGroup(_ variable: Variable?) {
        group = variable?.id
        removeSpecial()
    }

    mutating func setExposure(_ variable: Variable?) {
        exposure = variable?.id
        if let exposure { chosenComparison?.remove(exposure) }
        removeSpecial()
    }

    private mutating func removeSpecial() {
        predictors.subtract(special)
        if let id = chosenCluster, id == outcome || id == exposure { chosenCluster = nil }
        secondPredictors.subtract(special)
    }

    private static func obviousEvent(_ variable: Variable) -> String? {
        variable.column.levels.first { ["1", "yes", "true"].contains($0.lowercased()) }
    }

    mutating func toggle(_ variable: Variable) {
        if predictors.remove(variable.id) == nil { predictors.insert(variable.id) }
    }

    mutating func toggleSecond(_ variable: Variable) {
        if secondPredictors.remove(variable.id) == nil { secondPredictors.insert(variable.id) }
    }

    /// Drops choices that no longer fit after a type or model change.
    mutating func removeUnsuitable(_ variables: [Variable]) {
        if let id = outcome, !Self.canBeOutcome(variables[id], for: family) { setOutcome(nil) }
        if let id = status, variables[id].column.kind != .binary { setStatus(nil) }
        if let id = exposure, variables[id].column.kind != .numeric { exposure = nil }
        if let id = chosenCluster, !Self.canBeCluster(variables[id]) { chosenCluster = nil }
        if let c = chosenComparison {
            if let id = c.group, variables[id].column.kind != .binary { chosenComparison?.remove(id) }
            if let id = c.time, !BeforeAfterChoice.canBeTime(variables[id]) { chosenComparison?.remove(id) }
            if let id = c.unit, !Self.canBeCluster(variables[id]) { chosenComparison?.remove(id) }
            if let id = c.time, variables[id].column.kind == .binary ? c.after.map(variables[id].column.levels.contains) != true : c.after != nil {
                chosenComparison?.start = nil
                chosenComparison?.after = nil
            }
        }
        predictors = predictors.filter { Self.canBePredictor(variables[$0]) }
        secondPredictors = secondPredictors.filter { Self.canBePredictor(variables[$0]) }
    }

    /// The first category unless the user picked another. It is always shown on screen.
    func reference(of variable: Variable) -> String? {
        guard variable.column.kind != .numeric else { return nil }
        return references[variable.id] ?? variable.column.levels.first
    }

    func baseOutcome(_ variables: [Variable]) -> String? {
        guard family.isMultinomial, let outcome else { return nil }
        return chosenBase ?? variables[outcome].column.levels.first
    }

    /// What is still missing, or nil when the model can be fitted.
    func missingChoice(_ variables: [Variable]) -> LocalizedStringResource? {
        if families.isEmpty { return "Choose a model." }
        guard let outcome else { return "Choose an outcome." }
        if family.isBinary, event == nil { return "Choose which outcome value to predict." }
        if family.isOrdered, order.count < variables[outcome].column.levels.count {
            return "Put the outcome categories in order."
        }
        if family.isSurvival, status != nil, event == nil { return "Choose the value that means the duration ended." }
        if usesGroups, group == nil { return "Choose the variable that groups the rows." }
        if let c = beforeAfter {
            if c.group == nil || c.treated == nil { return "Choose the variable that says which units get the intervention." }
            if c.time == nil { return "Choose the variable with the time." }
            if c.start == nil, c.after == nil { return "Choose when the intervention started." }
            if c.hasUnitLevels, offersUnitLevels, c.unit == nil { return "Choose the variable that names the units, so that each can have its own level." }
        } else if predictors.isEmpty { return "Choose at least one explanatory variable." }
        if canHaveSlopes {
            let count = randomEffectCount(variables), most = ModelSpecification.mostRandomEffects
            if count == 0 { return "Choose a random intercept, or a variable whose effect differs between groups." }
            if count > most { return "Choose at most \(most) random effects. There are \(count) now." }
        }
        if hasInterceptsByPart, !hasRandomIntercept, randomSlopes.isEmpty, families.contains(where: { !$0.isZeroInflated }) {
            return "Choose a random intercept or slope for the expected count, because not every selected model has extra zeros."
        }
        if hasCategoryEffects {
            let count = randomEffectCount(variables), most = ModelSpecification.mostRandomEffects
            if count == 0 { return "Tick at least one intercept or effect that differs between groups." }
            if count > most { return "Choose at most \(most) random effects. There are \(count) now." }
        }
        if effects == .randomParameters {
            let count = randomParameterCount(variables), most = mostRandomParameters
            if count == 0 { return "Choose a distribution for at least one coefficient that differs between rows." }
            if count > most {
                return panel == nil && count <= ModelSpecification.mostRandomParameters
                    ? "Choose a panel variable, or at most \(most) random parameters. There are \(count) now."
                    : "Choose at most \(most) random parameters. There are \(count) now."
            }
            if hasConstantWithoutPanel(variables) { return "Leave the constants fixed, or choose a panel variable." }
            if isRandomConstantBlocked { return "Leave the constant fixed, or choose a panel variable." }
            let range = ModelSpecification.drawRange
            if drawKind(variables) == .halton, !range.contains(haltonDraws) { return "Enter from \(range.lowerBound) to \(range.upperBound) Halton draws." }
        }
        if family == .heterogeneousCMP, secondPredictors.isEmpty { return "Choose at least one variable for the dispersion." }
        return nil
    }

    /// The model in one line, once it can be fitted.
    func summary(_ variables: [Variable]) -> String? {
        guard let specification = specification(variables), let outcome else { return nil }
        func names(_ ids: some Sequence<Variable.ID>) -> String { ids.sorted().map { variables[$0].column.name }.formatted(.list(type: .and)) }
        let models = isComparison ? String(localized: "\(families.count) models") : String(localized: family.title)
        var text = predictors.isEmpty ? "\(models): \(variables[outcome].column.name)" : String(localized: "\(models): \(variables[outcome].column.name) on \(names(predictors))")
        if let group = beforeAfter?.group { text += String(localized: "; before and after by \(variables[group].column.name)") }
        if !interactions.isEmpty {
            text += interactions.count == 1 ? String(localized: "; 1 interaction") : String(localized: "; \(interactions.count) interactions")
        }
        if let cluster { text += String(localized: "; related rows by \(variables[cluster].column.name)") }
        if usesGroups, let group {
            text += String(localized: "; random effects by \(variables[group].column.name)")
        }
        if specification.effects == .randomParameters {
            let count = randomParameterCount(variables)
            text += count == 1 ? String(localized: "; 1 random parameter") : String(localized: "; \(count) random parameters")
            if correlatesRandomParameters, correlatedParameterCount(variables) > 1 { text += String(localized: ", correlated") }
            if let panel { text += String(localized: ", panel \(variables[panel].column.name)") }
            text += String(localized: ", \(draws(variables)) draws")
        }
        return text
    }

    /// Nil until everything needed has been chosen.
    func specification(_ variables: [Variable]) -> ModelSpecification? {
        guard let outcome, missingChoice(variables) == nil else { return nil }
        func chosen(_ ids: Set<Variable.ID>) -> [ModelSpecification.Predictor] {
            variables.filter { ids.contains($0.id) }.map { .init(column: $0.id, reference: reference(of: $0)) }
        }
        var specification = ModelSpecification(
            family: family == .linear && usesGroups ? .mixed : family, outcome: outcome, event: event, order: order, baseOutcome: baseOutcome(variables),
            status: status, group: group, exposure: exposure,
            predictors: chosen(predictors), secondPredictors: family.hasSecondPart ? chosen(secondPredictors) : [])
        specification.interactions = interactions
        specification.cluster = cluster
        specification.beforeAfter = beforeAfter?.form(hasUnitLevels: offersUnitLevels)
        // The engine has linear regression with random effects as a model of its own.
        specification.effects = family == .linear && usesGroups ? .none : effects
        if canHaveSlopes {
            specification.hasRandomIntercept = hasRandomIntercept
            specification.randomSlopes = randomSlopes
            specification.correlatesRandomEffects = correlatesRandomEffects
        }
        if hasInterceptsByPart {
            specification.hasRandomZeroIntercept = hasRandomZeroIntercept
            specification.randomZeroSlopes = randomZeroSlopes
        }
        if hasCategoryEffects {
            specification.randomCategoryEffects = randomCategoryEffects(variables)
            specification.correlatesRandomEffects = correlatesRandomEffects
        }
        if effects == .randomParameters {
            if family.isMultinomial {
                specification.randomCategoryCoefficients = randomCategoryCoefficients(variables)
            } else {
                specification.randomConstant = randomConstant
                specification.randomCoefficients = randomCoefficients
            }
            specification.correlatesRandomParameters = correlatesRandomParameters
            specification.panel = panel
            specification.draws = draws(variables)
            specification.drawKind = drawKind(variables)
        }
        return specification
    }
}

extension ModelDraft {
    /// The choices that the steps of a guide describe.
    init(_ sheet: ExampleSheet, _ variables: [Variable]) {
        self.init()
        func variable(_ name: String?) -> Variable? { variables.first { $0.column.name == name } }
        toggle(sheet.family, variables)
        setOutcome(variable(sheet.outcome))
        if let status = variable(sheet.status) { setStatus(status) }
        event = sheet.event
        order = sheet.order
        chosenBase = sheet.base
        setExposure(variable(sheet.exposure))
        setEffects(sheet.effects)
        if sheet.effects == .randomParameters { setPanel(variable(sheet.group)) } else { setGroup(variable(sheet.group)) }
        sheet.predictors.compactMap(variable).forEach { toggle($0) }
        sheet.second.compactMap(variable).forEach { toggleSecond($0) }
        if let c = sheet.comparison {
            setComparison(BeforeAfterChoice(group: variable(c.group)?.id, treated: c.treated, time: variable(c.time)?.id, start: c.start, unit: variable(c.unit)?.id, hasPeriodLevels: true))
        }
        hasRandomZeroIntercept = family.isZeroInflated && sheet.effects == .mixed
        if let differing = variable(sheet.differing) {
            if sheet.effects == .randomParameters { setRandomCoefficient(.normal, of: differing) } else { toggleSlope(differing) }
        }
    }
}

extension CategoryCoefficient {
    /// Whether another base category gives the same model. Docs/Maths.md, (114).
    static func areFreeOfBase(_ chosen: some Collection<CategoryCoefficient>, categories: [String], areCorrelated: Bool) -> Bool {
        let chosen = Set(chosen)
        return categories.count == 1 || areCorrelated && Set(chosen.map(\.variable)).allSatisfy { v in
            categories.allSatisfy { chosen.contains(.init(variable: v, category: $0)) }
        }
    }
}

/// Models grouped by the kind of outcome they explain.
enum OutcomeType: CaseIterable {
    case continuous, yesNo, count, ordered, unordered, duration

    var title: LocalizedStringResource {
        switch self {
        case .continuous: "Continuous"
        case .yesNo: "Yes or no"
        case .count: "Counts"
        case .ordered: "Ordered categories"
        case .unordered: "Unordered categories"
        case .duration: "Durations"
        }
    }

    /// Matches the colour of the variable type where there is one, such as purple for binary.
    var color: Color {
        switch self {
        case .continuous: .blue
        case .yesNo: .purple
        case .count: .green
        case .ordered: .orange
        case .unordered: .teal
        case .duration: .pink
        }
    }

    var families: [ModelFamily] {
        switch self {
        case .continuous: [.linear]
        case .yesNo: [.logit, .probit]
        case .count: [.poisson, .negativeBinomial, .poissonLindley, .negativeBinomialLindley, .cmp, .heterogeneousCMP, .zeroInflatedPoisson, .zeroInflatedNegativeBinomial]
        case .ordered: [.orderedLogit, .orderedProbit]
        case .unordered: [.multinomial, .multinomialProbit]
        case .duration: [.exponential, .weibull, .logNormal, .logLogistic, .cox]
        }
    }
}

extension OutcomeType {
    /// The group of a fitted model. The linear model with random effects has no card of its own.
    init?(_ family: ModelFamily) {
        guard let type = Self.allCases.first(where: { $0.families.contains(family == .mixed ? .linear : family) }) else { return nil }
        self = type
    }
}

extension ModelFamily {
    /// Whether the Model screen offers these effects for this model.
    func offers(_ effects: RandomEffects) -> Bool { self == .linear || supports(effects) }
    var offersSlopes: Bool { self == .linear || supportsRandomSlopes }

    var title: LocalizedStringResource {
        switch self {
        case .linear: "Linear regression"
        case .mixed: "Linear mixed effects"
        case .logit: "Binary logit"
        case .probit: "Binary probit"
        case .poisson: "Poisson"
        case .negativeBinomial: "Negative binomial"
        case .poissonLindley: "Poisson–Lindley"
        case .negativeBinomialLindley: "NB–Lindley"
        case .zeroInflatedPoisson: "Zero-inflated Poisson"
        case .zeroInflatedNegativeBinomial: "Zero-inflated neg. binomial"
        case .cmp: "CMP"
        case .heterogeneousCMP: "Heterogeneous CMP"
        case .orderedLogit: "Ordered logit"
        case .orderedProbit: "Ordered probit"
        case .multinomial: "Multinomial logit"
        case .multinomialProbit: "Multinomial probit"
        case .exponential: "Exponential"
        case .weibull: "Weibull"
        case .logNormal: "Log-normal"
        case .logLogistic: "Log-logistic"
        case .cox: "Cox"
        }
    }

    var explanation: LocalizedStringResource {
        switch self {
        case .linear: "Speed, cost, weight and other measurements"
        case .mixed: "Measurements repeated within sites, people or other groups"
        case .logit: "Two possible outcomes, with odds ratios"
        case .probit: "The same, with normally distributed errors"
        case .poisson: "Counts, such as visits or events, whose variance is close to their mean"
        case .negativeBinomial: "Counts that vary more than Poisson allows"
        case .poissonLindley: "Many zeros and a long tail, with no extra parameter"
        case .negativeBinomialLindley: "Very many zeros and a very long tail"
        case .zeroInflatedPoisson: "More zeros than Poisson expects"
        case .zeroInflatedNegativeBinomial: "Extra zeros and extra variation"
        case .cmp: "Counts that vary less, or a little more, than Poisson"
        case .heterogeneousCMP: "The variation itself depends on variables you choose"
        case .orderedLogit: "Severity, satisfaction or other levels, with odds ratios"
        case .orderedProbit: "The same, with normally distributed errors"
        case .multinomial: "Choices or types with no order, such as brand or occupation"
        case .multinomialProbit: "The same, with normally distributed errors"
        case .exponential: "The chance of ending stays constant"
        case .weibull: "The chance of ending steadily rises or falls"
        case .logNormal: "The chance of ending rises, then falls"
        case .logLogistic: "Like log-normal, with more very long durations"
        case .cox: "Hazard ratios, with no assumed shape over time"
        }
    }

    var symbol: String {
        switch self {
        case .linear: "chart.line.uptrend.xyaxis"
        case .mixed: "square.stack.3d.up"
        case .logit: "point.topleft.down.to.point.bottomright.curvepath"
        case .probit: "bell"
        case .poisson: "number"
        case .negativeBinomial: "chart.bar"
        case .poissonLindley: "chart.line.downtrend.xyaxis"
        case .negativeBinomialLindley: "chart.bar.xaxis"
        case .zeroInflatedPoisson: "0.circle"
        case .zeroInflatedNegativeBinomial: "0.square"
        case .cmp: "arrow.left.and.right"
        case .heterogeneousCMP: "slider.horizontal.3"
        case .orderedLogit: "chart.bar.fill"
        case .orderedProbit: "stairs"
        case .multinomial: "arrow.triangle.branch"
        case .multinomialProbit: "arrow.triangle.pull"
        case .exponential: "arrow.right"
        case .weibull: "clock"
        case .logNormal: "timer"
        case .logLogistic: "stopwatch"
        case .cox: "hourglass"
        }
    }

    /// The random effects a model can have, or why it has none, for its card on the Model screen.
    var randomEffectsLabel: LocalizedStringResource {
        switch self {
        case .mixed: "Random intercept and slopes"
        case .linear: "Random effects and parameters"
        case _ where supports(.mixed) && supports(.randomParameters): "Random effects and parameters"
        case _ where supports(.randomParameters): "Random parameters"
        case _ where supports(.mixed): "Random intercept"
        default: "No random effects yet"
        }
    }

    /// The name of exp(coefficient), where it has a useful meaning.
    var ratioName: LocalizedStringResource? {
        switch self {
        case .logit, .orderedLogit: "Odds ratio"
        case .multinomial: "Relative risk ratio"
        case _ where isCount: "Rate ratio"
        case _ where isAcceleratedTime: "Time ratio"
        case .cox: "Hazard ratio"
        default: nil
        }
    }
}
