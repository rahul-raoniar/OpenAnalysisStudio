import Foundation
import OASDistributions
#if canImport(SwiftUI)
import SwiftUI
#endif

extension DistributionKind {
    var title: LocalizedStringResource {
        switch self {
        case .normal: "Normal"
        case .studentT: "Student’s t"
        case .logistic: "Logistic"
        case .laplace: "Laplace"
        case .cauchy: "Cauchy"
        case .gumbelMaximum: "Gumbel (largest value)"
        case .gumbelMinimum: "Gumbel (smallest value)"
        case .generalizedExtremeValue: "Generalized extreme value"
        case .skewNormal: "Skew normal"
        case .uniform: "Uniform"
        case .johnsonSU: "Johnson SU"
        case .hyperbolicSecant: "Hyperbolic secant"
        case .asymmetricLaplace: "Asymmetric Laplace"
        case .exponentiallyModifiedNormal: "Exponentially modified normal"
        case .generalizedLogistic: "Generalized logistic"
        case .exponential: "Exponential"
        case .gamma: "Gamma"
        case .weibull: "Weibull"
        case .lognormal: "Lognormal"
        case .logLogistic: "Log-logistic"
        case .inverseGaussian: "Inverse Gaussian"
        case .rayleigh: "Rayleigh"
        case .pareto: "Pareto"
        case .burr: "Burr (type XII)"
        case .halfNormal: "Half-normal"
        case .maxwell: "Maxwell"
        case .dagum: "Dagum (Burr type III)"
        case .generalizedGamma: "Generalized gamma"
        case .inverseGamma: "Inverse gamma"
        case .frechet: "Fréchet (inverse Weibull)"
        case .nakagami: "Nakagami"
        case .birnbaumSaunders: "Birnbaum–Saunders"
        case .gompertz: "Gompertz"
        case .exponentiatedWeibull: "Exponentiated Weibull"
        case .levy: "Lévy"
        case .chiSquared: "Chi-squared"
        case .generalizedPareto: "Generalized Pareto"
        case .foldedNormal: "Folded normal"
        case .halfCauchy: "Half-Cauchy"
        case .halfLogistic: "Half-logistic"
        case .pearsonVI: "Pearson type VI (beta prime)"
        case .beta: "Beta"
        case .kumaraswamy: "Kumaraswamy"
        case .logitNormal: "Logit-normal"
        case .poisson: "Poisson"
        case .negativeBinomial: "Negative binomial"
        case .geometric: "Geometric"
        case .binomial: "Binomial"
        case .zeroInflatedPoisson: "Zero-inflated Poisson"
        case .zeroInflatedNegativeBinomial: "Zero-inflated negative binomial"
        case .logarithmic: "Logarithmic"
        case .zeta: "Zeta (Zipf)"
        case .yuleSimon: "Yule–Simon"
        case .zeroTruncatedPoisson: "Zero-truncated Poisson"
        case .discreteUniform: "Discrete uniform"
        }
    }

    /// What it is known for, in one sentence.
    var use: LocalizedStringResource {
        switch self {
        case .normal: "Symmetric and bell-shaped: sums of many small influences, and errors of measurement."
        case .studentT: "Like the normal, with more values far from the middle."
        case .logistic: "Symmetric, with slightly heavier tails than the normal."
        case .laplace: "Symmetric with a sharp peak, such as errors that are mostly small and sometimes large."
        case .cauchy: "Symmetric with such heavy tails that it has no mean."
        case .gumbelMaximum: "The largest of many values, such as the highest flood of each year."
        case .gumbelMinimum: "The smallest of many values, such as the lowest temperature of each year."
        case .generalizedExtremeValue: "Largest values with light, medium or heavy tails. It contains the Gumbel distribution."
        case .skewNormal: "A normal distribution that leans to one side."
        case .uniform: "Every value between two limits is equally likely."
        case .johnsonSU: "A very flexible shape for any value, skewed or heavy-tailed."
        case .hyperbolicSecant: "Symmetric, between the logistic and the Laplace."
        case .asymmetricLaplace: "A sharp peak with tails of different length."
        case .exponentiallyModifiedNormal: "A normal value plus an exponential delay, such as reaction times."
        case .generalizedLogistic: "A logistic distribution that leans to one side."
        case .exponential: "Waiting times between events that happen at a constant rate."
        case .gamma: "Positive and skewed: waiting times, rainfall and costs."
        case .weibull: "Lifetimes and wind speeds, with a rate that rises or falls over time."
        case .lognormal: "Products of many influences, such as incomes and sizes of particles. Its logarithm is normal."
        case .logLogistic: "Durations whose rate first rises and then falls."
        case .inverseGaussian: "The time until a drifting process reaches a level."
        case .rayleigh: "The length of a vector with two normal parts, such as wave heights."
        case .pareto: "Values above a minimum where a few are very large, such as wealth."
        case .burr: "Flexible, positive and heavy-tailed, such as incomes."
        case .halfNormal: "The size of a normal value around 0, without its sign."
        case .maxwell: "The length of a vector with three normal parts, such as speeds of molecules."
        case .dagum: "Flexible and positive, often used for incomes."
        case .generalizedGamma: "Contains the gamma, Weibull and exponential distributions."
        case .inverseGamma: "One divided by a gamma value, with a heavy right tail."
        case .frechet: "Largest values with heavy tails."
        case .nakagami: "The strength of radio signals, and other positive values."
        case .birnbaumSaunders: "Lifetimes of materials that break from fatigue."
        case .gompertz: "Lifetimes whose risk grows exponentially with age."
        case .exponentiatedWeibull: "A Weibull distribution with a second shape."
        case .levy: "Positive values with an extremely heavy tail."
        case .chiSquared: "Sums of squared standard normal values."
        case .generalizedPareto: "What lies above a high threshold. It contains the Lomax and the exponential."
        case .foldedNormal: "The size of a normal value whose mean is not 0."
        case .halfCauchy: "Positive values with a very heavy tail."
        case .halfLogistic: "The size of a logistic value around 0."
        case .pearsonVI: "Flexible, positive and heavy-tailed. The F distribution has this shape."
        case .beta: "Shares and probabilities between 0 and 1."
        case .kumaraswamy: "Shares between 0 and 1, much like the beta."
        case .logitNormal: "Shares whose log odds are normal."
        case .poisson: "Events that happen independently at a constant rate. The mean equals the variance."
        case .negativeBinomial: "Counts that vary more than Poisson allows."
        case .geometric: "The number of failures before the first success."
        case .binomial: "Successes in a fixed number of trials, which is estimated. Counts that vary less than Poisson."
        case .zeroInflatedPoisson: "Poisson counts with extra zeros."
        case .zeroInflatedNegativeBinomial: "Negative binomial counts with extra zeros."
        case .logarithmic: "Counts from 1 where 1 is the most common, such as individuals per species."
        case .zeta: "Counts from 1 with a very long tail, such as how often words are used."
        case .yuleSimon: "Counts from 1 with a long tail, such as citations."
        case .zeroTruncatedPoisson: "Poisson counts where 0 cannot be seen, such as the nights of hotel guests."
        case .discreteUniform: "Every whole number between two limits is equally likely, such as a die."
        }
    }
}

extension DistributionKind.Support {
    var title: LocalizedStringResource {
        switch self {
        case .real: "Any value"
        case .positive: "Positive values"
        case .unit: "Between 0 and 1"
        case .counts: "Counts"
        }
    }
}

extension DistributionKind.Role {
    var title: LocalizedStringResource {
        switch self {
        case .mean: "Mean"
        case .standardDeviation: "Standard deviation"
        case .location: "Location"
        case .scale: "Scale"
        case .shape: "Shape"
        case .secondShape: "Second shape"
        case .degreesOfFreedom: "Degrees of freedom"
        case .minimum: "Minimum"
        case .maximum: "Maximum"
        case .median: "Median"
        case .logMean: "Mean of the logarithm"
        case .logDeviation: "Std. dev. of the logarithm"
        case .logitMean: "Mean of the log odds"
        case .logitDeviation: "Std. dev. of the log odds"
        case .rate: "Rate"
        case .size: "Size (dispersion)"
        case .probability: "Probability"
        case .extraZeros: "Share of extra zeros"
        case .trials: "Number of trials"
        case .tailMean: "Mean of the exponential part"
        case .asymmetry: "Asymmetry"
        }
    }
}

extension DistributionComparison.Criterion {
    var title: LocalizedStringResource {
        switch self {
        case .aicc: "AICc"
        case .aic: "AIC"
        case .bic: "BIC"
        case .logLikelihood: "Log-likelihood"
        case .andersonDarling: "Anderson–Darling"
        case .cramerVonMises: "Cramér–von Mises"
        case .kolmogorovSmirnov: "Kolmogorov–Smirnov"
        case .chiSquared: "Chi-squared"
        }
    }
}

extension DistributionProblem {
    var text: LocalizedStringResource {
        switch self {
        case .tooFewValues(let n): "Needs at least \(n) values."
        case .constant: "Every value is the same."
        case .needsPositive: "Needs values above 0."
        case .needsNonNegative: "Needs values of 0 or more."
        case .needsUnitInterval: "Needs values between 0 and 1, without 0 and 1 themselves."
        case .needsWholeNumbers: "Needs whole numbers of 0 or more."
        case .needsCountsFromOne: "Needs whole numbers of 1 or more."
        case .noFiniteMaximum: "No best fit of its own: it fits best at a limit, where it becomes a simpler distribution."
        case .notConverged: "The search for the best fit did not finish."
        }
    }
}
