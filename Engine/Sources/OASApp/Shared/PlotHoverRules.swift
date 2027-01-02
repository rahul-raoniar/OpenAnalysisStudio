import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension PlotContent.Path {
    /// The height of the line at x, or nil beyond its ends.
    func value(at x: Double, isStep: Bool) -> Double? {
        guard let first = points.first, let last = points.last, x >= first.x, x <= last.x else { return nil }
        // The last point that is not to the right of x.
        var low = 0, high = points.count - 1
        while low < high { let middle = (low + high + 1) / 2; if points[middle].x <= x { low = middle } else { high = middle - 1 } }
        guard !isStep, low + 1 < points.count, points[low + 1].x > points[low].x else { return points[low].y }
        let a = points[low], b = points[low + 1]
        return a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
    }
}
