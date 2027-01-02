import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// Every model of a group, fitted to the same rows.
struct ComparisonResult: Identifiable, Sendable {
    struct Problem: Error { let message: String }

    struct Entry: Identifiable, Sendable {
        let family: ModelFamily
        let outcome: Result<ModelResult, Problem>
        var id: ModelFamily { family }
        var result: ModelResult? { try? outcome.get() }
    }

    let id = UUID()
    let outcomeName: String
    let entries: [Entry]

    var fits: [ModelResult] { entries.compactMap(\.result) }

    /// The reason every model failed, if it is the same one.
    var commonProblem: String? {
        let messages = Set(entries.compactMap { if case .failure(let problem) = $0.outcome { problem.message } else { nil } })
        return messages.count == 1 ? messages.first : nil
    }
}

extension ModelComparison.Criterion {
    var title: LocalizedStringResource {
        switch self {
        case .aic: "AIC"
        case .bic: "BIC"
        case .logLikelihood: "Log-likelihood"
        case .areaUnderROC: "ROC area"
        case .shareCorrect: "Correct"
        }
    }

    var note: LocalizedStringKey {
        switch self {
        case .aic: "Lower is better. AIC rewards fit and penalises extra parameters. A difference below about 2 is too small to prefer one model."
        case .bic: "Lower is better. BIC penalises extra parameters more strongly than AIC, so it favours simpler models."
        case .logLikelihood: "Higher is better. There is no penalty for extra parameters, so this favours larger models."
        case .areaUnderROC: "Higher is better. It is the chance that a row with the event gets a higher probability than a row without it."
        case .shareCorrect: "Higher is better. It is the share of rows whose most likely category is the one observed."
        }
    }

    func text(_ value: Double) -> String {
        switch self {
        case .aic, .bic, .logLikelihood: value.formatted(.number.precision(.fractionLength(2)))
        case .areaUnderROC: Format.number(value)
        case .shareCorrect: Format.percent(value)
        }
    }
}
