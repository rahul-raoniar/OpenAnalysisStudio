import Foundation
import OASCore
import OASData
import OASModels

/// A fitted model with the points its plots need, prepared off the main thread.
struct ModelResult: Identifiable, Sendable {
    struct Point: Identifiable, Sendable {
        let id: Int
        let x: Double
        let y: Double
    }

    struct CountShare: Identifiable, Sendable {
        let count: Int
        let share: Double
        let isObserved: Bool
        var id: Int { count * 2 + (isObserved ? 1 : 0) }
    }

    let id = UUID()
    let fit: FittedModel
    /// The data as they were read for this model, to fit it again.
    let columns: [DataColumn]
    /// Linear and mixed models: fitted value against residual.
    private(set) var residuals: [Point] = []
    /// Linear and mixed models: normal quantile against standardised residual. Empty with random parameters.
    private(set) var quantiles: [Point] = []
    /// Count models: each count against the share of rows with it, observed and fitted.
    private(set) var countShares: [CountShare] = []
    /// Binary models: false against true positive rate.
    private(set) var roc: [Point] = []
    /// Binary models: mean predicted against observed share, in ten equal groups.
    private(set) var calibration: [Point] = []
    /// Set when only some of the points are drawn.
    private(set) var isThinned = false

    private static let maximumPoints = 1500

    init(_ fit: FittedModel, columns: [DataColumn]) {
        self.fit = fit
        self.columns = columns
        let n = fit.observations, y = fit.design.y, p = fit.fitted
        func thinned(_ points: [Point]) -> [Point] {
            guard points.count > Self.maximumPoints else { return points }
            let step = Double(points.count - 1) / Double(Self.maximumPoints - 1)
            return (0..<Self.maximumPoints).map { points[Int((Double($0) * step).rounded())] }
        }
        if let sigma = fit.residualStandardError {
            let errors = zip(y, p).map(-)
            isThinned = n > Self.maximumPoints
            residuals = thinned(errors.indices.map { Point(id: $0, x: p[$0], y: errors[$0]) })
            // With random parameters the residuals of a linear model differ in spread from row to row, so one scale does not suit them.
            if fit.specification.effects == .randomParameters { return }
            quantiles = thinned(errors.sorted().enumerated().map { Point(id: $0, x: Double($0), y: $1 / sigma) })
                .map { Point(id: $0.id, x: Distributions.normalQuantile(($0.x + 0.5) / Double(n)), y: $0.y) }
        } else if fit.family.isCount {
            // Counts beyond the usual range are left off the plot.
            let sorted = y.sorted()
            let largest = max(1, min(30, Int(sorted[Int(0.98 * Double(n - 1))])))
            for (count, share) in fit.countShares(upTo: largest).enumerated() {
                let observed = Double(y.count { $0 == Double(count) }) / Double(n)
                countShares.append(CountShare(count: count, share: observed, isObserved: true))
                countShares.append(CountShare(count: count, share: share, isObserved: false))
            }
        } else if fit.family.isBinary {
            let order = p.indices.sorted { p[$0] > p[$1] }
            let events = y.reduce(0, +), others = Double(n) - events
            var hits = 0.0, curve = [Point(id: 0, x: 0, y: 0)]
            for (k, i) in order.enumerated() {
                hits += y[i]
                // Tied probabilities form one step.
                if k + 1 < n, FittedModel.areTied(p[order[k + 1]], p[i]) { continue }
                curve.append(Point(id: k + 1, x: (Double(k + 1) - hits) / others, y: hits / events))
            }
            roc = thinned(curve)
            let groups = min(10, n)
            calibration = (0..<groups).map { g in
                let members = order[(g * n / groups)..<((g + 1) * n / groups)], size = Double(members.count)
                return Point(id: g, x: members.reduce(0) { $0 + p[$1] } / size,
                             y: members.reduce(0) { $0 + y[$1] } / size)
            }
        }
    }
}

/// Number formats for results tables.
enum Format {
    static func number(_ x: Double) -> String {
        guard x.isFinite else { return "–" }
        let size = abs(x)
        if size != 0, size < 0.001 || size >= 1e7 {
            return x.formatted(.number.notation(.scientific).precision(.fractionLength(3)))
        }
        return x.formatted(.number.precision(.fractionLength(size >= 1000 ? 1 : size >= 100 ? 2 : size >= 1 ? 3 : 4)))
    }

    /// A value from the data, such as a minimum, without decimals it does not have.
    static func value(_ x: Double) -> String {
        let size = abs(x)
        if size != 0, size < 0.001 || size >= 1e7 { return number(x) }
        return x.formatted(.number.precision(.fractionLength(0...(size >= 1000 ? 1 : size >= 1 ? 3 : 4))))
    }

    /// Test statistics.
    static func statistic(_ x: Double) -> String { !x.isFinite ? "–" : x.formatted(.number.precision(.fractionLength(2))) }

    /// Keeps enough decimals that a ratio close to 1 does not read as exactly 1.
    static func ratio(_ x: Double) -> String {
        abs(x - 1) < 0.001 ? x.formatted(.number.precision(.fractionLength(6))) : number(x)
    }

    static func p(_ p: Double) -> String {
        !p.isFinite ? "–" : p < 0.001 ? "< 0.001" : p.formatted(.number.precision(.fractionLength(3)))
    }

    static func percent(_ x: Double) -> String { !x.isFinite ? "–" : x.formatted(.percent.precision(.fractionLength(1))) }
}
