import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension TimePeriod {
    var title: LocalizedStringResource {
        switch self {
        case .hour: "Hour"
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .quarter: "Quarter"
        case .year: "Year"
        }
    }
}

extension SeriesDraft {
    func errorNote(_ data: SeriesData?) -> LocalizedStringResource? {
        guard let data else { return nil }
        return switch errors(data) {
        case .neweyWest where data.count < 100: "With \(data.count) values, Newey–West limits are usually too narrow."
        case .independent where data.count > 12: "If the errors depend on each other, these limits are much too narrow."
        default: data.count < 24 ? "At least 24 values are advised. There are \(data.count)." : nil
        }
    }

    /// What the line above the button says: what is missing, or what comes out.
    func hint(_ preview: Result<SeriesData, SeriesProblem>?) -> LocalizedStringResource {
        if let missing = missing(try? preview?.get()) { return missing }
        if case .failure = preview { return "The series cannot be used yet. The Time card says why." }
        return kind?.forecasts == true ? "Forecasts come with 80% and 95% intervals." : "Coefficients come with 95% intervals."
    }
}
