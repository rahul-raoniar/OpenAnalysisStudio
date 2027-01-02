import Charts
import SwiftUI

/// Draws a prepared plot: its panels, one pair of axis labels for all of them, and the legend.
struct DataPlot: View {
    let content: PlotContent
    let design: PlotDesign
    @Environment(\.plotOptions) private var options

    private var ink: Color { options == nil ? .primary : .black }
    private var quiet: Color { options == nil ? .secondary : .black }
    private var labels: PlotLabels {
        guard design.kind != .pie else { return PlotLabels() }
        return PlotLabels(x: design.xLabel.isEmpty ? content.xLabel : design.xLabel, y: design.yLabel.isEmpty ? content.yLabel : design.yLabel)
    }

    var body: some View {
        let x = options?.xLabel ?? labels.x ?? "", y = options?.yLabel ?? labels.y ?? ""
        let panels = content.panels.filter { !$0.isEmpty }, across = panels.count == 1 ? 1 : panels.count <= 4 ? 2 : 3
        VStack(spacing: 8) {
            if !design.title.isEmpty { Text(verbatim: design.title).font(.headline).foregroundStyle(ink) }
            HStack(spacing: 4) {
                if !y.isEmpty { SideLabel(text: y, size: options.map { $0.labelSize / $0.textScale } ?? 10).foregroundStyle(quiet) }
                VStack(spacing: 10) {
                    ForEach(Array(stride(from: 0, to: panels.count, by: across)), id: \.self) { first in
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(panels[first..<min(first + across, panels.count)]) { panel in
                                VStack(spacing: 4) {
                                    if !panel.title.isEmpty { Text(verbatim: panel.title).font(.subheadline.bold()).foregroundStyle(ink).lineLimit(1) }
                                    if design.kind == .pie { PiePanel(panel: panel, design: design, ink: ink) } else { PlotPanel(panel: panel, content: content, design: design, quiet: quiet) }
                                }
                            }
                            // Keeps the panels of the last row as wide as the others.
                            ForEach(0..<max(0, first + across - panels.count), id: \.self) { _ in Color.clear }
                        }
                    }
                }
            }
            if !x.isEmpty { Text(verbatim: x).font(options?.labelFont ?? .caption).foregroundStyle(quiet) }
            if design.showsLegend, !content.series.isEmpty { legend }
        }
        .frame(height: options == nil ? design.height : nil)
        .preference(key: PlotLabels.self, value: labels)
    }

    private var legend: some View {
        LegendRow(spacing: 14) {
            ForEach(content.series.indices, id: \.self) { i in
                HStack(spacing: 5) {
                    Circle().fill(design.palette.color(i)).frame(width: 9, height: 9)
                    Text(verbatim: content.series[i]).font(.caption).foregroundStyle(ink)
                }
            }
        }
    }
}

/// Text that reads upwards and takes only the width of one line.
private struct SideLabel: View {
    let text: String
    let size: CGFloat

    var body: some View {
        Color.clear.frame(width: 1.6 * size).overlay {
            GeometryReader { place in
                Text(verbatim: text).font(.system(size: size)).lineLimit(1)
                    .frame(width: place.size.height, height: place.size.width)
                    .rotationEffect(.degrees(-90))
                    .position(x: place.size.width / 2, y: place.size.height / 2)
            }
        }
    }
}

/// Places its views in centred rows.
private struct LegendRow: Layout {
    var spacing: CGFloat

    private func rows(_ width: CGFloat, _ views: Subviews) -> [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [(Int, CGSize)], width: CGFloat, height: CGFloat)] = []
        for (i, view) in views.enumerated() {
            let size = view.sizeThatFits(.unspecified)
            if let last = rows.last, last.width + spacing + size.width <= width {
                rows[rows.count - 1].items.append((i, size))
                rows[rows.count - 1].width += spacing + size.width
                rows[rows.count - 1].height = max(last.height, size.height)
            } else { rows.append(([(i, size)], size.width, size.height)) }
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: rows.reduce(0) { $0 + $1.height } + 4 * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(bounds.width, subviews) {
            var x = bounds.midX - row.width / 2
            for (i, size) in row.items {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + 4
        }
    }
}

private struct PiePanel: View {
    let panel: PlotContent.Panel
    let design: PlotDesign
    let ink: Color
    @Environment(\.plotOptions) private var options

    var body: some View {
        Chart(panel.sectors) { sector in
            SectorMark(angle: .value("Rows", sector.value), angularInset: 1)
                .foregroundStyle(design.palette.color(sector.id).opacity(design.opacity))
                .annotation(position: .overlay) {
                    if design.showsValues, sector.share >= 0.04 {
                        Text(sector.share, format: .percent.precision(.fractionLength(0...1))).font(.caption.bold()).foregroundStyle(ink)
                    }
                }
        }
        .chartLegend(.hidden)
        .overlay {
            if options == nil, design.showsHover {
                GeometryReader { place in PlotHover(area: CGRect(origin: .zero, size: place.size), find: { panel.sector(at: $0, in: place.size) }, select: nil) }
            }
        }
    }
}

private struct PlotPanel: View {
    let panel: PlotContent.Panel
    let content: PlotContent
    let design: PlotDesign
    let quiet: Color
    @Environment(\.plotOptions) private var options

    private func color(_ series: Int) -> Color {
        content.series.isEmpty ? design.color ?? design.palette.color(0) : design.palette.color(series)
    }

    /// One colour for counts; two for correlations, from −1 to 1.
    private func shade(_ level: Double) -> Color {
        let base = level < 0 ? design.palette.color(1) : design.color ?? design.palette.color(0)
        return base.opacity(0.06 + 0.94 * abs(level) * design.opacity)
    }

    var body: some View {
        let chart = Chart {
            bands
            rects
            paths
            points
        }
        .chartLegend(.hidden)
        .chartXAxis { axis(content.xTicks, isX: true) }
        .chartYAxis { axis(content.yTicks, isX: false) }
        .chartPlotStyle { $0.clipped() }
        let xIsLog = design.xIsLogarithmic && design.kind.allowsLogarithm && content.xTicks == nil && content.x.lowerBound > 0
        let yIsLog = design.yIsLogarithmic && design.kind.allowsLogarithm && content.yTicks == nil && content.y.lowerBound > 0
        chart
            .chartXScale(domain: content.x, type: xIsLog ? .log : .linear)
            .chartYScale(domain: content.y, type: yIsLog ? .log : .linear)
            .chartOverlay { proxy in
                if options == nil, design.showsHover {
                    GeometryReader { place in
                        if let frame = proxy.plotFrame {
                            let area = place[frame], finder = PlotFinder(panel: panel, content: content, design: design, proxy: proxy, area: area)
                            PlotHover(area: area, fullAxis: finder.fullAxis, find: finder.find, select: finder.canSelect ? finder.summary : nil)
                        }
                    }
                }
            }
    }

    @ChartContentBuilder private var bands: some ChartContent {
        ForEach(panel.bands) { band in
            ForEach(band.slices) { slice in
                if band.isUpright {
                    AreaMark(xStart: .value("Low", slice.low), xEnd: .value("High", slice.high), y: .value("At", slice.at), series: .value("Band", band.id))
                        .foregroundStyle(color(band.series).opacity(band.isFaint ? 0.2 : design.opacity))
                } else {
                    AreaMark(x: .value("At", slice.at), yStart: .value("Low", slice.low), yEnd: .value("High", slice.high), series: .value("Band", band.id))
                        .foregroundStyle(color(band.series).opacity(band.isFaint ? 0.2 : design.opacity))
                }
            }
        }
    }

    private var labelPosition: AnnotationPosition {
        guard design.kind.hasBars, design.barLabelPlace == .above else { return .overlay }
        return content.isFlipped ? .trailing : .top
    }
    private var labelAlignment: Alignment {
        guard design.kind.hasBars else { return .center }
        return switch design.barLabelPlace {
        case .above, .middle: .center
        case .top: content.isFlipped ? .trailing : .top
        case .base: content.isFlipped ? .leading : .bottom
        }
    }

    @ChartContentBuilder private var rects: some ChartContent {
        ForEach(panel.rects) { rect in
            RectangleMark(xStart: .value("Left", rect.x.lowerBound), xEnd: .value("Right", rect.x.upperBound),
                          yStart: .value("Bottom", rect.y.lowerBound), yEnd: .value("Top", rect.y.upperBound))
                .foregroundStyle(rect.level.map(shade) ?? color(rect.series).opacity(design.opacity))
                .annotation(position: labelPosition, alignment: labelAlignment, spacing: 3) {
                    if !rect.text.isEmpty { Text(verbatim: rect.text).font(.caption2).foregroundStyle(quiet == .black ? .black : .primary).multilineTextAlignment(.center).fixedSize().padding(design.kind.hasBars && design.barLabelPlace != .above ? 3 : 0) }
                }
        }
    }

    @ChartContentBuilder private var paths: some ChartContent {
        ForEach(panel.paths) { path in
            ForEach(path.points) { point in
                LineMark(x: .value("x", point.x), y: .value("y", point.y), series: .value("Line", path.id))
                    .foregroundStyle(path.isInk ? (quiet == .black ? .black : .primary) : color(path.series).opacity(path.isFaint ? 0.45 : 1))
                    .lineStyle(StrokeStyle(lineWidth: path.isThin ? max(1, design.lineWidth / 2) : design.lineWidth, dash: path.isDashed ? [5, 4] : []))
            }
        }
    }

    @ChartContentBuilder private var points: some ChartContent {
        ForEach(panel.points) { point in
            PointMark(x: .value("x", point.x), y: .value("y", point.y))
                .symbolSize(point.size.map { 8 + 12 * design.pointSize * $0 } ?? design.pointSize)
                .foregroundStyle(color(point.series).opacity(design.opacity))
        }
    }

    @AxisContentBuilder private func axis(_ ticks: [PlotContent.Tick]?, isX: Bool) -> some AxisContent {
        // Larger text and narrower images leave room for fewer letters.
        let room = options.map { ($0.width / 482) / ($0.tickSize / 10) } ?? 1, font = options?.tickFont ?? .caption
        let isCrowded = isX && Double((ticks ?? []).reduce(0) { $0 + $1.name.count }) > 70 * room / Double(max(1, min(3, content.panels.count)))
        if let ticks {
            AxisMarks(preset: isX ? .aligned : .automatic, position: isX ? .bottom : .leading, values: ticks.map(\.value)) { mark in
                if design.kind == .timeSeries, design.showsGrid { AxisGridLine() }
                AxisValueLabel(anchor: isX ? .top : nil, collisionResolution: .disabled, orientation: isCrowded ? .vertical : .horizontal, horizontalSpacing: isX ? 0 : nil) {
                    if let value = mark.as(Double.self), let tick = ticks.first(where: { $0.value == value }) { Text(verbatim: tick.name).font(font).foregroundStyle(quiet) }
                }
            }
        } else {
            AxisMarks(preset: isX ? .aligned : .automatic, position: isX ? .bottom : .leading) {
                if design.showsGrid { AxisGridLine() }
                AxisTick()
                AxisValueLabel(anchor: isX ? .top : nil, horizontalSpacing: isX ? 0 : nil).font(font).foregroundStyle(quiet)
            }
        }
    }
}
