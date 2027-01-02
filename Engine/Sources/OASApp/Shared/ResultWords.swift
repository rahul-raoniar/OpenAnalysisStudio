import Foundation
import OASCore
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

// What the Results screen says and calculates. The Mac app adds the views in extensions.

/// The clearest results of a model in sentences. They say what goes together, never what causes what.
struct PlainSummary {
    let fit: FittedModel
    static let most = 6

    /// For a variable in an interaction the average effect over all rows, because its coefficient holds only where the other variable is 0.
    var tested: [Estimate] {
        fit.coefficients.filter { !$0.isConstant && $0.isInteraction != true && !fit.isComparisonPart($0) }.compactMap { e in isAverage(e) ? fit.marginalEffects.first { $0.id == e.id } : e }
            .filter(\.pValue.isFinite)
    }
    func isAverage(_ e: Estimate) -> Bool { fit.design.products.contains { $0.first.name == e.variable || $0.second.name == e.variable } }

    var interactions: [String] {
        fit.design.products.compactMap { product in
            guard let p = fit.diagnostics.first(where: { $0.id == product.id })?.test.pValue, p.isFinite else { return nil }
            return p < 0.05 ? String(localized: "How \(fit.outcomeName) goes with \(product.first.name) depends on \(product.second.name) (p \(p < 0.001 ? "< 0.001" : "= \(Format.p(p))")).")
                : String(localized: "It is not clear from these data whether the association with \(product.first.name) depends on \(product.second.name) (p \(p < 0.001 ? "< 0.001" : "= \(Format.p(p))")).")
        }
    }
    var clear: [Estimate] { tested.filter { $0.pValue < 0.05 }.sorted { abs($0.statistic) > abs($1.statistic) } }

    /// What the card says, for a report.
    var lines: [String] {
        guard !tested.isEmpty else { return [] }
        let unclear = tested.filter { $0.pValue >= 0.05 }
        return clear.map(sentence) + interactions + (unclear.isEmpty ? [] : [unclearText(unclear)]) + [note]
    }

    func unclearText(_ unclear: [Estimate]) -> String {
        clear.isEmpty ? String(localized: "No coefficient is clearly different from 0 (p below 0.05). That does not show that the variables have no effect.")
            : unclear.count == 1 ? String(localized: "Not clear from these data (p of 0.05 or more): \(name(unclear[0])). That does not show that it has no effect.")
            : String(localized: "Not clear from these data (p of 0.05 or more): \(unclear.map(name).formatted(.list(type: .and))). That does not show that they have no effect.")
    }

    var note: String {
        var parts = [String(localized: "Each sentence holds with the other variables unchanged. These are associations in the data, not proof that one thing causes another.")]
        if fit.specification.effects == .mixed, fit.family.isBinary || fit.family.isOrdered || fit.family.isMultinomial { parts.append(String(localized: "They compare rows of the same group.")) }
        if !fit.randomSlopes.isEmpty || !fit.zeroRandomSlopes.isEmpty || fit.categoryEffects.contains(where: { $0.variable != nil }) { parts.append(String(localized: "Where the effect differs between groups, they describe the average group.")) }
        if !fit.design.clusterWarnings.isEmpty { parts.append(String(localized: "There are few groups of related rows, so the p-values may be too small.")) }
        // The ids of ordered models start at the first variable, because they have no constant.
        let random = fit.randomCoefficients.filter { c in fit.coefficients.contains { !$0.isConstant && $0.id == (fit.family.isOrdered ? c.id - 1 : c.id) } }
        if !random.isEmpty { parts.append(String(localized: "Where a coefficient is random, they describe its mean.")) }
        if random.contains(where: { $0.sharePositive > 0 && $0.sharePositive < 1 }) { parts.append(String(localized: "For some rows or units the association can be the opposite.")) }
        if fit.family.isZeroInflated { parts.append(String(localized: "They describe rows that are not extra zeros.")) }
        return parts.joined(separator: " ")
    }

    func name(_ e: Estimate) -> String {
        (e.category.map { "\($0): " } ?? "") + e.variable + (e.level.map { " = \($0)" } ?? "")
    }

    func sentence(_ e: Estimate) -> String {
        let subject = if let level = e.level, let reference = e.reference {
            String(localized: "\(e.variable) = \(level), compared with \(reference),")
        } else {
            String(localized: "One unit more of \(e.variable)")
        }
        return String(localized: "\(subject) goes with \(change(e)).")
    }

    func change(_ e: Estimate) -> String {
        let isUp = e.value > 0, outcome = fit.outcomeName, size = size(e.value)
        let event = "\(outcome) = \(fit.specification.event ?? "")"
        if isAverage(e), fit.family != .linear {
            let value = fit.family.isBinary ? Format.number(100 * abs(e.value)) : Format.number(abs(e.value))
            if fit.family.isBinary {
                return isUp ? String(localized: "a probability of \(event) that is \(value) percentage points higher on average")
                    : String(localized: "a probability of \(event) that is \(value) percentage points lower on average")
            }
            return isUp ? String(localized: "an expected value of \(outcome) that is \(value) higher on average") : String(localized: "an expected value of \(outcome) that is \(value) lower on average")
        }
        switch fit.family {
        case .linear, .mixed:
            let value = Format.number(abs(e.value))
            return isUp ? String(localized: "\(outcome) being \(value) higher on average") : String(localized: "\(outcome) being \(value) lower on average")
        case .logit: return String(localized: "odds of \(event) that are \(size)")
        case .probit: return isUp ? String(localized: "a higher probability of \(event)") : String(localized: "a lower probability of \(event)")
        case .orderedLogit: return String(localized: "odds of a higher category of \(outcome) that are \(size)")
        case .orderedProbit: return isUp ? String(localized: "higher categories of \(outcome)") : String(localized: "lower categories of \(outcome)")
        case .multinomial: return String(localized: "odds of \(e.category ?? "") rather than \(fit.design.categories[0]) that are \(size)")
        case .multinomialProbit:
            let category = e.category ?? "", base = fit.design.categories[0]
            return isUp ? String(localized: "\(category) being more likely, compared with \(base)") : String(localized: "\(category) being less likely, compared with \(base)")
        case .cox: return String(localized: "a rate of ending at any moment that is \(size)")
        case _ where fit.family.isAcceleratedTime: return String(localized: "a duration that is \(size)")
        default: return String(localized: "an expected value of \(outcome) that is \(size)")
        }
    }

    /// The ratio exp(coefficient) in words.
    func size(_ coefficient: Double) -> String {
        let ratio = exp(coefficient), isTime = fit.family.isAcceleratedTime
        if ratio >= 2 {
            let times = ratio.formatted(.number.precision(.significantDigits(1...3)))
            return isTime ? String(localized: "\(times) times as long") : String(localized: "\(times) times as high")
        }
        let share = abs(ratio - 1).formatted(.percent.precision(.significantDigits(1...2)))
        return switch (coefficient > 0, isTime) {
        case (true, false): String(localized: "\(share) higher")
        case (false, false): String(localized: "\(share) lower")
        case (true, true): String(localized: "\(share) longer")
        case (false, true): String(localized: "\(share) shorter")
        }
    }
}

struct FitStatistics {
    let fit: FittedModel

    struct Item: Identifiable {
        let id: String
        let value: String
        var help = ""
    }

    var items: [Item] {
        var items = [Item(id: "Rows used", value: fit.observations.formatted())]
        if let r = fit.rSquared, let adjusted = fit.adjustedRSquared, let sigma = fit.residualStandardError {
            items += [Item(id: "R²", value: Format.number(r)), Item(id: "Adjusted R²", value: Format.number(adjusted)),
                      Item(id: "Residual SE", value: Format.number(sigma))]
        }
        if let r = fit.pseudoRSquared { items.append(Item(id: "McFadden R²", value: Format.number(r))) }
        if let area = fit.areaUnderROC { items.append(Item(id: "ROC area", value: Format.number(area))) }
        if let share = fit.shareCorrect {
            items.append(Item(id: "Correct", value: Format.percent(share),
                              help: String(localized: "Rows whose most likely category is the one observed.")))
        }
        if let ratio = fit.pearsonDispersion {
            items.append(Item(id: "Pearson χ²/df", value: Format.number(ratio),
                              help: String(localized: "Well above 1 means the counts vary more than Poisson allows. Try negative binomial.")))
        }
        if let share = fit.extraZeroShare {
            items.append(Item(id: "Extra zeros", value: Format.percent(share),
                              help: String(localized: "The average fitted chance that a row is zero for the separate reason.")))
        }
        if !fit.design.groupNames.isEmpty { items.append(Item(id: "Groups", value: fit.design.groupNames.count.formatted())) }
        if let share = fit.intraclassCorrelation {
            let meaning = if fit.specification.effects != .mixed {
                String(localized: "The share of the unexplained variance that lies between groups.")
            } else if fit.family.isSurvival {
                String(localized: "The share of the unexplained variance of the log durations that lies between groups.")
            } else {
                String(localized: "The share of the unexplained variance that lies between groups, for the unobserved variable behind the outcome.")
            }
            let limits = fit.intraclassLimits.map { String(localized: " 95% interval: \(Format.number($0.lower)) to \(Format.number($0.upper)).") }
            items.append(Item(id: "Intraclass corr.", value: Format.number(share), help: meaning + (limits ?? "")))
        }
        let isSimulated = fit.specification.effects == .randomParameters
        if isSimulated {
            if fit.design.panelVariable != nil { items.append(Item(id: "Units", value: fit.design.unitCount.formatted())) }
            items.append(Item(id: fit.specification.drawKind == .placed ? "Placed draws" : "Halton draws", value: fit.specification.draws.formatted()))
        }
        let note = isSimulated ? String(localized: "Simulated, so a difference of 1 or 2 between two models with random parameters means little.")
            : !fit.specification.isLeastSquares ? "" : String(localized: "Counts the error variance as a parameter, as R does. Programs that leave it out show an AIC that is 2 lower.")
        items += [Item(id: isSimulated ? "Simulated log-lik." : "Log-likelihood", value: Format.number(fit.logLikelihood), help: isSimulated ? note : ""),
                  Item(id: "AIC", value: Format.number(fit.aic), help: note),
                  Item(id: "BIC", value: Format.number(fit.bic), help: note)]
        return items
    }
}

struct ExtraParameterTable {
    let fit: FittedModel

    var groupNote: LocalizedStringKey {
        if !fit.categoryEffects.isEmpty {
            return "The standard deviations show how much the intercepts and effects of an outcome category, compared with \(fit.design.categories[0]), differ between groups, on the scale of the coefficients. Where a variable has a random slope, those of the intercepts describe groups where it is 0. The intervals of standard deviations never include 0. The Tests section shows whether each is needed."
        }
        if fit.family.isZeroInflated, !fit.randomSlopes.isEmpty || !fit.zeroRandomSlopes.isEmpty {
            return "The standard deviations show how much the intercepts and the effects differ between groups, on the scale of the coefficients of their part. That of an intercept, and the correlations with it, describe groups where the variables with random slopes are 0. Random effects of the expected count and of the extra zeros are taken to be independent. The intervals of standard deviations never include 0. The Tests section shows whether each is needed."
        }
        if !fit.randomSlopes.isEmpty {
            return "The standard deviations show how much the intercept and the effects differ between groups, on the scale of the coefficients. That of the intercept, and the correlations with it, describe groups where the variables with random slopes are 0. The intervals of standard deviations never include 0. The Tests section shows whether each is needed."
        }
        if fit.specification.hasRandomZeroIntercept {
            return "The standard deviation for the extra zeros shows how much the groups differ in the chance of an extra zero, on the scale of the coefficients of that chance. \(fit.specification.hasRandomIntercept ? "The other one shows how much they differ in the expected count, and the model takes the two to be independent. " : "")The intervals never include 0. The Tests section shows whether the groups differ."
        }
        if fit.family == .cox {
            return "The standard deviation between groups is on the scale of the coefficients, the logarithm of the hazard ratio. This is known as a shared frailty. It comes from the Laplace approximation, which is close unless the groups are very small. The interval never includes 0. The Tests section shows whether the groups differ at all."
        }
        if fit.family.isSurvival {
            return "The standard deviation between groups is on the log-time scale: every duration of a group is longer or shorter by the same factor, known as a shared frailty. The interval never includes 0. The Tests section shows whether the groups differ at all."
        }
        return "The standard deviation between groups shows how much their intercepts differ, on the scale of the coefficients. The interval never includes 0. The Tests section shows whether the groups differ at all."
    }

    var note: LocalizedStringKey? {
        // With a random intercept, these describe the rows of one group.
        switch fit.family {
        case .linear: "The error is what the variables and the random parameters leave unexplained, in the units of the outcome."
        case .negativeBinomial, .zeroInflatedNegativeBinomial: "The variance is mean + α × mean². R's glm.nb reports theta, which is 1/α."
        case .negativeBinomialLindley where fit.specification.effects == .randomParameters: "α belongs to the negative binomial part. The Lindley part adds variation of its own, so for a row with given coefficients the variance is about mean + (1.83α + 0.83) × mean². The random parameters come on top of it."
        case .negativeBinomialLindley where fit.specification.effects == .mixed: "α belongs to the negative binomial part. The Lindley part adds variation of its own, so within a group the variance is about mean + (1.83α + 0.83) × mean². The difference between groups comes on top of it."
        case .negativeBinomialLindley: "α belongs to the negative binomial part. The Lindley part adds variation of its own, so the variance is about mean + (1.83α + 0.83) × mean²."
        case .cmp:
            fit.specification.effects == .randomParameters ? "ν describes the variation around the expected count of each row: 1 is Poisson, above 1 it is less, and below 1 it is more. The random parameters come on top of it."
                : fit.specification.effects == .mixed ? "ν describes the counts within a group: 1 is Poisson, above 1 they vary less, and below 1 they vary more. The difference between groups comes on top of it."
                : "ν = 1 is Poisson. Above 1 the counts vary less than Poisson, and below 1 they vary more."
        case .logNormal, .logLogistic:
            fit.specification.effects == .mixed ? "The scale σ is the spread of the log durations within a group. Larger means they differ more."
                : "The spread of the log durations. Larger means durations differ more."
        case .weibull: "A shape above 1 means a duration becomes more likely to end the longer it has lasted."
        default: nil
        }
    }
}

struct TestTable {
    let fit: FittedModel

    let boundNote: LocalizedStringKey = "Two or more variances are tested at once, and they cannot be negative. The p-value shown is the largest possible one, so the evidence can only be stronger."

    var isRandomParameters: Bool { fit.specification.effects == .randomParameters }

    var extraWords: (title: LocalizedStringKey, note: LocalizedStringKey) {
        if fit.specification.effects == .mixed {
            if !fit.randomSlopes.isEmpty || !fit.zeroRandomSlopes.isEmpty || !fit.categoryEffects.isEmpty {
                return ("Do the groups differ?", "Compared with the same model without random effects. A small p-value favours the random effects.")
            }
            if fit.specification.hasRandomIntercept, fit.specification.hasRandomZeroIntercept {
                return ("Do the groups differ?", "Compared with the same model without random intercepts. A small p-value favours the random intercepts.")
            }
            return ("Do the groups differ?", "Compared with the same model without a random intercept. A small p-value favours the random intercept.")
        }
        if isRandomParameters {
            return ("Do the coefficients differ?", "Compared with the same model without random parameters. A small p-value favours the random parameters.")
        }
        return switch fit.family {
        case .mixed: ("Do the groups differ?", "Compared with linear regression. A small p-value favours the mixed-effects model.")
        case .zeroInflatedPoisson: ("Are there extra zeros?", "Compared with Poisson. A small p-value favours the zero-inflated model.")
        case .zeroInflatedNegativeBinomial:
            ("Is there overdispersion?", "Compared with zero-inflated Poisson. A small p-value favours the zero-inflated negative binomial.")
        case .cmp: ("Does the variation differ from Poisson?", "Compared with Poisson. A small p-value favours CMP.")
        case .heterogeneousCMP:
            ("Does the dispersion vary?", "Compared with CMP, which has the same dispersion in every row. A small p-value favours the heterogeneous model.")
        default: ("Is there overdispersion?", "Compared with Poisson. A small p-value favours negative binomial.")
        }
    }

    func pText(_ p: Double) -> String { p < 0.001 ? Format.p(p) : "= " + Format.p(p) }
}

/// Whether what the model takes for granted holds: steady hazard ratios, or the same effect at every step of the scale.
struct AssumptionCard {
    let check: AssumptionTest
    let categories: [String]

    var isCox: Bool { check.kind == .proportionalHazards }
    var doubtful: [String] { check.variables.filter { $0.test.pValue < 0.05 }.map(\.name) }

    func values(_ t: SignificanceTest) -> [String] { [Format.statistic(t.statistic), "\(t.df)", Format.p(t.pValue)] }

    var verdict: LocalizedStringKey {
        let names = doubtful.formatted(.list(type: .and))
        if doubtful.isEmpty {
            return check.overall.pValue < 0.05 ? "Together the variables give reason for doubt, but no single one stands out."
                : isCox ? "No sign that a hazard ratio changes over time." : "No sign that an effect differs between the steps."
        }
        return isCox ? "The hazard ratio seems to change over time for \(names). Its estimate is then an average over time. An accelerated time model, such as Weibull or log-normal, may suit better."
            : "The effect seems to differ between the steps for \(names). A multinomial logit does not need this assumption."
    }
}

/// Says how the rows are grouped, and warns when there are few groups.
struct RandomEffectsNote {
    let fit: FittedModel

    /// "Random intercept and random slopes of curvature"
    var effects: String {
        if !fit.categoryEffects.isEmpty { return String(localized: "Random effects (\(fit.categoryEffects.map(\.name).formatted(.list(type: .and))))") }
        if !fit.zeroRandomSlopes.isEmpty || fit.family.isZeroInflated && !fit.randomSlopes.isEmpty {
            func part(_ hasIntercept: Bool, _ slopes: [RandomSlope]) -> String? {
                let names = slopes.map(\.name).formatted(.list(type: .and))
                return slopes.isEmpty ? hasIntercept ? String(localized: "random intercept") : nil
                    : hasIntercept ? String(localized: "random intercept and random slope of \(names)") : String(localized: "random slope of \(names)")
            }
            return [part(fit.specification.hasRandomIntercept, fit.randomSlopes).map { String(localized: "Expected count: \($0).") },
                    part(fit.specification.hasRandomZeroIntercept, fit.zeroRandomSlopes).map { String(localized: "Extra zeros: \($0).") }]
                .compactMap { $0 }.joined(separator: " ") + " " + String(localized: "These are")
        }
        if fit.specification.hasRandomZeroIntercept {
            return fit.specification.hasRandomIntercept ? String(localized: "Random intercepts of the expected count and of the extra zeros") : String(localized: "Random intercept of the extra zeros")
        }
        guard !fit.randomSlopes.isEmpty else { return fit.family.isZeroInflated ? String(localized: "Random intercept of the expected count") : String(localized: "Random intercept") }
        let slopes = fit.design.terms.filter { fit.specification.randomSlopes.contains($0.id) }.map(\.name).formatted(.list(type: .and))
        return fit.specification.hasRandomIntercept ? String(localized: "Random intercept and random slope of \(slopes)")
            : String(localized: "Random slope of \(slopes)")
    }

    var randomCount: Int { !fit.categoryEffects.isEmpty ? fit.categoryEffects.count
        : fit.randomSlopes.count + fit.zeroRandomSlopes.count + (fit.specification.hasRandomIntercept ? 1 : 0) + (fit.specification.hasRandomZeroIntercept ? 1 : 0) }
}

/// The estimated distribution of a random coefficient, with the parts below and above 0 in different colours.
struct DistributionPlot {
    let coefficient: RandomCoefficient

    struct Point: Identifiable {
        let id: Int
        let x: Double
        let density: Double
    }

    /// The densities of the distributions in Docs/Maths.md, section 5, from the mean and standard deviation of the coefficient.
    var points: [Point] {
        let m = coefficient.mean, s = coefficient.deviation
        guard m.isFinite, s.isFinite, s > 0 else { return [] }
        let range: ClosedRange<Double>, density: (Double) -> Double
        switch coefficient.distribution {
        case .normal:
            range = (m - 3.5 * s)...(m + 3.5 * s)
            density = { exp(-pow(($0 - m) / s, 2) / 2) }
        case .uniform:
            let half = 3.0.squareRoot() * s
            range = (m - 1.2 * half)...(m + 1.2 * half)
            density = { abs($0 - m) <= half ? 1 : 0 }
        case .triangular:
            let half = 6.0.squareRoot() * s
            range = (m - 1.1 * half)...(m + 1.1 * half)
            density = { max(0, 1 - abs($0 - m) / half) }
        case .lognormal, .negativeLognormal:
            let sign = m < 0 ? -1.0 : 1, variance = log1p(pow(s / m, 2)), center = log(abs(m)) - variance / 2
            // The long tail is cut where 1% is left.
            let end = exp(center + 2.33 * variance.squareRoot())
            range = sign < 0 ? -end...0 : 0...end
            density = { x in
                let size = sign * x
                return size > 0 ? exp(-pow(log(size) - center, 2) / (2 * variance)) / size : 0
            }
        }
        // 0 is one of the points, so that the two colours meet there.
        var places = (0...240).map { range.lowerBound + (range.upperBound - range.lowerBound) * Double($0) / 240 }
        if range.contains(0), !places.contains(0) { places = (places + [0]).sorted() }
        return places.enumerated().map { Point(id: $0, x: $1, density: density($1)) }
    }
}

struct PredictionSummary {
    let prediction: Prediction
    let family: ModelFamily
    let effects: RandomEffects
    /// Averaged over the groups of a mixed model.
    var isAveraged: Bool { effects == .mixed }

    var meaning: LocalizedStringKey? {
        if isAveraged {
            if family == .cox { return "Hazard ratio within a group, compared with average numbers and reference categories" }
            if family.isAcceleratedTime { return "Median duration over all groups, as for a row from a new group" }
            return family.isCount ? "Expected count, averaged over all groups" : "Average over all groups, as for a row from a new group"
        }
        if effects == .randomParameters {
            if family.isAcceleratedTime { return "Median duration over the whole population" }
            return family.isCount ? "Expected count, averaged over the random parameters" : "Average over the random parameters"
        }
        return switch family {
        case _ where family.isCount: "Expected count"
        case .mixed: "Expected value for an average group"
        case _ where family.isAcceleratedTime: "Median duration"
        case .cox: "Hazard ratio, compared with average numbers and reference categories"
        default: nil
        }
    }
}

/// One variable of the Predict form with the value it starts at.
struct PredictionInput: Identifiable {
    let term: Design.Term
    let start: FittedModel.Value
    let range: ClosedRange<Double>

    var id: Int { term.id }

    init(_ term: Design.Term, _ matrix: Matrix) {
        self.term = term
        if let reference = term.reference {
            start = .level(reference)
            range = 0...0
        } else {
            let x = matrix.column(term.columns.lowerBound)
            let mean = x.reduce(0, +) / Double(x.count)
            start = .number(Double(String(format: "%.4g", mean)) ?? mean)
            range = x.min()!...x.max()!
        }
    }

    func isOutside(_ value: FittedModel.Value) -> Bool {
        if case .number(let x) = value { !range.contains(x) } else { false }
    }
}

/// When a model with random parameters should be fitted again, and with how many draws.
enum MoreDraws {
    static func isNeeded(_ fit: FittedModel) -> Bool {
        fit.warnings.contains {
            switch $0 {
            case .fewDraws, .severalPeaks, .severalCorrelations, .uncertainErrors: true
            default: false
            }
        }
    }

    /// Halton draws: at least 2,000, or twice as many, within the limit. Placed draws: the next larger number.
    static func next(after draws: Int, _ kind: DrawKind) -> Int? {
        if kind == .placed { return ModelSpecification.placedDraws.first { $0 > draws } }
        let most = ModelSpecification.drawRange.upperBound
        return draws >= most ? nil : min(most, max(2000, 2 * draws))
    }
}

/// The number of groups with at least two different values.
nonisolated func groupsWithVariation(_ values: [Int?], _ groups: [Int?]) -> Int {
    var first: [Int: Int] = [:], varying: Set<Int> = []
    for case (let value?, let group?) in zip(values, groups) {
        if let known = first[group] {
            if known != value { varying.insert(group) }
        } else { first[group] = value }
    }
    return varying.count
}
