import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension CoefficientDistribution {
    var title: LocalizedStringResource {
        switch self {
        case .normal: "Normal"
        case .uniform: "Uniform"
        case .triangular: "Triangular"
        case .lognormal: "Lognormal, above 0"
        case .negativeLognormal: "Lognormal, below 0"
        }
    }
}

extension FittedModel {
    /// Whether a model with random intercept and slopes describes the same, so that no draws are needed.
    var couldUseRandomEffects: Bool {
        !family.isMultinomial && design.panelVariable != nil && randomCoefficients.count <= ModelSpecification.mostRandomEffects
            && randomCoefficients.allSatisfy { $0.distribution == .normal }
    }
}

extension RandomParameterWarning {
    func text(_ fit: FittedModel) -> LocalizedStringKey {
        switch self {
        case .weakConstant:
            "Without a panel variable, the random constant is hard to tell apart from the variation this model already has. Treat its standard deviation with care."
        case .weakSpreads:
            "Without a panel variable, the spread of a coefficient is hard to estimate in a multinomial model. Treat the standard deviations with care, and check the results with more draws."
        case .twoValues(let name):
            "\(name) has two values and there is no panel variable, so its random coefficient rests only on one group of rows varying more than the other."
        case .rarelyVaries(let name, let units):
            units == 0 ? "\(name) never varies within a unit of the panel, so its random coefficient is poorly identified."
                : "\(name) varies within only \(units.formatted()) units of the panel, so its random coefficient is uncertain."
        case .tinySpread(let name): "The coefficient of \(name) hardly differs. A simpler model in which it is fixed would do."
        case .severalMaxima: "The search found more than one solution, and this is the one that fits best."
        case .severalPeaks:
            "The results depend on where the search starts, because very few draws fit some of the rows. This is the best of several searches, but do not rely on it. It often means that the model does not suit the data: for counts, try negative binomial. Otherwise use more draws."
        case .fewDraws(let units, let fewest):
            fit.couldUseRandomEffects
                ? "The estimates for \(units.formatted()) of \(fit.design.unitCount.formatted()) units rest on too few draws, as few as \(fewest). The standard errors may be too small. Fit the model again with more draws to be sure, or choose Random intercept and slopes: it fits the same kind of model without draws."
                : "The estimates for \(units.formatted()) of \(fit.design.unitCount.formatted()) \(fit.design.panelVariable == nil ? "rows" : "units") rest on too few draws, as few as \(fewest). The standard errors may be too small. Fit the model again with more draws to be sure."
        case .looseSpread(let name): "The data hardly determine the standard deviation of \(name): its 95% limits differ by a factor of 50 or more."
        case .weakCorrelations:
            "Without a panel variable, the correlations rest only on how the spread of the outcome changes with the variables. Treat them with care."
        case .severalCorrelations(let a, let b, let low, let high):
            "Several solutions fit almost equally well, with correlations of \(a) and \(b) from \(low, format: .number.precision(.fractionLength(2))) to \(high, format: .number.precision(.fractionLength(2))). The data say little about this correlation, so do not rely on its value. More draws can help."
        case .nearlyPerfect(let a, let b):
            "The correlation of \(a) and \(b) is close to 1 or −1, so the data can hardly tell these random parameters apart. Try independent random parameters, or leave one fixed."
        case .noStandardErrors(let name):
            name.isEmpty ? "The data cannot tell some of the parameters apart, so no standard errors, p-values or intervals are shown. Try fewer random parameters."
                : "The data cannot tell some of the parameters apart, most likely because of \(name). No standard errors, p-values or intervals are shown. Try fewer random parameters."
        case .fewUnits(let units, let spreads):
            "There are \(units.formatted()) units for \(spreads.formatted()) numbers that describe the spread of the random parameters. With fewer than about \((Self.unitsPerSpread * spreads).formatted()) units, some of them can be far off. Try fewer random parameters\(spreads > fit.randomCoefficients.count ? ", or independent ones" : "")."
        case .uncertainErrors(let names):
            "The standard errors of \(names.prefix(3).formatted(.list(type: .and)))\(names.count > 3 ? " and \(names.count - 3) more" : "") change by more than a quarter with four times the draws, so take their p-values and intervals as approximate. For more exact ones, fit the model again with more draws, or try fewer random parameters."
        case .likeUnequalErrors(let name):
            "Without a panel variable, the random coefficient of \(name) shows only in how the spread of the outcome changes with \(name). An error that grows with \(name) for another reason would look the same."
        case .fewPanelUnits(let units):
            "There are only \(units.formatted()) units, so the standard deviations of the random parameters tend to come out too small, and so do the standard errors. 20 or more units are better."
        case .noExpectedCount(let name):
            "The expected count is infinite for some rows, because the lognormal coefficient of \(name) has no upper limit. Marginal effects and predictions are therefore left out. The coefficients are not affected."
        }
    }
}
