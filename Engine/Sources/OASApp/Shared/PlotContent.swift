import Foundation
import OASData
import OASModels

/// A plot as shapes with coordinates, prepared off the main thread. Categories stand at 0, 1, 2 and so on, with their names as ticks.
struct PlotContent: Sendable {
    struct Rect: Identifiable, Sendable {
        let id: Int
        var x: ClosedRange<Double>, y: ClosedRange<Double>
        var series = 0
        /// From -1 to 1 for the colour of a heat map; nil for the colour of the series.
        var level: Double?
        var text = ""
    }
    struct Point: Identifiable, Sendable {
        let id: Int
        var x: Double, y: Double
        var series = 0
        /// From 0 to 1, for bubbles.
        var size: Double?
        /// Further lines for the pointer.
        var detail: [String]?
    }
    /// A part of the plot with the lines that the pointer shows there.
    struct Zone: Sendable {
        var x: ClosedRange<Double>, y: ClosedRange<Double>, lines: [String]
        /// Where a line across the plot shows what the lines belong to.
        var middle: Double?
    }
    /// A row, to count those in a selection. Groups on an axis have the place of their name.
    struct Sample: Sendable { let x: Double, y: Double, series: Int }
    struct Path: Identifiable, Sendable {
        let id: Int
        var points: [Point]
        var series = 0
        var isDashed = false, isThin = false, isInk = false, isFaint = false
    }
    /// A filled shape between two edges, along y if it is upright.
    struct Band: Identifiable, Sendable {
        struct Slice: Identifiable, Sendable { let id: Int, at: Double, low: Double, high: Double }
        let id: Int
        var slices: [Slice]
        var series = 0
        var isUpright = false, isFaint = false
    }
    struct Sector: Identifiable, Sendable { let id: Int, name: String, value: Double, share: Double }
    struct Tick: Equatable, Sendable { let value: Double, name: String }

    struct Panel: Identifiable, Sendable {
        let id: Int
        let title: String
        var rects: [Rect] = [], points: [Point] = [], paths: [Path] = [], bands: [Band] = [], sectors: [Sector] = []
        var zones: [Zone] = [], samples: [Sample] = []
        var isEmpty: Bool { rects.isEmpty && points.isEmpty && paths.isEmpty && bands.isEmpty && sectors.isEmpty }
    }

    var panels: [Panel] = []
    /// The names in the legend.
    var series: [String] = []
    var xLabel = "", yLabel = ""
    var xTicks: [Tick]?, yTicks: [Tick]?
    var x = 0.0...1, y = 0.0...1
    var notes: [String] = []
    /// Whether x and y changed places, and whether x holds dates.
    var isFlipped = false, isDate = false
    /// The variable whose values are summarised.
    var valueName = ""

    func day(_ serial: Double) -> String { ExcelDate(serial: serial.rounded()).description }

    static let mostCategories = 30, mostSeries = 12, mostPanels = 12, mostPoints = 4000, mostBins = 200
}

extension PlotContent {
    init(_ design: PlotDesign, _ columns: [DataColumn]) {
        var builder = PlotBuilder(design: design, columns: columns)
        self = builder.build()
    }
}

private struct PlotBuilder {
    let design: PlotDesign
    let columns: [DataColumn]
    private var content = PlotContent()
    private var nextID = 0
    private var shownPeriod: TimePeriod?

    init(design: PlotDesign, columns: [DataColumn]) {
        self.design = design
        self.columns = columns
    }

    /// The categories of a variable, the most frequent ones if there are too many.
    private struct Groups {
        var names: [String]
        /// The place of each row's category, or nil without one that is shown.
        var ofRow: [Int?]
    }

    private mutating func id() -> Int {
        nextID += 1
        return nextID
    }

    private mutating func groups(_ column: Int?, most: Int, sorted: Bool = false) -> Groups? {
        guard let column else { return nil }
        let c = columns[column], counts = c.levelCounts
        var order = Array(c.levels.indices)
        if order.count > most || sorted { order.sort { (counts[$0], $1) > (counts[$1], $0) } }
        if order.count > most {
            content.notes.append(String(localized: "“\(c.name)” has \(order.count) categories. The \(most) most frequent ones are shown."))
            order = Array(order.prefix(most))
            if !sorted { order.sort() }
        }
        let places = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        return Groups(names: order.map { c.levels[$0] }, ofRow: c.levelIndices.map { $0.flatMap { places[$0] } })
    }

    private func numbers(_ column: Int?) -> [Double?] {
        guard let column else { return [] }
        let c = columns[column]
        if c.kind == .date { return c.cells.map { if case .date(let day) = $0 { day.serial } else { nil } } }
        return c.numbers ?? c.cells.map { _ in nil }
    }

    private func name(_ column: Int?) -> String { column.map { columns[$0].name } ?? "" }

    mutating func build() -> PlotContent {
        if design.kind == .correlation { correlations() } else if design.kind.isMatrix { associations() } else if design.kind == .pie { pie() } else { panels() }
        return content
    }

    private mutating func panels() {
        let kind = design.kind, rowCount = columns.first?.cells.count ?? 0
        let facets = groups(design.facet, most: PlotContent.mostPanels), series = kind == .heatmap ? nil : groups(design.group, most: PlotContent.mostSeries)
        content.series = series?.names ?? []
        let places = kind.hasGroupsOnAxis ? groups(design.x, most: PlotContent.mostCategories, sorted: design.isSorted) : nil
        let xs = kind.hasGroupsOnAxis ? [] : numbers(design.x), ys = kind == .bar ? [] : numbers(design.y), sizes = kind == .bubble ? numbers(design.size) : []
        // Rows that have every value the plot needs.
        let rows = (0..<rowCount).filter { i in
            (facets == nil || facets!.ofRow[i] != nil) && (series == nil || series!.ofRow[i] != nil) && (places == nil || places!.ofRow[i] != nil)
                && (kind == .heatmap || (xs.isEmpty || xs[i] != nil) && (ys.isEmpty || ys[i] != nil) && (sizes.isEmpty || sizes[i] != nil))
                && !(design.xIsLogarithmic && !xs.isEmpty && xs[i]! <= 0) && !(design.yIsLogarithmic && !ys.isEmpty && ys[i]! <= 0)
        }
        if design.xIsLogarithmic || design.yIsLogarithmic { content.notes.append(String(localized: "Values of 0 or below cannot be shown on a logarithmic axis and are left out.")) }
        guard !rows.isEmpty else { return }
        let split = Dictionary(grouping: rows) { facets?.ofRow[$0] ?? 0 }, titles = facets?.names ?? [""]
        let shared = kind == .heatmap ? cells(rows) : nil
        let drawn = kind == .histogram ? rows.map { xs[$0]! } : [], (bins, range, isWhole) = Self.bins(drawn, design.bins, PlotStatistics.suggestedBins(drawn), most: PlotContent.mostBins)
        // Few enough whole numbers are all named under their bars.
        if isWhole, bins <= 15, range.upperBound - range.lowerBound == Double(bins) {
            content.xTicks = (0..<bins).map { let x = range.lowerBound + 0.5 + Double($0); return .init(value: x, name: x.formatted()) }
        }
        let largest = sizes.compactMap { $0 }.map(abs).max() ?? 1
        for (p, title) in titles.enumerated() {
            let members = split[p] ?? []
            var panel = PlotContent.Panel(id: p, title: title)
            func of(_ s: Int) -> [Int] { series == nil ? members : members.filter { series!.ofRow[$0] == s } }
            let all = 0..<max(1, series?.names.count ?? 1)
            panel.samples = members.compactMap { i in
                let s = series?.ofRow[i] ?? 0
                if let shared {
                    guard let a = shared.x.middle(i), let b = shared.y.middle(i) else { return nil }
                    return .init(x: a, y: b, series: s)
                }
                return .init(x: kind.hasGroupsOnAxis ? Double(places?.ofRow[i] ?? 0) : xs[i]!, y: ys.isEmpty ? 0 : ys[i]!, series: s)
            }
            switch kind {
            case .histogram: histogram(&panel, all.map { of($0).map { xs[$0]! } }, bins, range, isWhole)
            case .density:
                for s in all {
                    let v = of(s).map { xs[$0]! }
                    guard let h = PlotStatistics.bandwidth(v) else { continue }
                    let low = v.min()! - 3 * h, high = v.max()! + 3 * h, at = (0...200).map { low + (high - low) * Double($0) / 200 }
                    let d = PlotStatistics.density(v, bandwidth: h, at: at)
                    panel.bands.append(.init(id: id(), slices: at.indices.map { .init(id: $0, at: at[$0], low: 0, high: d[$0]) }, series: s, isFaint: true))
                    panel.paths.append(.init(id: id(), points: line(at, d), series: s))
                }
            case .cumulative:
                for s in all {
                    let v = of(s).map { xs[$0]! }.sorted()
                    guard !v.isEmpty else { continue }
                    var points = [PlotContent.Point(id: 0, x: v[0], y: 0)], share = 0.0
                    for i in v.indices where i == v.count - 1 || v[i + 1] != v[i] {
                        points.append(.init(id: points.count, x: v[i], y: share))
                        share = Double(i + 1) / Double(v.count)
                        points.append(.init(id: points.count, x: v[i], y: share))
                    }
                    panel.paths.append(.init(id: id(), points: points, series: s))
                }
            case .quantiles:
                // A selection is made on the axes of this plot, not on those of the data.
                panel.samples = []
                for s in all {
                    guard let q = PlotStatistics.normalQuantiles(of(s).map { xs[$0]! }) else { continue }
                    panel.samples += q.points.map { .init(x: $0.x, y: $0.y, series: s) }
                    let ends = [q.points[0].x, q.points.last!.x]
                    panel.points += thinned(q.points.map { (x: $0.x, y: $0.y, size: nil) }, s)
                    panel.paths.append(.init(id: id(), points: line(ends, ends.map { q.intercept + q.slope * $0 }), series: s, isDashed: true))
                }
            case .box, .violin, .strip, .means:
                for c in 0..<max(1, places?.names.count ?? 1) {
                    let here = places == nil ? members : members.filter { places!.ofRow[$0] == c }
                    for s in all {
                        let v = (series == nil ? here : here.filter { series!.ofRow[$0] == s }).map { ys[$0]! }
                        let width = 0.8 / Double(all.count)
                        // Groups without an axis of their own take the colours of the categories only if there are groups.
                        summary(&panel, v, at: Double(c) - 0.4 + width * (Double(s) + 0.5), half: 0.42 * width, s, places?.names[c])
                    }
                }
            case .bar: bars(&panel, members, places!, series)
            case .scatter, .bubble, .line:
                for s in all {
                    let own = of(s), x = own.map { xs[$0]! }, y = own.map { ys[$0]! }
                    if kind == .line {
                        let means = Dictionary(grouping: x.indices) { x[$0] }.map { (x: $0.key, y: $0.value.reduce(0) { $0 + y[$1] } / Double($0.value.count)) }.sorted { $0.x < $1.x }
                        panel.paths.append(.init(id: id(), points: line(means.map(\.x), means.map(\.y)), series: s))
                        if design.showsPoints { panel.points += thinned(means.map { (x: $0.x, y: $0.y, size: nil) }, s) }
                    } else {
                        panel.points += thinned(own.map { (x: xs[$0]!, y: ys[$0]!, size: kind == .bubble ? abs(sizes[$0]!) / max(largest, .leastNormalMagnitude) : nil) }, s, largest: largest)
                        trend(&panel, x, y, s)
                    }
                }
            case .heatmap: heat(&panel, members, shared!)
            case .timeSeries:
                timeSeries(&panel, all.map { s in of(s).map { xs[$0]! } }, ys.isEmpty ? nil : all.map { s in of(s).map { ys[$0]! } }, rows.map { xs[$0]! })
            case .correlation, .cramersV, .theilsU, .pie: break
            }
            content.panels.append(panel)
        }
        labels(places, shared)
        content.valueName = name(kind == .quantiles ? design.x : design.y)
        if design.isHorizontal, kind.hasGroupsOnAxis || kind == .histogram { flip() }
        limits(startsAtZero: [.histogram, .density, .cumulative, .bar].contains(kind) || kind == .timeSeries && timeMeasure != .mean)
    }

    private mutating func labels(_ places: Groups?, _ cells: Cells?) {
        func ticks(_ names: [String]) -> [PlotContent.Tick] { names.enumerated().map { .init(value: Double($0), name: $1) } }
        content.xLabel = name(design.x)
        content.yLabel = name(design.y)
        switch design.kind {
        case .histogram, .bar: content.yLabel = design.measure == .rows ? String(localized: "Rows") : String(localized: "Percent of rows")
        case .density: content.yLabel = String(localized: "Density")
        case .cumulative: content.yLabel = String(localized: "Share of rows")
        case .quantiles: (content.xLabel, content.yLabel) = (String(localized: "Normal quantile"), name(design.x))
        case .means: content.yLabel = String(localized: "Mean of \(name(design.y))")
        case .line: content.yLabel = String(localized: "Mean of \(name(design.y))")
        case .timeSeries:
            content.yLabel = switch timeMeasure {
            case .count: String(localized: "Rows")
            case .sum: String(localized: "Sum of \(name(design.y))")
            case .mean: String(localized: "Mean of \(name(design.y))")
            }
        default: break
        }
        if design.kind.hasGroupsOnAxis { content.xTicks = ticks(places?.names ?? [""]) }
        if let cells {
            content.xTicks = cells.x.names.map(ticks)
            content.yTicks = cells.y.names.map(ticks)
        }
        if let x = design.x, columns[x].kind == .date {
            content.isDate = true
            let days = content.panels.flatMap { $0.points.map(\.x) + $0.paths.flatMap { $0.points.map(\.x) } }
            if let low = days.min(), let high = days.max() {
                if design.kind == .timeSeries { return timeTicks(low, high) }
                // Away from both ends, where a date would be cut off.
                let places = Set([1, 3, 5, 7].map { (low + (high - low) * $0 / 8).rounded() }).sorted()
                content.xTicks = places.map { PlotContent.Tick(value: $0, name: ExcelDate(serial: $0).description) }
            }
        }
    }

    // MARK: Shapes

    private func line(_ x: [Double], _ y: [Double]) -> [PlotContent.Point] { x.indices.map { .init(id: $0, x: x[$0], y: y[$0]) } }

    /// Every so many points, if there are more than a screen can show.
    private mutating func thinned(_ all: [(x: Double, y: Double, size: Double?)], _ series: Int, largest: Double? = nil) -> [PlotContent.Point] {
        let most = PlotContent.mostPoints, count = min(most, all.count)
        if all.count > most {
            let note = String(localized: "Only some of the points are drawn, because there are very many. Lines and other statistics use all rows.")
            if !content.notes.contains(note) { content.notes.append(note) }
        }
        return (0..<count).map { k in
            let p = all[all.count > most ? k * all.count / most : k]
            return .init(id: id(), x: p.x, y: p.y, series: series, size: p.size, detail: largest.flatMap { m in p.size.map { ["\(name(design.size)): \(Format.number($0 * m))"] } })
        }
    }

    private static func rows(_ n: Double) -> String { n == 1 ? String(localized: "1 row") : String(localized: "\(n.formatted()) rows") }
    private static func share(_ x: Double) -> String { x.formatted(.percent.precision(.fractionLength(0...1))) }

    /// The words on a bar.
    private func barText(_ count: Double, _ share: Double) -> String {
        switch design.barLabel {
        case .none: ""
        case .count: count.formatted()
        case .percent: Self.share(share)
        // Upright bars are often narrower than both numbers.
        case .both: "\(count.formatted())\(hasTwoLines ? "\n" : " ")(\(Self.share(share)))"
        }
    }
    private var hasTwoLines: Bool { design.barLabel == .both && !design.isHorizontal }

    /// Equal ranges for numbers. Those of whole numbers have their edges halfway between them.
    private static func bins(_ values: [Double], _ chosen: Int?, _ suggested: Int, most: Int) -> (count: Int, range: ClosedRange<Double>, isWhole: Bool) {
        guard let low = values.min(), let high = values.max() else { return (1, 0...0, false) }
        let chosen = chosen.map { min(most, max(1, $0)) }, suggested = min(most, max(1, suggested))
        if let whole = PlotStatistics.wholeNumberBins(values, suggested: suggested, chosen: chosen) { return (whole.bins, whole.range, true) }
        return (chosen ?? suggested, low...high, false)
    }

    /// The numbers in a range. A value on its upper edge belongs to the next one.
    private static func range(_ r: ClosedRange<Double>, _ isWhole: Bool) -> String {
        let low = isWhole ? r.lowerBound.rounded(.up) : r.lowerBound, high = isWhole ? r.upperBound.rounded(.up) - 1 : r.upperBound
        func text(_ x: Double) -> String { isWhole ? x.formatted() : Format.number(x) }
        return low == high ? text(low) : "\(text(low)) – \(text(high))"
    }

    private mutating func histogram(_ panel: inout PlotContent.Panel, _ values: [[Double]], _ bins: Int, _ range: ClosedRange<Double>, _ isWhole: Bool) {
        let total = Double(max(1, values.reduce(0) { $0 + $1.count }))
        var floor = [Double](repeating: 0, count: bins), counts = floor, last = [Int?](repeating: nil, count: bins)
        let isAbove = design.barLabelPlace == .above
        for (s, v) in values.enumerated() {
            for (k, bin) in PlotStatistics.histogram(v, bins: bins, over: range).enumerated() where bin.count > 0 {
                let height = Double(bin.count) * (design.measure == .rows ? 1 : 100 / total), gap = 0.03 * (bin.upper - bin.lower), k = min(k, bins - 1)
                panel.rects.append(.init(id: id(), x: (bin.lower + gap)...(bin.upper - gap), y: floor[k]...(floor[k] + height), series: s, text: isAbove ? "" : barText(Double(bin.count), Double(bin.count) / total)))
                let names = content.series.isEmpty ? [] : [content.series[s]]
                panel.zones.append(.init(x: bin.lower...bin.upper, y: floor[k]...(floor[k] + height),
                                         lines: [Self.range(bin.lower...bin.upper, isWhole)] + names + [Self.rows(Double(bin.count)), String(localized: "\(Self.share(Double(bin.count) / total)) of all rows")]))
                floor[k] += height
                counts[k] += Double(bin.count)
                last[k] = panel.rects.count - 1
            }
        }
        // Above a stack stands its total.
        if isAbove { for k in 0..<bins { if let top = last[k] { panel.rects[top].text = barText(counts[k], counts[k] / total) } } }
    }

    private mutating func summary(_ panel: inout PlotContent.Panel, _ v: [Double], at x: Double, half: Double, _ s: Int, _ group: String?) {
        guard let box = PlotStatistics.box(v) else { return }
        let title = [group, content.series.isEmpty ? nil : content.series[s]].compactMap { $0 }.filter { !$0.isEmpty }
        if design.kind == .box || design.kind == .violin {
            let whole = design.kind == .box ? box.lowerWhisker...box.upperWhisker : v.min()!...v.max()!
            panel.zones.append(.init(x: (x - half)...(x + half), y: whole, lines: title + [Self.rows(Double(v.count)), String(localized: "Median: \(Format.number(box.median))"),
                String(localized: "Quartiles: \(Format.number(box.lowerQuartile)) – \(Format.number(box.upperQuartile))"),
                design.kind == .box ? String(localized: "Whiskers: \(Format.number(box.lowerWhisker)) – \(Format.number(box.upperWhisker))") : String(localized: "Range: \(Format.number(whole.lowerBound)) – \(Format.number(whole.upperBound))")]))
        }
        func stroke(_ a: (Double, Double), _ b: (Double, Double), isInk: Bool = false) -> PlotContent.Path {
            .init(id: id(), points: line([a.0, b.0], [a.1, b.1]), series: s, isThin: !isInk, isInk: isInk)
        }
        switch design.kind {
        case .box:
            panel.rects.append(.init(id: id(), x: (x - half)...(x + half), y: box.lowerQuartile...box.upperQuartile, series: s))
            panel.paths += [stroke((x, box.lowerWhisker), (x, box.lowerQuartile)), stroke((x, box.upperQuartile), (x, box.upperWhisker)),
                            stroke((x - half / 2, box.lowerWhisker), (x + half / 2, box.lowerWhisker)), stroke((x - half / 2, box.upperWhisker), (x + half / 2, box.upperWhisker)),
                            stroke((x - half, box.median), (x + half, box.median), isInk: true)]
            if !design.showsPoints { panel.points += thinned(box.outliers.map { (x: x, y: $0, size: nil) }, s) }
        case .violin:
            if let h = PlotStatistics.bandwidth(v) {
                let low = v.min()!, high = v.max()!, at = (0...120).map { low + (high - low) * Double($0) / 120 }
                let d = PlotStatistics.density(v, bandwidth: h, at: at), top = d.max()!
                panel.bands.append(.init(id: id(), slices: at.indices.map { .init(id: $0, at: at[$0], low: x - half * d[$0] / top, high: x + half * d[$0] / top) }, series: s, isUpright: true))
            }
            panel.paths += [stroke((x, box.lowerQuartile), (x, box.upperQuartile), isInk: true), stroke((x - half / 3, box.median), (x + half / 3, box.median), isInk: true)]
        case .means:
            let mean = PlotStatistics.mean(v)!
            let limits = mean.limits.map { [String(localized: "95% limits: \(Format.number($0.lowerBound)) – \(Format.number($0.upperBound))")] } ?? []
            panel.points.append(.init(id: id(), x: x, y: mean.value, series: s, detail: [String(localized: "Mean: \(Format.number(mean.value))")] + limits + [Self.rows(Double(v.count))]))
            if let limits = mean.limits {
                panel.paths += [stroke((x, limits.lowerBound), (x, limits.upperBound)), stroke((x - half / 3, limits.lowerBound), (x + half / 3, limits.lowerBound)),
                                stroke((x - half / 3, limits.upperBound), (x + half / 3, limits.upperBound))]
            }
        default: break
        }
        if design.kind == .strip || design.showsPoints && [.box, .violin].contains(design.kind) {
            // Spread sideways by a fixed rule, so that the plot is always the same.
            panel.points += thinned(v.enumerated().map { i, y in
                let place = (Double(i + 1) * 0.6180339887498949).truncatingRemainder(dividingBy: 1)
                return (x: x + (place - 0.5) * 1.5 * half, y: y, size: nil)
            }, s)
        }
    }

    private mutating func bars(_ panel: inout PlotContent.Panel, _ rows: [Int], _ places: Groups, _ series: Groups?) {
        let groups = max(1, series?.names.count ?? 1)
        var counts = [[Double]](repeating: [Double](repeating: 0, count: groups), count: places.names.count)
        for i in rows { counts[places.ofRow[i]!][series?.ofRow[i] ?? 0] += 1 }
        for (c, own) in counts.enumerated() {
            let own = own, sum = own.reduce(0, +), whole = design.measure == .percentWithin ? sum : Double(rows.count), width = 0.8 / Double(groups)
            let isStacked = design.arrangement == .stacked || series == nil, isTotal = isStacked && design.barLabelPlace == .above
            var floor = 0.0
            for (s, count) in own.enumerated() where count > 0 {
                let height = design.measure == .rows ? count : 100 * count / whole
                let left = isStacked ? Double(c) - 0.4 : Double(c) - 0.4 + width * Double(s), sides = left...(left + (isStacked ? 0.8 : width))
                panel.rects.append(.init(id: id(), x: sides, y: floor...(floor + height), series: s, text: isTotal ? "" : barText(count, count / whole)))
                panel.zones.append(.init(x: sides, y: floor...(floor + height), lines: [places.names[c]] + (series.map { [$0.names[s]] } ?? [])
                    + [Self.rows(count), String(localized: "\(Self.share(count / Double(rows.count))) of all rows")] + (series == nil ? [] : [String(localized: "\(Self.share(count / sum)) of this category")])))
                if isStacked { floor += height }
            }
            // Above a stack stands its total.
            if isTotal, sum > 0 { panel.rects[panel.rects.count - 1].text = barText(sum, sum / whole) }
        }
    }

    /// Without a variable only rows can be counted.
    private var timeMeasure: TimeSeries.Measure { design.y == nil ? .count : design.timeMeasure }

    private func period(_ times: [Double]) -> TimePeriod? {
        guard let x = design.x, columns[x].kind == .date else { return nil }
        return design.period ?? .suggested(for: times)
    }

    private mutating func timeSeries(_ panel: inout PlotContent.Panel, _ times: [[Double]], _ values: [[Double]]?, _ everyTime: [Double]) {
        let period = period(everyTime), range = everyTime.min()!...everyTime.max()!, length = max(1, design.movingAverage)
        shownPeriod = period
        var lines: [Double: [String]] = [:], titles: [Double: String] = [:]
        for (s, own) in times.enumerated() where !own.isEmpty {
            let points = TimeSeries.points(own, values?[s], by: period, timeMeasure, range: range), averages = length > 1 ? TimeSeries.movingAverage(points.map(\.value), over: length) : []
            panel.paths.append(.init(id: id(), points: line(points.map(\.time), points.map(\.value)), series: s, isThin: length > 1, isFaint: length > 1))
            if length > 1 {
                let known = points.indices.filter { averages[$0] != nil }
                panel.paths.append(.init(id: id(), points: line(known.map { points[$0].time }, known.map { averages[$0]! }), series: s))
            }
            if design.showsPoints { panel.points += thinned(points.map { (x: $0.time, y: $0.value, size: nil) }, s) }
            for (i, p) in points.enumerated() {
                titles[p.time] = p.period.map { period!.name(of: $0) } ?? "\(name(design.x)): \(Format.number(p.time))"
                var text = (content.series.isEmpty ? "" : content.series[s] + ": ") + (timeMeasure == .count ? Self.rows(p.value) : Format.number(p.value))
                if length > 1, let average = averages[i] { text += String(localized: " (moving average \(Format.number(average)))") }
                lines[p.time, default: []].append(text)
            }
        }
        // Each time reaches half way to its neighbours, over the whole height.
        let places = lines.keys.sorted(), tall = -Double.greatestFiniteMagnitude...Double.greatestFiniteMagnitude
        for (i, t) in places.enumerated() {
            let left = i > 0 ? (places[i - 1] + t) / 2 : t - 0.5, right = i + 1 < places.count ? (t + places[i + 1]) / 2 : t + 0.5
            panel.zones.append(.init(x: left...right, y: tall, lines: [titles[t]!] + lines[t]!, middle: t))
        }
        if length > 1 {
            let note = String(localized: "The thick lines are moving averages: the mean of each point and the \(length - 1) before it.")
            if !content.notes.contains(note) { content.notes.append(note) }
        }
    }

    /// The names of about six periods, evenly apart.
    private mutating func timeTicks(_ low: Double, _ high: Double) {
        guard let period = shownPeriod else { return }
        let first = period.index(of: low), last = period.index(of: high), step = max(1, Int((Double(last - first + 1) / 6).rounded(.up)))
        content.xTicks = stride(from: first, through: last, by: step).map { .init(value: period.start(of: $0), name: period.name(of: $0)) }
    }

    private mutating func trend(_ panel: inout PlotContent.Panel, _ x: [Double], _ y: [Double], _ s: Int) {
        guard let low = x.min(), let high = x.max() else { return }
        switch design.trend {
        case .none: break
        case .line:
            guard let trend = PlotStatistics.trend(x, y) else { return }
            let at = (0...60).map { low + (high - low) * Double($0) / 60 }, values = at.map(trend.value)
            panel.bands.append(.init(id: id(), slices: at.indices.map { .init(id: $0, at: at[$0], low: values[$0].lower, high: values[$0].upper) }, series: s, isFaint: true))
            panel.paths.append(.init(id: id(), points: line(at, values.map(\.value)), series: s))
            var place = panel.title.isEmpty ? "" : panel.title + ", "
            if !content.series.isEmpty { place += content.series[s] + ": " }
            let sign = trend.slope < 0 ? "−" : "+", slope = Format.number(abs(trend.slope))
            let line: String = "\(name(design.y)) = \(Format.number(trend.intercept)) \(sign) \(slope) × \(name(design.x))"
            content.notes.append(place + line + ", R² = " + Format.number(trend.rSquared))
        case .smooth:
            guard x.count <= 20_000 else {
                content.notes.append(String(localized: "The smooth curve is drawn for up to 20,000 rows."))
                return
            }
            let curve = PlotStatistics.smooth(x, y)
            panel.paths.append(.init(id: id(), points: line(curve.map(\.x), curve.map(\.y)), series: s))
        }
    }

    // MARK: Heat maps

    /// The cells of one side of a heat map: categories, or bins of a number.
    private struct Side {
        var names: [String]?
        var ofRow: [Int?]
        var edges: [ClosedRange<Double>]
        var isWhole = false
        func middle(_ row: Int) -> Double? { ofRow[row].map { (edges[$0].lowerBound + edges[$0].upperBound) / 2 } }
        func title(_ place: Int) -> String { names?[place] ?? PlotBuilder.range(edges[place], isWhole) }
    }
    private struct Cells { let x: Side, y: Side }

    private mutating func cells(_ rows: [Int]) -> Cells {
        func side(_ column: Int?) -> Side {
            guard let column else { return Side(names: [], ofRow: [], edges: []) }
            if columns[column].kind != .numeric, let g = groups(column, most: PlotContent.mostCategories) {
                return Side(names: g.names, ofRow: g.ofRow, edges: g.names.indices.map { (Double($0) - 0.5)...(Double($0) + 0.5) })
            }
            let v = numbers(column), known = rows.compactMap { v[$0] }
            let (count, range, isWhole) = Self.bins(known, design.bins, 20, most: 60)
            let bins = PlotStatistics.histogram(known, bins: count, over: range), width = (bins.last?.upper ?? 1) - (bins.first?.lower ?? 0)
            return Side(names: nil, ofRow: v.map { $0.map { min(bins.count - 1, max(0, Int(($0 - bins[0].lower) / width * Double(bins.count)))) } }, edges: bins.map { $0.lower...$0.upper }, isWhole: isWhole)
        }
        return Cells(x: side(design.x), y: side(design.y))
    }

    private mutating func heat(_ panel: inout PlotContent.Panel, _ rows: [Int], _ cells: Cells) {
        var counts: [[Int]: Int] = [:]
        for i in rows { if let a = cells.x.ofRow[i], let b = cells.y.ofRow[i] { counts[[a, b], default: 0] += 1 } }
        let most = Double(counts.values.max() ?? 1), showsText = design.showsValues && cells.x.edges.count <= 12 && cells.y.edges.count <= 20
        for (place, count) in counts.sorted(by: { $0.key.lexicographicallyPrecedes($1.key) }) {
            panel.rects.append(.init(id: id(), x: cells.x.edges[place[0]], y: cells.y.edges[place[1]], level: Double(count) / most, text: showsText ? count.formatted() : ""))
            panel.zones.append(.init(x: cells.x.edges[place[0]], y: cells.y.edges[place[1]], lines: ["\(name(design.x)): \(cells.x.title(place[0]))", "\(name(design.y)): \(cells.y.title(place[1]))", Self.rows(Double(count))]))
        }
    }

    private mutating func correlations() {
        let chosen = design.matrix(columns).prefix(PlotContent.mostCategories), values = chosen.map { numbers($0.id) }
        var panel = PlotContent.Panel(id: 0, title: "")
        let n = chosen.count
        for i in 0..<n {
            for j in 0...i {
                let rows = values[i].indices.filter { values[i][$0] != nil && values[j][$0] != nil }
                var a = rows.map { values[i][$0]! }, b = rows.map { values[j][$0]! }
                if design.usesRanks { (a, b) = (PlotStatistics.ranks(a), PlotStatistics.ranks(b)) }
                guard let r = PlotStatistics.correlation(a, b) else { continue }
                // The first variable is at the top, as in a table.
                for (p, q) in i == j ? [(i, i)] : [(i, j), (j, i)] {
                    let x = Double(p), y = Double(n - 1 - q)
                    panel.rects.append(.init(id: id(), x: (x - 0.5)...(x + 0.5), y: (y - 0.5)...(y + 0.5), level: r,
                                             text: design.showsValues ? r.formatted(.number.precision(.fractionLength(2))) : ""))
                    panel.zones.append(.init(x: (x - 0.5)...(x + 0.5), y: (y - 0.5)...(y + 0.5), lines: ["\(chosen[q].name), \(chosen[p].name)", (design.usesRanks ? "ρ = " : "r = ") + Format.number(r), Self.rows(Double(rows.count))]))
                }
            }
        }
        content.panels = [panel]
        content.xTicks = chosen.enumerated().map { .init(value: Double($0), name: $1.name) }
        content.yTicks = chosen.enumerated().map { .init(value: Double(n - 1 - $0), name: $1.name) }
        content.notes.append(design.usesRanks ? String(localized: "Spearman's rank correlations. Each pair uses the rows that have both values.")
                             : String(localized: "Pearson's correlations. Each pair uses the rows that have both values."))
        limits(startsAtZero: false)
    }

    /// Cramér's V is the same in both directions. Theil's U tells how much the variable of the column says about that of the row.
    private mutating func associations() {
        let all = design.matrix(columns), chosen = Array(all.prefix(PlotContent.mostCategories)), n = chosen.count, isV = design.kind == .cramersV
        if all.count > n { content.notes.append(String(localized: "Only the first \(n) variables are shown.")) }
        let levels = chosen.map(\.levelIndices)
        var panel = PlotContent.Panel(id: 0, title: "")
        for i in 0..<n {
            for j in 0...i {
                var counts = [[Double]](repeating: [Double](repeating: 0, count: chosen[j].levels.count), count: chosen[i].levels.count)
                for (a, b) in zip(levels[i], levels[j]) { if let a, let b { counts[a][b] += 1 } }
                guard let found = Association(counts) else { continue }
                let cells = i == j ? [(i, i, 1.0)] : isV ? [(i, j, found.cramersV), (j, i, found.cramersV)] : [(i, j, found.columnsExplained), (j, i, found.rowsExplained)]
                for (known, explained, value) in cells {
                    let x = Double(known), y = Double(n - 1 - explained)
                    panel.rects.append(.init(id: id(), x: (x - 0.5)...(x + 0.5), y: (y - 0.5)...(y + 0.5), level: value,
                                             text: design.showsValues ? value.formatted(.number.precision(.fractionLength(2))) : ""))
                    let title = isV ? "\(chosen[explained].name), \(chosen[known].name)" : "\(chosen[known].name) → \(chosen[explained].name)"
                    panel.zones.append(.init(x: (x - 0.5)...(x + 0.5), y: (y - 0.5)...(y + 0.5), lines: [title, (isV ? "V = " : "U = ") + Format.number(value), Self.rows(counts.joined().reduce(0, +))]))
                }
            }
        }
        content.panels = [panel]
        content.xTicks = chosen.enumerated().map { .init(value: Double($0), name: $1.name) }
        content.yTicks = chosen.enumerated().map { .init(value: Double(n - 1 - $0), name: $1.name) }
        if !isV { (content.xLabel, content.yLabel) = (String(localized: "Known variable"), String(localized: "Explained variable")) }
        content.notes.append(isV ? String(localized: "Cramér’s V: 0 means no relation and 1 a perfect one. Each pair uses the rows that have both values.")
                             : String(localized: "Theil’s U: the share of the uncertainty about the variable of the row that disappears when the variable of the column is known. Each pair uses the rows that have both values."))
        limits(startsAtZero: false)
    }

    private mutating func pie() {
        guard let g = groups(design.x, most: PlotContent.mostSeries, sorted: true) else { return }
        var counts = [Double](repeating: 0, count: g.names.count)
        for case let c? in g.ofRow { counts[c] += 1 }
        let total = max(1, counts.reduce(0, +))
        content.series = g.names
        content.panels = [.init(id: 0, title: "", sectors: counts.indices.map { .init(id: $0, name: g.names[$0], value: counts[$0], share: counts[$0] / total) })]
    }

    // MARK: Axes

    private mutating func flip() {
        content.isFlipped = true
        for p in content.panels.indices {
            for i in content.panels[p].zones.indices { let z = content.panels[p].zones[i]; (content.panels[p].zones[i].x, content.panels[p].zones[i].y) = (z.y, z.x) }
            for i in content.panels[p].rects.indices { let r = content.panels[p].rects[i]; (content.panels[p].rects[i].x, content.panels[p].rects[i].y) = (r.y, r.x) }
            for i in content.panels[p].points.indices { let r = content.panels[p].points[i]; (content.panels[p].points[i].x, content.panels[p].points[i].y) = (r.y, r.x) }
            for i in content.panels[p].paths.indices { content.panels[p].paths[i].points = content.panels[p].paths[i].points.map { .init(id: $0.id, x: $0.y, y: $0.x) } }
            for i in content.panels[p].bands.indices { content.panels[p].bands[i].isUpright.toggle() }
        }
        (content.xLabel, content.yLabel) = (content.yLabel, content.xLabel)
        (content.xTicks, content.yTicks) = (content.yTicks, content.xTicks)
    }

    /// The same axes for all panels, with some room around the shapes.
    private mutating func limits(startsAtZero: Bool) {
        var x: [Double] = [], y: [Double] = []
        for p in content.panels {
            x += p.rects.flatMap { [$0.x.lowerBound, $0.x.upperBound] } + p.points.map(\.x) + p.paths.flatMap { $0.points.map(\.x) }
            y += p.rects.flatMap { [$0.y.lowerBound, $0.y.upperBound] } + p.points.map(\.y) + p.paths.flatMap { $0.points.map(\.y) }
            for b in p.bands {
                let along = b.slices.map(\.at), across = b.slices.flatMap { [$0.low, $0.high] }
                x += b.isUpright ? across : along
                y += b.isUpright ? along : across
            }
        }
        let isFlat = design.kind == .heatmap || design.kind.isMatrix, isFlipped = design.isHorizontal && (design.kind.hasGroupsOnAxis || design.kind == .histogram)
        func range(_ v: [Double], ticks: [PlotContent.Tick]?, isLog: Bool, isMeasure: Bool, _ low: Double?, _ high: Double?) -> ClosedRange<Double> {
            var a = v.min() ?? 0, b = v.max() ?? 1
            if isLog, a > 0 { (a, b) = (a / 1.15, b * 1.15) } else if ticks != nil, design.kind.hasGroupsOnAxis { (a, b) = (-0.5, Double(ticks!.count) - 0.5) } else if !isFlat {
                let room = b > a ? 0.04 * (b - a) : 0.5
                if !(isMeasure && startsAtZero && a >= 0) { a -= room } else { a = 0 }
                b += design.kind == .cumulative && isMeasure ? 0 : room
                // Room for the words above the highest bar.
                if isMeasure, design.kind.hasBars, design.barLabel != .none, design.barLabelPlace == .above { b += (isFlipped ? 0.16 : hasTwoLines ? 0.1 : 0.05) * (b - a) }
            }
            if let low, !isLog || low > 0 { a = low }
            if let high, !isLog || high > 0 { b = high }
            return b > a ? a...b : a...(a + 1)
        }
        content.x = range(x, ticks: content.xTicks, isLog: design.xIsLogarithmic && design.kind.allowsLogarithm && content.xTicks == nil, isMeasure: isFlipped, design.xLow, design.xHigh)
        content.y = range(y, ticks: content.yTicks, isLog: design.yIsLogarithmic && design.kind.allowsLogarithm && content.yTicks == nil, isMeasure: !isFlipped, design.yLow, design.yHigh)
    }
}
