import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// A point of a line over time.
struct SeriesPoint: Identifiable {
    let id: Int, x: Double, y: Double

    static func list(_ x: [Double], _ y: [Double?]) -> [SeriesPoint] { zip(x, y).enumerated().compactMap { i, p in p.1.map { SeriesPoint(id: i, x: p.0, y: $0) } } }
}

extension SeriesData {
    /// About six names along the axis of time, which goes on for `ahead` steps.
    func ticks(from first: Int = 0, ahead: Int = 0) -> [PlotContent.Tick] {
        let end = count + ahead, step = max(1, Int((Double(end - first) / 6).rounded(.up)))
        return stride(from: first, to: end, by: step).map { i in
            i < count ? .init(value: places[i], name: labels[i]) : .init(value: place(ahead: i - count + 1), name: label(ahead: i - count + 1))
        }
    }
}

extension SeriesPath {
    var note: LocalizedStringResource? {
        switch kind {
        case .volatility: "The standard deviation of the errors at each time. Orange: the forecast."
        case .probability: "Between 0 and 1, from all values of the series. Orange: the forecast."
        case .effect: "How far the model lies from what was expected without the change. The band is the 95% interval at each time."
        default: lower == nil ? nil : "The band is the 95% interval."
        }
    }
}
