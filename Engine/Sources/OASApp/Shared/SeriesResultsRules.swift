import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The automatic models of both families, each fitted without the last values.
struct SeriesComparison: Identifiable, Sendable {
    struct Entry: Identifiable, Sendable {
        let kind: SeriesKind
        let outcome: Result<SeriesReport, ComparisonResult.Problem>
        var id: SeriesKind { kind }
        var report: SeriesReport? { try? outcome.get() }
    }

    let id = UUID()
    let entries: [Entry]
    var reports: [SeriesReport] { entries.compactMap(\.report) }
}

/// How well models forecast the same values that none of them has seen, best first.
struct SeriesRanks {
    struct Line: Identifiable {
        let id: Int
        let name: String
        let report: SeriesReport
        let accuracy: SeriesAccuracy
    }

    let lines: [Line]
    private let steps: Int
    static let headers = [String(localized: "Rank"), String(localized: "Model"), "MAE", "RMSE", "MAPE", "MASE"]

    init(_ items: [(String, SeriesReport)]) {
        lines = items.enumerated().compactMap { i, item in item.1.fit.holdoutAccuracy.map { Line(id: i, name: item.0, report: item.1, accuracy: $0) } }
            .sorted { $0.accuracy.meanAbsolute < $1.accuracy.meanAbsolute }
        steps = items.first?.1.fit.forecasts.count ?? 0
    }

    var note: LocalizedStringResource {
        "Lower is better. These are the errors of the forecasts for the last \(steps) values, which the models have not seen. The list is in the order of MAE, the average error. MASE below 1 is better than repeating the last value, or the last season.\(steps < 8 ? " With so few values the order can be chance." : "")"
    }

    /// Why the forecasts of these models cannot be compared, if so.
    static func problem(_ reports: [SeriesReport]) -> LocalizedStringKey? {
        guard let first = reports.first?.fit else { return nil }
        if reports.contains(where: { $0.fit.data.name != first.data.name }) { return "The models have different outcomes, so their forecasts cannot be compared." }
        if reports.contains(where: { $0.fit.model.isExplanation }) { return "Interrupted time series and regressions with Newey–West errors forecast nothing, so they cannot be compared with other time series models here." }
        if reports.contains(where: { $0.fit.holdoutAccuracy == nil }) {
            return "Time series models are compared by how well they forecast values they have not seen. Fit each of them with the same number of last values kept aside, in the Forecast card of the Model screen."
        }
        if reports.contains(where: { $0.fit.forecasts.map(\.label) != first.forecasts.map(\.label) || $0.fit.forecasts.map(\.observed) != first.forecasts.map(\.observed) }) {
            return "The models were checked on different values. Keep the same number of last values aside in each of them."
        }
        return nil
    }

    static func values(_ a: SeriesAccuracy) -> [String] {
        [Format.number(a.meanAbsolute), Format.number(a.rootMeanSquare), a.meanAbsolutePercent.map(Format.percent) ?? "–", a.scaled.map(Format.number) ?? "–"]
    }
}
