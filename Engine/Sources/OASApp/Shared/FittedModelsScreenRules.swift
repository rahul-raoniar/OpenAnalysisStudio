import Foundation
import OASCore
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// A result of either kind of model.
enum KeptResult: Identifiable, Sendable {
    case model(ModelResult), series(SeriesReport)

    var id: UUID { switch self { case .model(let r): r.id; case .series(let r): r.id } }
    var title: String { switch self { case .model(let r): String(localized: r.fit.family.title); case .series(let r): r.name } }
    var columns: [DataColumn] { switch self { case .model(let r): r.columns; case .series(let r): r.columns } }
    var saved: SavedModels.Model.Result { switch self { case .model(let r): .model(r.fit); case .series(let r): .series(r.fit) } }
    var model: ModelResult? { if case .model(let r) = self { r } else { nil } }
    var fit: FittedModel? { if case .model(let r) = self { r.fit } else { nil } }
    var report: SeriesReport? { if case .series(let r) = self { r } else { nil } }
}

/// A model that was fitted since the data were opened.
struct FittedEntry: Identifiable {
    let id: Int
    var name: String
    let result: KeptResult
}

extension FittedEntry {
    /// Time series models of different kinds cannot be compared by AIC, so their forecasts are judged, if they were checked.
    var measure: String? {
        switch result {
        case .model(let model): "AIC \(Format.number(model.fit.aic))"
        case .series(let report): report.fit.holdoutAccuracy.map { String(localized: "Average error \(Format.number($0.meanAbsolute))") }
        }
    }

    var description: String {
        switch result {
        case .model(let model): description(model.fit)
        case .series(let report): description(report.fit)
        }
    }

    private func description(_ fit: SeriesFit) -> String {
        let data = fit.data, predictors = data.predictorNames.isEmpty ? "" : String(localized: " on \(data.predictorNames.formatted(.list(type: .and)))")
        let ahead = fit.forecasts.isEmpty ? "" : fit.holdoutAccuracy == nil ? String(localized: ", \(fit.forecasts.count) forecasts") : String(localized: ", checked on the last \(fit.forecasts.count)")
        return String(localized: "\(data.name)\(predictors). \(data.count.formatted()) values\(ahead)")
    }

    private func description(_ fit: FittedModel) -> String {
        let variables = (fit.design.terms.map(\.name) + fit.design.products.map(\.name)).formatted(.list(type: .and))
        let effects = switch fit.specification.effects {
        case .none where fit.family != .mixed: ""
        case .none, .mixed: String(localized: ", random effects by \(fit.design.groupVariable ?? "")")
        case .randomParameters: String(localized: ", random parameters, \(fit.specification.draws) draws")
        }
        return String(localized: "\(fit.outcomeName) on \(variables)\(effects). \(fit.observations.formatted()) rows")
    }
}

/// The coefficients and fit of several models in one table, as in a paper.
struct SideBySide {
    let entries: [FittedEntry]
    /// Of the same entries.
    let fits: [FittedModel]

    struct Line: Identifiable {
        let id: String
        let name: String
        var values: [String]
    }

    /// Why the likelihoods of these models cannot be compared, if so.
    static func problem(_ fits: [FittedModel]) -> LocalizedStringKey? {
        let first = fits[0]
        func type(_ fit: FittedModel) -> OutcomeType? { OutcomeType(fit.family) }
        if fits.contains(where: { $0.specification.outcome != first.specification.outcome || type($0) != type(first) }) {
            return "The models have different outcomes or treat the outcome differently, so do not compare their AIC, BIC or log-likelihood."
        }
        if fits.contains(where: { $0.design.rows != first.design.rows }) {
            return "The models use different rows, because of missing values. Do not compare their AIC, BIC or log-likelihood. To compare models on the same rows, select several on the Model screen."
        }
        if fits.contains(where: { $0.specification.status != first.specification.status || $0.family.isSurvival && $0.specification.event != first.specification.event }) {
            return "The models count different durations as ended, so do not compare their AIC, BIC or log-likelihood."
        }
        if fits.contains(where: { !ModelComparison.canRank($0.family) }), Set(fits.map(\.family)).count > 1 {
            return "The likelihood of Cox is on a different scale, so do not compare its AIC, BIC or log-likelihood with the others."
        }
        return nil
    }

    func coefficients(_ fits: [FittedModel]) -> [Line] {
        var lines: [Line] = [], places: [String: Int] = [:]
        func set(_ name: String, _ model: Int, _ value: Double, _ error: Double) {
            let place = places[name] ?? {
                lines.append(Line(id: "c:" + name, name: name, values: Array(repeating: "", count: fits.count)))
                places[name] = lines.count - 1
                return lines.count - 1
            }()
            lines[place].values[model] = error.isFinite ? "\(Format.number(value)) (\(Format.number(error)))" : Format.number(value)
        }
        func name(_ e: Estimate) -> String {
            (e.category.map { "\($0): " } ?? "") + e.variable + (e.level.map { " = \($0)" } ?? "") + (e.reference.map { String(localized: " (compared with \($0))") } ?? "")
        }
        for (i, fit) in fits.enumerated() { for e in fit.shownCoefficients { set(name(e), i, e.value, e.standardError) } }
        for (i, fit) in fits.enumerated() {
            let part = fit.family.isZeroInflated ? String(localized: "Extra zeros") : String(localized: "Dispersion")
            for e in fit.secondCoefficients { set("\(part): \(name(e))", i, e.value, e.standardError) }
        }
        for (i, fit) in fits.enumerated() { for e in fit.extraParameters { set(fit.title(e), i, e.value, e.standardError) } }
        return lines
    }

    func measures(_ fits: [FittedModel]) -> [Line] {
        func text(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(2))) }
        return [
            Line(id: "rows", name: String(localized: "Rows used"), values: fits.map { $0.observations.formatted() }),
            Line(id: "parameters", name: String(localized: "Parameters"), values: fits.map { $0.parameterCount.formatted() }),
            Line(id: "loglik", name: String(localized: "Log-likelihood"), values: fits.map { text($0.logLikelihood) }),
            Line(id: "AIC", name: "AIC", values: fits.map { text($0.aic) }),
            Line(id: "BIC", name: "BIC", values: fits.map { text($0.bic) }),
        ]
    }
}

extension SavedModels {
    /// The models with the data they were fitted to.
    init(_ entries: [FittedEntry], of file: LoadedFile) {
        self.init(dataName: file.name, models: entries.map { .init(name: $0.name, result: $0.result.saved, columns: $0.result.columns) }, isExample: file.isExample)
    }

    /// The name that is suggested for the file.
    static func fileName(_ entries: [FittedEntry], of file: LoadedFile) -> String {
        entries.count == 1 ? entries[0].name : String(localized: "\((file.name as NSString).deletingPathExtension) models")
    }
}
