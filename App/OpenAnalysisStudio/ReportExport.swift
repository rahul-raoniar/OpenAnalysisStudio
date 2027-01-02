import AppKit
import OASData
import OASModels
import SwiftUI
import UniformTypeIdentifiers

/// A report for Word and PDF, from a test, a model or other tables.
@MainActor
struct ReportDocument {
    let content: ReportContent

    init(title: String, parts: [ReportContent.Part]) {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        content = ReportContent(title: title, parts: parts + [ReportContent.signature(version: version)])
    }

    init(_ report: TestReport) {
        self.init(title: report.title, parts: ReportContent.parts(report))
    }

    init(_ tables: [ExportTable], title: String) { self.init(title: title, parts: Self.parts(tables)) }

    init(_ result: ModelResult, name: String) {
        let summary = PlainSummary(fit: result.fit).lines
        var parts: [ReportContent.Part] = summary.isEmpty ? [] : [.heading(String(localized: "In plain words"))] + summary.map(ReportContent.Part.paragraph)
        if let comparison = result.fit.beforeAfter { parts.insert(contentsOf: [.heading(String(localized: "Before and after"))] + comparison.lines(result.fit).map(ReportContent.Part.paragraph), at: 0) }
        if let problem = PoissonFit(result.fit) { parts.insert(.paragraph(problem.text), at: 0) }
        parts += Self.parts(ResultTables.all(result.fit, name: name))
        let plots = Self.plots(result)
        if !plots.isEmpty { parts.append(.heading(String(localized: "Plots"))) }
        for (title, image) in plots { parts += [.paragraph(title), image] }
        self.init(title: name, parts: parts)
    }

    private init(_ content: ReportContent) { self.content = content }

    /// Says first that the data are made up.
    var markedAsExample: ReportDocument {
        ReportDocument(ReportContent(title: content.title, parts: ReportContent.exampleWarning + content.parts))
    }

    static func parts(_ tables: [ExportTable]) -> [ReportContent.Part] { ReportContent.parts(tables) }

    private static func plots(_ result: ModelResult) -> [(String, ReportContent.Part)] {
        var plots: [(String, ReportContent.Part)] = []
        var options = PlotOptions()
        (options.width, options.height, options.dotsPerInch) = (400, 270, 200)
        func add(_ title: String, _ plot: some View) {
            if let data = PlotImage.png(plot, options) { plots.append((title, .image(data, width: options.width, height: options.height, description: title))) }
        }
        let fit = result.fit
        if let result = fit.beforeAfter, result.periods.count > 1 { add(String(localized: "Both groups over time"), BeforeAfterPlot(result: result, outcome: result.outcomeTitle(fit))) }
        if fit.family.isBinary {
            add(String(localized: "ROC curve"), CurvePlot(points: result.roc, showsPoints: false, x: "False positive rate", y: "True positive rate"))
            add(String(localized: "Predicted and observed"), CurvePlot(points: result.calibration, showsPoints: true, x: "Mean predicted probability", y: "Observed share"))
        } else if fit.family.isCount {
            add(String(localized: "Observed and fitted counts"), CountPlot(shares: result.countShares))
        } else if let curves = fit.survival {
            add(String(localized: "Share still ongoing"), SurvivalPlot(curves: curves, fittedInSteps: fit.family == .cox))
        } else if !fit.family.isCategorical {
            add(String(localized: "Residuals and fitted values"), ScatterPlot(points: result.residuals, line: .zero, x: "Fitted value", y: "Residual"))
            if !result.quantiles.isEmpty { add(String(localized: "Normal Q–Q"), ScatterPlot(points: result.quantiles, line: .diagonal, x: "Normal quantile", y: "Standardised residual")) }
        }
        if !fit.marginalEffects.isEmpty {
            let height = options.height, rows = MarginalEffectPlot.rows(fit).count * max(2, MarginalEffectPlot.categories(fit).count)
            options.height = min(560, max(height, 70 + 17 * Double(rows)))
            add(String(localized: "Average marginal effects with 95% intervals"), MarginalEffectPlot(fit: fit))
            options.height = height
        }
        for c in fit.randomCoefficients { add(String(localized: "How the coefficient of \(c.name) differs"), DistributionPlot(coefficient: c)) }
        return plots
    }

    private static var page: CGSize { ReportContent.page }

    var word: Data { WordExport.document(content, pageWidth: Self.page.width, pageHeight: Self.page.height) }

    var pdf: Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: Self.page)
        guard let consumer = CGDataConsumer(data: data), let context = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle: content.title] as CFDictionary) else { return Data() }
        var writer = PDFWriter(context: context, page: Self.page)
        writer.write(content)
        return data as Data
    }
}

/// Lays a report out on pages, from the top down.
@MainActor
private struct PDFWriter {
    let context: CGContext
    let page: CGSize
    private let margin: CGFloat = 54
    private var y: CGFloat = 0
    private var number = 0

    init(context: CGContext, page: CGSize) { (self.context, self.page) = (context, page) }

    private var width: CGFloat { page.width - 2 * margin }
    private var left: CGFloat { page.height - margin - y }

    private mutating func startPage() {
        if number > 0 { endPage() }
        number += 1
        context.beginPDFPage(nil)
        // AppKit draws text downwards from the top.
        context.translateBy(x: 0, y: page.height)
        context.scaleBy(x: 1, y: -1)
        y = margin
    }
    private func endPage() {
        let text = Self.text("\(number)", size: 9, color: .darkGray, alignment: .center)
        draw(text, in: CGRect(x: margin, y: page.height - 36, width: width, height: 14))
        context.endPDFPage()
    }

    private static func text(_ string: String, size: CGFloat, isBold: Bool = false, color: NSColor = .black, alignment: NSTextAlignment = .left) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        return NSAttributedString(string: string, attributes: [.font: isBold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size), .foregroundColor: color, .paragraphStyle: style])
    }
    private func height(_ text: NSAttributedString, _ width: CGFloat) -> CGFloat {
        text.length == 0 ? 0 : ceil(text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading]).height)
    }
    private func draw(_ text: NSAttributedString, in rect: CGRect) {
        let old = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        text.draw(with: rect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        NSGraphicsContext.current = old
    }

    mutating func write(_ report: ReportContent) {
        startPage()
        put(Self.text(report.title, size: 18, isBold: true), after: 10)
        for (i, part) in report.parts.enumerated() {
            switch part {
            case .heading(let text):
                y += 10
                // A heading stays with the first lines of what follows.
                var next: CGFloat = 60
                if i + 1 < report.parts.count, case .image(_, _, let height, _) = report.parts[i + 1] { next = height + 40 }
                if left < next { startPage() }
                put(Self.text(text, size: 13, isBold: true), after: 6)
            case .paragraph(let text):
                if i + 1 < report.parts.count, case .image(_, _, let height, _) = report.parts[i + 1], left < height + 30 { startPage() }
                put(Self.text(text, size: 10.5), after: 6)
            case .note(let text): put(Self.text(text, size: 9, color: .darkGray), after: 4)
            case .table(let headers, let rows): table(headers, rows)
            case .image(let data, let wide, let high, _):
                let scale = min(1, width / wide), size = CGSize(width: wide * scale, height: high * scale)
                if left < size.height { startPage() }
                if let image = NSBitmapImageRep(data: data)?.cgImage {
                    context.saveGState()
                    context.translateBy(x: margin + (width - size.width) / 2, y: y + size.height)
                    context.scaleBy(x: 1, y: -1)
                    context.draw(image, in: CGRect(origin: .zero, size: size))
                    context.restoreGState()
                }
                y += size.height + 10
            }
        }
        endPage()
        context.closePDF()
    }

    private mutating func put(_ text: NSAttributedString, after gap: CGFloat) {
        let height = height(text, width)
        if left < height { startPage() }
        draw(text, in: CGRect(x: margin, y: y, width: width, height: height))
        y += height + gap
    }

    private mutating func table(_ headers: [String], _ rows: [[String]]) {
        guard !headers.isEmpty else { return }
        let widths = WordExport.columnWidths(headers, rows, total: width), isNumber = WordExport.numberColumns(headers, rows), size: CGFloat = headers.count > 8 ? 7.5 : 8.5
        func cells(_ row: [String], isHeader: Bool) -> [NSAttributedString] {
            headers.indices.map { Self.text($0 < row.count ? row[$0] : "", size: size, isBold: isHeader, alignment: isNumber[$0] ? .right : .left) }
        }
        func rowHeight(_ cells: [NSAttributedString]) -> CGFloat { zip(cells, widths).map { height($0, $1 - 6) }.max()! + 6 }
        func rule(_ thickness: CGFloat) {
            context.setStrokeColor(.black)
            context.setLineWidth(thickness)
            context.strokeLineSegments(between: [CGPoint(x: margin, y: y), CGPoint(x: margin + width, y: y)])
        }
        func line(_ cells: [NSAttributedString], _ height: CGFloat) {
            var x = margin
            for (cell, w) in zip(cells, widths) {
                draw(cell, in: CGRect(x: x + 3, y: y + 3, width: w - 6, height: height - 4))
                x += w
            }
        }
        let top = cells(headers, isHeader: true), topHeight = rowHeight(top)
        func header() -> CGFloat { rule(0.8); line(top, topHeight); return topHeight }
        if left < topHeight + 20 { startPage() }
        y += header()
        rule(0.4)
        for row in rows {
            let cells = cells(row, isHeader: false), height = rowHeight(cells)
            if left < height {
                rule(0.8)
                startPage()
                y += header()
                rule(0.4)
            }
            line(cells, height)
            y += height
        }
        rule(0.8)
        y += 10
    }
}

extension UTType {
    static let docx = UTType("org.openxmlformats.wordprocessingml.document") ?? .data
}

/// The ways to save a report and its tables, for use in any menu.
struct ReportButtons: View {
    let name: String
    var isExample = false
    let document: () -> ReportDocument
    let tables: () -> [ExportTable]

    var body: some View {
        let name = isExample ? Example.fileName(name) : name
        Button("Report to Word…") { SavePanel.save(report.word, name: name, type: .docx) }
        Button("Report to PDF…") { SavePanel.save(report.pdf, name: name, type: .pdf) }
        Divider()
        Button("All Tables to Excel…") { SavePanel.save(TableExport.excel(marked), name: name, type: .xlsx) }
        Button("All Tables to CSV…") { SavePanel.save(TableExport.csv(marked), name: name, type: .commaSeparatedText) }
    }

    private var report: ReportDocument { isExample ? document().markedAsExample : document() }
    private var marked: [ExportTable] { isExample ? Example.marked(tables()) : tables() }
}

struct ReportMenu: View {
    let name: String
    let isExample: Bool
    let document: () -> ReportDocument
    let tables: () -> [ExportTable]

    init(name: String, isExample: Bool, document: @escaping () -> ReportDocument, tables: @escaping () -> [ExportTable]) { (self.name, self.isExample, self.document, self.tables) = (name, isExample, document, tables) }

    var body: some View {
        Menu("Save", systemImage: "square.and.arrow.down") { ReportButtons(name: name, isExample: isExample, document: document, tables: tables) }
            .help("Save these results for Word, PDF, Excel or other programs")
    }
}
