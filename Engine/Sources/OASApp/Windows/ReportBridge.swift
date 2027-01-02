#if os(Windows)
import Foundation
import OASData
import OASModels

/// A table as it is shown and copied.
struct TableView: Encodable {
    let title: String, headers: [String], rows: [[String]], html: String, tabbed: String

    init(_ title: String, _ text: TableText) { (self.title, headers, rows, html, tabbed) = (title, text.headers, text.rows, text.html, text.tabbed) }
    init(_ table: ExportTable) { self.init(table.title, table.shown) }
}

/// A finished report. The screens draw its plots, for the PDF directly and for Word as pictures.
struct Report {
    enum Part { case text(ReportContent.Part), plot(title: String, PlotContentView, height: Double = 270) }
    let title: String, isExample: Bool
    var parts: [Part], tables: [ExportTable]
    static let plotSize = CGSize(width: 400, height: 270)

    init(title: String, isExample: Bool, _ parts: [ReportContent.Part], tables: [ExportTable]) {
        (self.title, self.isExample, self.tables) = (title, isExample, tables)
        self.parts = parts.map(Part.text)
    }

    var fileName: String { isExample ? Example.fileName(title) : title }

    private func all(version: String) -> [Part] {
        (isExample ? ReportContent.exampleWarning.map(Part.text) : []) + parts + [.text(ReportContent.signature(version: version))]
    }

    func word(version: String, pictures: [Data]) -> Data {
        var left = pictures[...]
        let content = all(version: version).flatMap { part -> [ReportContent.Part] in
            switch part {
            case .text(let text): return [text]
            case .plot(let title, _, let height):
                guard let picture = left.popFirst() else { return [] }
                return [.paragraph(title), .image(picture, width: Self.plotSize.width, height: height, description: title)]
            }
        }
        return WordExport.document(ReportContent(title: title, parts: content), pageWidth: ReportContent.page.width, pageHeight: ReportContent.page.height)
    }

    func file(_ format: String, version: String, pictures: [Data]) -> Data {
        let tables = isExample ? Example.marked(tables) : tables
        return switch format {
        case "xlsx": TableExport.excel(tables)
        case "csv": TableExport.csv(tables)
        default: word(version: version, pictures: pictures)
        }
    }

    /// For the PDF, with the widths of the columns in points.
    struct View: Encodable {
        struct Part: Encodable {
            let kind: String
            var text = "", headers: [String] = [], rows: [[String]] = [], widths: [Double] = [], isNumber: [Bool] = []
            var plot: PlotContentView?, height = 0.0
        }
        let title: String, fileName: String, width: Double, height: Double, plotWidth: Double, plotHeight: Double, parts: [Part]
    }

    func view(version: String) -> View {
        let page = ReportContent.page
        return View(title: title, fileName: fileName, width: page.width, height: page.height, plotWidth: Self.plotSize.width, plotHeight: Self.plotSize.height, parts: all(version: version).compactMap { part in
            switch part {
            case .plot(let title, let plot, let height): .init(kind: "plot", text: title, plot: plot, height: height)
            case .text(.heading(let text)): .init(kind: "heading", text: text)
            case .text(.paragraph(let text)): .init(kind: "paragraph", text: text)
            case .text(.note(let text)): .init(kind: "note", text: text)
            case .text(.table(let headers, let rows)):
                .init(kind: "table", headers: headers, rows: rows, widths: WordExport.columnWidths(headers, rows, total: page.width - 108), isNumber: WordExport.numberColumns(headers, rows))
            case .text(.image): nil
            }
        })
    }
}

extension PlotContentView {
    /// A plot of results: fixed shapes, without choices or a pointer.
    init(x: String, y: String, height: Double, over: (ClosedRange<Double>, ClosedRange<Double>), series: [String] = [], colors: [String], rects: [Rect] = [], bands: [Band] = [], paths: [Path] = [], points: [ModelResult.Point] = [], pointSeries: [Int]? = nil,
         opacity: Double = 1, pointSize: Double = 18, lineWidth: Double = 2, hasBars: Bool = false, xTicks: [Tick]? = nil, yTicks: [Tick]? = nil) {
        (kind, title, notes, self.series) = ("result", "", [], series)
        (xLabel, yLabel, self.height) = (x, y, height)
        (self.x, self.y) = ([over.0.lowerBound, over.0.upperBound], [over.1.lowerBound, over.1.upperBound])
        (self.xTicks, self.yTicks) = (xTicks, yTicks)
        (xIsLog, yIsLog, isFlipped, showsGrid, showsLegend, showsValues, showsHover, self.hasBars, barLabelPlace) = (false, false, false, true, true, false, false, hasBars, hasBars ? "above" : "middle")
        (self.opacity, self.pointSize, self.lineWidth, self.colors, color) = (opacity, pointSize, lineWidth, colors, colors[0])
        (fullAxis, canSelect) = (nil, false)
        panels = [Panel(id: 0, title: "", rects: rects, bands: bands, paths: paths, sectors: [], x: points.map(\.x), y: points.map(\.y), series: pointSeries ?? points.map { _ in 0 }, sizes: [])]
    }

    static func line(_ points: [(Double, Double)], _ series: Int, isDashed: Bool = false, isThin: Bool = false) -> Path {
        let drawn = points.filter { $0.0.isFinite && $0.1.isFinite }
        return Path(x: drawn.map(\.0), y: drawn.map(\.1), series: series, isDashed: isDashed, isThin: isThin, isInk: false, isFaint: false)
    }
}
#endif
