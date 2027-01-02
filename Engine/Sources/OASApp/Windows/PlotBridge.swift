#if os(Windows)
import Foundation
import OASData
import OASModels

/// The Visualize screen without the plot itself. The same choices in the same order as in the Mac app's PlotOptionsForm.
struct PlotStateView: Encodable {
    struct KindView: Encodable { let id: String, title: String, use: String }
    struct PurposeView: Encodable { let title: String, color: String, kinds: [KindView] }

    let kind: String, use: String, problem: String?, fileName: String, height: Double
    let purposes: [PurposeView], form: [FormSection]

    init(_ design: PlotDesign, _ variables: [Variable]) {
        func text(_ t: LocalizedStringResource) -> String { String(localized: t) }
        let kind = design.kind
        (self.kind, use, height) = (kind.rawValue, text(kind.use), design.height)
        problem = design.problem(variables).map(text)
        fileName = ([text(kind.title)] + kind.roles.compactMap { design[$0.role] }.map { variables[$0].column.name }).joined(separator: " ")
        purposes = PlotKind.Purpose.allCases.map { p in
            PurposeView(title: text(p.title), color: p.color.hex, kinds: PlotKind.allCases.filter { $0.purpose == p }.map { KindView(id: $0.rawValue, title: text($0.title), use: text($0.use)) })
        }

        var data: [FormField] = kind.roles.map { role, isRequired in
            .choice(caseName(role), text(kind.name(of: role)), design[role].map { "\($0)" } ?? "",
                    (isRequired ? [] : [("", "None")]) + variables.filter { kind.accepts($0.column.kind, as: role) }.map { ("\($0.id)", $0.column.name) })
        }
        if kind.isMatrix { data += variables.filter { design.suitable($0.column) }.map { .toggle("matrix.\($0.id)", $0.column.name, design.isInMatrix($0.column)) } }

        var plot: [FormField] = []
        if kind == .histogram || kind == .heatmap {
            plot.append(.toggle("binsAutomatic", "Choose bins automatically", design.bins == nil))
            if let bins = design.bins { plot.append(.stepper("bins", "Bins: \(bins)", bins, 1...PlotContent.mostBins)) }
        }
        if kind == .histogram || kind == .bar {
            plot.append(.choice("measure", "Show", caseName(design.measure), [("rows", "Rows"), ("percent", "Percent of all rows")] + (kind == .bar && design.group != nil ? [("percentWithin", "Percent in each category")] : [])))
        }
        if kind == .bar, design.group != nil { plot.append(.choice("arrangement", "Bars", caseName(design.arrangement), [("sideBySide", "Side by side"), ("stacked", "Stacked")])) }
        if kind == .scatter || kind == .bubble { plot.append(.choice("trend", "Trend", caseName(design.trend), [("none", "None"), ("line", "Straight line"), ("smooth", "Smooth curve")])) }
        if kind == .timeSeries {
            if let x = design.x, variables.indices.contains(x), variables[x].column.kind == .date {
                plot.append(.choice("period", "Group by", design.period.map(caseName) ?? "", [("", "Automatic")] + Self.periods.map { (caseName($0.0), $0.1) }))
            }
            if design.y != nil { plot.append(.choice("timeMeasure", "Show", caseName(design.timeMeasure), [("count", "Number of rows"), ("sum", "Sum"), ("mean", "Mean")])) }
            plot.append(.stepper("movingAverage", design.movingAverage > 1 ? "Moving average: \(design.movingAverage)" : "Moving average: none", design.movingAverage, 1...60,
                                 help: "The mean of each point and the ones before it, to show the trend behind the ups and downs"))
        }
        if kind == .correlation { plot.append(.choice("usesRanks", "Correlation", design.usesRanks ? "true" : "false", [("false", "Pearson"), ("true", "Spearman")])) }
        if [.box, .violin, .line, .timeSeries].contains(kind) { plot.append(.toggle("showsPoints", "Show points", design.showsPoints)) }
        if kind.hasBars {
            plot.append(.choice("barLabel", "Bar labels", caseName(design.barLabel), PlotDesign.BarLabel.allCases.map { (caseName($0), text($0.title)) }))
            if design.barLabel != .none { plot.append(.choice("barLabelPlace", "Label position", caseName(design.barLabelPlace), PlotDesign.BarLabelPlace.allCases.map { (caseName($0), text($0.title)) })) }
        }
        if [.pie, .heatmap].contains(kind) || kind.isMatrix { plot.append(.toggle("showsValues", "Show numbers", design.showsValues)) }
        if kind.hasGroupsOnAxis { plot.append(.toggle("isSorted", "Most frequent first", design.isSorted)) }
        if kind.hasGroupsOnAxis || kind == .histogram { plot.append(.toggle("isHorizontal", "Horizontal", design.isHorizontal)) }
        plot.append(.toggle("showsHover", "Show values on hover", design.showsHover, help: "Point at the plot to see its values, click to keep them, and drag to sum up a part of it. Saved images do not show this."))
        plot.append(.text("title", "Title", design.title, prompt: "None"))

        var axes: [FormField] = [.text("xLabel", "X label", design.xLabel, prompt: "Automatic"), .text("yLabel", "Y label", design.yLabel, prompt: "Automatic"),
                                 .number("xLow", "X from", design.xLow), .number("xHigh", "X to", design.xHigh), .number("yLow", "Y from", design.yLow), .number("yHigh", "Y to", design.yHigh)]
        if [.scatter, .bubble, .line].contains(kind) { axes.append(.toggle("xIsLogarithmic", "Logarithmic X", design.xIsLogarithmic)) }
        if kind.allowsLogarithm { axes.append(.toggle("yIsLogarithmic", "Logarithmic Y", design.yIsLogarithmic)) }
        axes.append(.toggle("showsGrid", "Grid lines", design.showsGrid))

        let usesSeries = design.group != nil && kind.roles.contains { $0.role == .group } || kind == .pie
        var style: [FormField] = [.choice("palette", "Colors", design.palette.rawValue, PlotPalette.allCases.map { ($0.rawValue, text($0.title)) })]
        if !usesSeries { style.append(.init(id: "color", kind: .color, title: "Color", value: (design.color ?? design.palette.color(0)).hex)) }
        style.append(.slider("opacity", "Opacity", design.opacity, 0.1...1))
        if kind.hasPoints || design.showsPoints { style.append(.slider("pointSize", "Point size", design.pointSize, 4...150)) }
        if kind.hasLines { style.append(.slider("lineWidth", "Line width", design.lineWidth, 0.5...6)) }
        if usesSeries { style.append(.toggle("showsLegend", "Legend", design.showsLegend)) }
        style.append(.slider("height", "Height", design.height, 240...900))

        form = [FormSection(title: "Variables", fields: data), FormSection(title: "Plot", fields: plot)] + (kind != .pie && !kind.isMatrix ? [FormSection(title: "Axes", fields: axes)] : [])
            + [FormSection(title: "Style", fields: style), FormSection(title: "", fields: [.init(id: "reset", kind: .button, title: "Reset Style and Axes")])]
    }

    static let periods: [(TimePeriod, String)] = [(.hour, "Hour"), (.day, "Day"), (.week, "Week"), (.month, "Month"), (.quarter, "Quarter"), (.year, "Year")]
}

extension PlotDesign {
    /// Takes one choice from the form.
    mutating func set(_ field: String, _ value: String, _ variables: [Variable]) {
        let isOn = value == "true", number = Double(value).flatMap { $0.isFinite ? $0 : nil }
        if let role = [PlotKind.Role.x, .y, .group, .size, .facet].first(where: { caseName($0) == field }) { self[role] = Int(value); return }
        if field.hasPrefix("matrix."), let id = Int(field.dropFirst(7)) {
            var new = Set(matrix(variables.map(\.column)).map(\.id))
            if isOn { new.insert(id) } else { new.remove(id) }
            if kind == .correlation { chosen = new } else { chosenCategories = new }
            return
        }
        switch field {
        case "binsAutomatic": bins = isOn ? nil : 20
        case "bins": if let n = Int(value) { bins = min(max(1, n), PlotContent.mostBins) }
        case "measure": measure = named(value) ?? measure
        case "arrangement": arrangement = named(value) ?? arrangement
        case "trend": trend = named(value) ?? trend
        case "period": period = PlotStateView.periods.first { caseName($0.0) == value }?.0
        case "timeMeasure": timeMeasure = [.count, .sum, .mean].first { caseName($0) == value } ?? timeMeasure
        case "movingAverage": if let n = Int(value) { movingAverage = min(max(1, n), 60) }
        case "usesRanks": usesRanks = isOn
        case "showsPoints": showsPoints = isOn
        case "barLabel": barLabel = named(value) ?? barLabel
        case "barLabelPlace": barLabelPlace = named(value) ?? barLabelPlace
        case "showsValues": showsValues = isOn
        case "isSorted": isSorted = isOn
        case "isHorizontal": isHorizontal = isOn
        case "showsHover": showsHover = isOn
        case "title": title = value
        case "xLabel": xLabel = value
        case "yLabel": yLabel = value
        case "xLow": xLow = number
        case "xHigh": xHigh = number
        case "yLow": yLow = number
        case "yHigh": yHigh = number
        case "xIsLogarithmic": xIsLogarithmic = isOn
        case "yIsLogarithmic": yIsLogarithmic = isOn
        case "showsGrid": showsGrid = isOn
        case "palette": palette = PlotPalette(rawValue: value) ?? palette
        case "color": color = Color(hex: value)
        case "opacity": if let number { opacity = min(max(0.1, number), 1) }
        case "pointSize": if let number { pointSize = min(max(4, number), 150) }
        case "lineWidth": if let number { lineWidth = min(max(0.5, number), 6) }
        case "showsLegend": showsLegend = isOn
        case "height": if let number { height = min(max(240, number), 900) }
        case "reset":
            // Keeps the plot and its variables.
            var new = PlotDesign()
            (new.kind, new.x, new.y, new.group, new.size, new.facet, new.chosen, new.chosenCategories) = (kind, x, y, group, size, facet, chosen, chosenCategories)
            self = new
        default: break
        }
    }
}

/// A prepared plot for drawing: shapes, axes and style.
struct PlotContentView: Encodable {
    struct Rect: Encodable { let x: [Double], y: [Double], series: Int, level: Double?, text: String }
    struct Path: Encodable { let x: [Double], y: [Double], series: Int, isDashed: Bool, isThin: Bool, isInk: Bool, isFaint: Bool }
    struct Band: Encodable { let at: [Double], low: [Double], high: [Double], series: Int, isUpright: Bool, isFaint: Bool }
    struct Sector: Encodable { let name: String, share: Double }
    struct Tick: Encodable { let value: Double, name: String }
    struct Panel: Encodable {
        let id: Int, title: String, rects: [Rect], bands: [Band], paths: [Path], sectors: [Sector]
        /// The points: places, series, and sizes from 0 to 1 for bubbles.
        let x: [Double], y: [Double], series: [Int], sizes: [Double]
        /// Its own range of y, if the panels differ in it.
        var range: [Double]?
    }

    let kind: String, title: String, xLabel: String, yLabel: String, series: [String], notes: [String], x: [Double], y: [Double], xTicks: [Tick]?, yTicks: [Tick]?
    var panels: [Panel]
    let xIsLog: Bool, yIsLog: Bool, isFlipped: Bool, showsGrid: Bool, showsLegend: Bool, showsValues: Bool, showsHover: Bool, hasBars: Bool, barLabelPlace: String
    let opacity: Double, pointSize: Double, lineWidth: Double, height: Double
    /// The colours of the series, and the one for plots without series.
    let colors: [String], color: String
    /// The direction that a selection spans in full, and whether a part can be selected at all.
    let fullAxis: String?, canSelect: Bool

    init(_ c: PlotContent, _ d: PlotDesign) {
        let scale = FixedScale(c, d, width: 1, height: 1), isPie = d.kind == .pie
        (kind, title, series, notes) = (d.kind.rawValue, d.title, c.series, c.notes)
        (xLabel, yLabel) = isPie ? ("", "") : (d.xLabel.isEmpty ? c.xLabel : d.xLabel, d.yLabel.isEmpty ? c.yLabel : d.yLabel)
        (x, y) = ([c.x.lowerBound, c.x.upperBound], [c.y.lowerBound, c.y.upperBound])
        (xTicks, yTicks) = (c.xTicks?.map { Tick(value: $0.value, name: $0.name) }, c.yTicks?.map { Tick(value: $0.value, name: $0.name) })
        (xIsLog, yIsLog, isFlipped) = (scale.xIsLog, scale.yIsLog, c.isFlipped)
        (showsGrid, showsLegend, showsValues, showsHover) = (d.showsGrid, d.showsLegend, d.showsValues, d.showsHover)
        (hasBars, barLabelPlace) = (d.kind.hasBars, caseName(d.barLabelPlace))
        (opacity, pointSize, lineWidth, height) = (d.opacity, d.pointSize, d.lineWidth, d.height)
        colors = (0..<PlotContent.mostSeries).map { d.palette.color($0).hex }
        color = (d.color ?? d.palette.color(0)).hex
        panels = c.panels.filter { !$0.isEmpty }.map { p in
            Panel(id: p.id, title: p.title,
                  rects: p.rects.map { Rect(x: [$0.x.lowerBound, $0.x.upperBound], y: [$0.y.lowerBound, $0.y.upperBound], series: $0.series, level: $0.level, text: $0.text) },
                  bands: p.bands.map { Band(at: $0.slices.map(\.at), low: $0.slices.map(\.low), high: $0.slices.map(\.high), series: $0.series, isUpright: $0.isUpright, isFaint: $0.isFaint) },
                  paths: p.paths.map { Path(x: $0.points.map(\.x), y: $0.points.map(\.y), series: $0.series, isDashed: $0.isDashed, isThin: $0.isThin, isInk: $0.isInk, isFaint: $0.isFaint) },
                  sectors: p.sectors.map { Sector(name: $0.name, share: $0.share) },
                  x: p.points.map(\.x), y: p.points.map(\.y), series: p.points.map(\.series), sizes: p.points.contains { $0.size != nil } ? p.points.map { $0.size ?? 0 } : [])
        }
        let finder = c.panels.first.map { PlotFinder(panel: $0, content: c, design: d, proxy: scale, area: .zero) }
        fullAxis = finder?.fullAxis.map(caseName)
        canSelect = c.panels.contains { !$0.samples.isEmpty }
    }
}

/// The axes as the Windows screens draw them: over the whole area, y from the bottom up.
struct FixedScale: PlotScale {
    let x: ClosedRange<Double>, y: ClosedRange<Double>, xIsLog: Bool, yIsLog: Bool, width: Double, height: Double

    init(_ c: PlotContent, _ d: PlotDesign, width: Double, height: Double) {
        (x, y, self.width, self.height) = (c.x, c.y, width, height)
        xIsLog = d.xIsLogarithmic && d.kind.allowsLogarithm && c.xTicks == nil && c.x.lowerBound > 0
        yIsLog = d.yIsLogarithmic && d.kind.allowsLogarithm && c.yTicks == nil && c.y.lowerBound > 0
    }

    private func share(_ v: Double, _ r: ClosedRange<Double>, _ isLog: Bool) -> Double? {
        if isLog { return v > 0 ? log(v / r.lowerBound) / log(r.upperBound / r.lowerBound) : nil }
        return (v - r.lowerBound) / (r.upperBound - r.lowerBound)
    }
    private func value(_ s: Double, _ r: ClosedRange<Double>, _ isLog: Bool) -> Double {
        isLog ? r.lowerBound * pow(r.upperBound / r.lowerBound, s) : r.lowerBound + s * (r.upperBound - r.lowerBound)
    }

    func place(x v: Double) -> CGFloat? { share(v, x, xIsLog).map { CGFloat($0 * width) } }
    func place(y v: Double) -> CGFloat? { share(v, y, yIsLog).map { CGFloat((1 - $0) * height) } }
    func number(atX p: CGFloat) -> Double? { width > 0 ? value(Double(p) / width, x, xIsLog) : nil }
    func number(atY p: CGFloat) -> Double? { height > 0 ? value(1 - Double(p) / height, y, yIsLog) : nil }
}

struct FoundView: Encodable {
    let lines: [String], mark: [Double]?, guide: [Double]?
    init(_ f: PlotFound) { (lines, mark, guide) = (f.lines, f.mark.map { [Double($0.x), Double($0.y)] }, f.guide.map { [Double($0.x), Double($0.y)] }) }
}
#endif
