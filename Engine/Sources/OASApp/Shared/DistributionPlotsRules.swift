import Foundation
import OASData
import OASDistributions
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The numbers behind the plots of one comparison and the fit that is shown.
struct DistributionPlotData: Sendable {
    struct Curve: Identifiable, Sendable {
        let kind: DistributionKind
        let points: [ModelResult.Point]
        var id: DistributionKind { kind }
    }

    var bins: [PlotStatistics.Bin] = []
    /// The height of a bar is its share of all values divided by its width, as of a density.
    var heights: [Double] = []
    var curves: [Curve] = []
    var counts: [ModelResult.CountShare] = []
    var quantiles: [ModelResult.Point] = []
    var probabilities: [ModelResult.Point] = []
    var observed: [ModelResult.Point] = []
    var cumulative: [ModelResult.Point] = []
    /// Values too far out to draw.
    var hidden = 0

    /// `fits` begins with the one that is shown.
    init(_ sorted: [Double], _ fits: [FittedDistribution]) {
        guard let fit = fits.first, let low = sorted.first, let high = sorted.last else { return }
        let n = Double(sorted.count)
        if fit.kind.isCount {
            let first = max(0, Int(low) - 1), last = min(Int(high) + 1, first + 40), expected = fit.density((first...last).map(Double.init))
            var seen: [Double: Int] = [:]
            for x in sorted { seen[x, default: 0] += 1 }
            for (i, k) in (first...last).enumerated() {
                counts.append(.init(count: k, share: Double(seen[Double(k)] ?? 0) / n, isObserved: true))
                counts.append(.init(count: k, share: expected[i], isObserved: false))
            }
            hidden = sorted.count { $0 > Double(last) }
            return
        }
        // A few extreme values would squeeze all others into one bar.
        let q1 = sorted[sorted.count / 4], q3 = sorted[sorted.count * 3 / 4], reach = 6 * (q3 - q1)
        let from = reach > 0 ? max(low, q1 - reach) : low, to = reach > 0 ? min(high, q3 + reach) : high
        let inside = sorted.filter { $0 >= from && $0 <= to }
        hidden = sorted.count - inside.count
        let suggested = min(60, max(5, PlotStatistics.suggestedBins(inside)))
        if let whole = PlotStatistics.wholeNumberBins(inside, suggested: suggested) { bins = PlotStatistics.histogram(inside, bins: whole.bins, over: whole.range) }
        else { bins = PlotStatistics.histogram(inside, bins: suggested) }
        heights = bins.map { Double($0.count) / n / ($0.upper - $0.lower) }
        let start = bins.first!.lower, end = bins.last!.upper, x = (0...300).map { start + (end - start) * (Double($0) + 0.5) / 301 }
        // A density can be infinite at the end of its range.
        let ceiling = 1.6 * (heights.max() ?? 1)
        curves = fits.map { f in
            Curve(kind: f.kind, points: zip(x, f.density(x)).enumerated().compactMap { i, p in p.1.isFinite && p.1 <= ceiling ? .init(id: i, x: p.0, y: p.1) : nil })
        }
        cumulative = zip(x, fit.cumulative(x)).enumerated().map { .init(id: $0, x: $1.0, y: $1.1) }
        // Every value of a small sample, and evenly chosen ones of a large sample.
        let count = min(400, sorted.count), places = (0..<count).map { count == 1 ? 0 : $0 * (sorted.count - 1) / (count - 1) }
        let shares = places.map { (Double($0) + 0.5) / n }, values = places.map { sorted[$0] }
        quantiles = zip(fit.quantiles(shares), values).enumerated().compactMap { i, p in p.0.isFinite && p.1 >= from && p.1 <= to ? .init(id: i, x: p.0, y: p.1) : nil }
        probabilities = zip(fit.cumulative(values), shares).enumerated().map { .init(id: $0, x: $1.0, y: $1.1) }
        observed = zip(values, shares).enumerated().compactMap { i, p in p.0 >= from && p.0 <= to ? .init(id: i, x: p.0, y: p.1) : nil }
    }
}
