import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The values to show beside the pointer.
struct PlotFound: Equatable {
    var lines: [String]
    /// Where the values are, if that is not under the pointer.
    var mark: CGPoint?
    /// A line across the plot at the place whose values are shown.
    var guide: CGPoint?
}

/// Where values stand in the plot's own area, and the reverse. Each system draws its axes itself.
protocol PlotScale {
    func place(x: Double) -> CGFloat?
    func place(y: Double) -> CGFloat?
    func number(atX place: CGFloat) -> Double?
    func number(atY place: CGFloat) -> Double?
}

extension PlotContent.Panel {
    /// Sectors start at the top and go clockwise.
    func sector(at p: CGPoint, in size: CGSize) -> PlotFound? {
        let x = p.x - size.width / 2, y = p.y - size.height / 2
        guard hypot(x, y) <= min(size.width, size.height) / 2 else { return nil }
        let turn = atan2(x, -y) / (2 * .pi)
        var left = turn < 0 ? turn + 1 : turn
        for s in sectors {
            left -= s.share
            if left <= 0 { return .init(lines: [s.name, String(localized: "\(s.value.formatted()) rows"), String(localized: "\(s.share.formatted(.percent.precision(.fractionLength(0...1)))) of all rows")]) }
        }
        return nil
    }
}

/// What the pointer finds in one panel.
struct PlotFinder {
    let panel: PlotContent.Panel
    let content: PlotContent
    let design: PlotDesign
    let proxy: any PlotScale
    let area: CGRect

    private var isFlipped: Bool { content.isFlipped }
    /// Histograms and bars are selected along the axis of their values or categories.
    var fullAxis: Axis? {
        guard [.histogram, .density, .cumulative, .bar, .timeSeries].contains(design.kind) else { return nil }
        return isFlipped ? .horizontal : .vertical
    }
    var canSelect: Bool { !panel.samples.isEmpty }

    private func screen(_ x: Double, _ y: Double) -> CGPoint? {
        guard let a = proxy.place(x: x), let b = proxy.place(y: y) else { return nil }
        return CGPoint(x: area.minX + a, y: area.minY + b)
    }

    private func values(_ p: CGPoint) -> (x: Double, y: Double)? {
        guard let x = proxy.number(atX: p.x - area.minX), let y = proxy.number(atY: p.y - area.minY) else { return nil }
        return (x, y)
    }

    func find(_ p: CGPoint) -> PlotFound? {
        var nearest: (distance: CGFloat, point: PlotContent.Point, at: CGPoint)?
        for point in panel.points where design.kind != .timeSeries {
            guard let at = screen(point.x, point.y) else { continue }
            let distance = hypot(at.x - p.x, at.y - p.y)
            if distance < min(nearest?.distance ?? .infinity, 14) { nearest = (distance, point, at) }
        }
        if let nearest { return .init(lines: describe(nearest.point), mark: nearest.at) }
        guard let here = values(p) else { return nil }
        // Of zones on top of each other, the smallest.
        let zone = panel.zones.filter { $0.x.contains(here.x) && $0.y.contains(here.y) }.min { size($0) < size($1) }
        if let zone { return .init(lines: zone.lines, guide: zone.middle.flatMap { screen($0, content.y.lowerBound) }) }
        return curves(here, p)
    }

    private func size(_ z: PlotContent.Zone) -> Double { (z.x.upperBound - z.x.lowerBound) * (z.y.upperBound - z.y.lowerBound) }

    private func describe(_ point: PlotContent.Point) -> [String] {
        let (a, b) = isFlipped ? (point.y, point.x) : (point.x, point.y)
        var lines: [String] = []
        if design.kind.hasGroupsOnAxis {
            let names = (isFlipped ? content.yTicks : content.xTicks) ?? [], place = Int(a.rounded())
            if names.indices.contains(place), !names[place].name.isEmpty { lines.append(names[place].name) }
            if !content.series.isEmpty { lines.append(content.series[point.series]) }
            if let own = point.detail { return lines + own }
            return lines + ["\(valueName): \(Format.number(b))"]
        }
        if !content.series.isEmpty { lines.append(content.series[point.series]) }
        lines += ["\(content.xLabel): \(content.isDate ? content.day(a) : Format.number(a))", "\(content.yLabel): \(Format.number(b))"]
        return lines + (point.detail ?? [])
    }

    private var valueName: String { isFlipped ? content.xLabel : content.yLabel }

    /// The height of every curve at the pointer.
    private func curves(_ here: (x: Double, y: Double), _ p: CGPoint) -> PlotFound? {
        guard [.density, .cumulative, .line, .scatter, .bubble].contains(design.kind) else { return nil }
        var lines: [String] = []
        for path in panel.paths where !path.isInk && !path.isDashed && !path.isThin {
            guard let y = path.value(at: here.x, isStep: design.kind == .cumulative) else { continue }
            let shown = design.kind == .cumulative ? y.formatted(.percent.precision(.fractionLength(0...1))) : Format.number(y)
            lines.append((content.series.isEmpty ? design.kind == .scatter || design.kind == .bubble ? String(localized: "Trend") : content.yLabel : content.series[path.series]) + ": " + shown)
        }
        guard !lines.isEmpty else { return nil }
        return .init(lines: ["\(content.xLabel): \(content.isDate ? content.day(here.x) : Format.number(here.x))"] + lines, guide: p)
    }

    /// Counts all rows inside, also those whose points were left out of the drawing.
    func summary(_ r: CGRect) -> [String] {
        guard let a = values(CGPoint(x: r.minX, y: r.maxY)), let b = values(CGPoint(x: r.maxX, y: r.minY)) else { return [] }
        let xs = min(a.x, b.x)...max(a.x, b.x), ys = min(a.y, b.y)...max(a.y, b.y)
        let along = isFlipped ? ys : xs, across = isFlipped ? xs : ys, isOneWay = fullAxis != nil
        let inside = panel.samples.filter { along.contains($0.x) && (isOneWay || across.contains($0.y)) }, all = panel.samples.count
        var lines = [String(localized: "\(inside.count) of \(all) rows (\((Double(inside.count) / Double(max(1, all))).formatted(.percent.precision(.fractionLength(0...1)))))")]
        func between(_ name: String, _ v: ClosedRange<Double>, _ isDate: Bool = false) -> String {
            isDate ? "\(name): \(content.day(v.lowerBound)) – \(content.day(v.upperBound))" : "\(name): \(Format.number(v.lowerBound)) – \(Format.number(v.upperBound))"
        }
        func mean(_ name: String, _ v: [Double]) { if !v.isEmpty { lines.append(String(localized: "Mean of \(name): \(Format.number(v.reduce(0, +) / Double(v.count)))")) } }
        switch design.kind {
        case .bar: break
        case .timeSeries:
            lines.append(between(content.xLabel, along, content.isDate))
            if design.y != nil { mean(content.valueName, inside.map(\.y)) }
        case .histogram, .density, .cumulative:
            lines.append(between(isFlipped ? content.yLabel : content.xLabel, along))
            mean(isFlipped ? content.yLabel : content.xLabel, inside.map(\.x))
        case .heatmap: break
        case .box, .violin, .strip, .means:
            lines.append(between(content.valueName, across))
            mean(content.valueName, inside.map(\.y))
        default:
            lines += [between(content.xLabel, along, content.isDate), between(content.valueName, across)]
            if !content.isDate, design.kind != .quantiles { mean(content.xLabel, inside.map(\.x)) }
            mean(content.valueName, inside.map(\.y))
        }
        if content.series.count > 1 {
            for (s, name) in content.series.enumerated().prefix(6) { lines.append("\(name): \(inside.count { $0.series == s })") }
        }
        return lines
    }
}
