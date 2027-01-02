import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

enum ResultSection: CaseIterable {
    case coefficients, tests, effects, plots, prediction

    var title: LocalizedStringKey {
        switch self {
        case .coefficients: "Coefficients"
        case .tests: "Tests and VIF"
        case .effects: "Marginal effects"
        case .plots: "Plots"
        case .prediction: "Predict"
        }
    }
}

extension FittedModel {
    var clusterLine: String? {
        guard let name = design.clusterVariable, let count = design.clusterCount else { return nil }
        return String(localized: "The standard errors allow for related rows within \(name) (\(count) groups). Tests and limits use the t distribution with \(count - 1) degrees of freedom. AIC and BIC still take the rows as independent.")
    }

    var clusterWarningTexts: [String] {
        design.clusterWarnings.map { warning in
            switch warning {
            case .fewClusters(let count): String(localized: "There are only \(count) groups of related rows. With fewer than about \(Design.enoughClusters), the limits can be too narrow and the p-values too small.")
            case .fewClustersWith(let name, let count): String(localized: "Only \(count) groups have \(name). With fewer than about \(Design.enoughWithCategory), the limits for this variable are often much too narrow.")
            case .oneCluster(let name): String(localized: "Only one group has \(name), so the error for this variable cannot be found.")
            }
        }
    }
}

extension VariableDiagnostics {
    /// "speed_limit, with its interactions"
    var testName: String { interactions == nil ? name : String(localized: "\(name), with its interactions") }
}

/// Estimates that belong to the same outcome category; one group in most models.
struct EstimateGroup: Identifiable {
    let category: String?
    let estimates: [Estimate]
    var id: String { category ?? "" }

    static func split(_ estimates: [Estimate]) -> [EstimateGroup] {
        var order: [String?] = []
        for e in estimates where !order.contains(e.category) { order.append(e.category) }
        return order.map { c in EstimateGroup(category: c, estimates: estimates.filter { $0.category == c }) }
    }
}

extension ModelFamily {
    /// The note says how to read the signs, so it always shows. Other notes are about the method.
    var isNoteForReading: Bool { isOrdered || isSurvival || isZeroInflated || self == .multinomial }

    var coefficientNote: LocalizedStringResource? {
        switch self {
        case .linear, .logit, .probit, .poisson, .negativeBinomial: nil
        case .poissonLindley: "The variance lies between mean + mean²/2 and mean + mean², and is not estimated. Compare the AIC with negative binomial, which estimates it."
        case .negativeBinomialLindley: "Fitted by maximum likelihood with the mean of the Lindley part held at 1 (θ = √2), so these describe the expected count. Published studies usually use Bayesian estimation, so their results can differ."
        case .zeroInflatedPoisson, .zeroInflatedNegativeBinomial: "These describe the expected count of rows that are not extra zeros."
        case .cmp, .heterogeneousCMP: "These describe the expected count, so they compare directly with Poisson. Some software models λ instead, and its coefficients differ."
        case .mixed: "Estimated by maximum likelihood. R's lme4 uses REML unless told otherwise."
        case .orderedLogit, .orderedProbit: "A positive coefficient makes higher categories more likely."
        case .multinomial: "Each table compares one outcome category with the base."
        case .multinomialProbit: "Each table compares one outcome category with the base. The errors of the categories are independent, each with variance ½, so the coefficients are on the scale of the binary probit."
        case .exponential, .weibull, .logNormal, .logLogistic: "Accelerated failure time form: a positive coefficient, or a time ratio above 1, means longer durations."
        case .cox: "A hazard ratio above 1 means durations end sooner. Tied durations use Efron's method, as in R. Some programs use Breslow's by default."
        }
    }
}

extension ExtraParameter.Kind {
    var title: String {
        switch self {
        case .cutpoint(let below, let above): "\(below) | \(above)"
        case .overdispersion: String(localized: "Overdispersion (α)")
        case .cmpDispersion: String(localized: "Dispersion (ν)")
        case .durationScale: String(localized: "Scale (σ)")
        case .weibullShape: String(localized: "Shape (p)")
        case .groupDeviation: String(localized: "Std. deviation between groups")
        case .extraZeroDeviation: String(localized: "Std. deviation between groups, extra zeros")
        case .residualDeviation: String(localized: "Std. deviation within groups")
        case .errorDeviation: String(localized: "Std. deviation of the error")
        case .slopeDeviation(let name): String(localized: "Std. deviation of the slope of \(name)")
        case .extraZeroSlopeDeviation(let name): String(localized: "Std. deviation of the slope of \(name), extra zeros")
        case .extraZeroCorrelation(let a, let b):
            a.isEmpty ? String(localized: "Correlation of intercept and slope of \(b), extra zeros")
                : String(localized: "Correlation of slopes of \(a) and \(b), extra zeros")
        case .coefficientDeviation(let name): String(localized: "Std. deviation of \(name)")
        case .logMean(let name): String(localized: "Mean of log coefficient of \(name)")
        case .logDeviation(let name): String(localized: "Std. deviation of log coefficient of \(name)")
        case .coefficientCorrelation(let a, let b): String(localized: "Correlation of \(a) and \(b)")
        case .logCorrelation(let a, let b): String(localized: "Correlation of the logs of \(a) and \(b)")
        case .correlation(let a, let b):
            a.isEmpty ? String(localized: "Correlation of intercept and slope of \(b)")
                : String(localized: "Correlation of slopes of \(a) and \(b)")
        }
    }
}
