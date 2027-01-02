import Foundation
import OASData
import OASModels

/// What the reports of both apps say. The apps add their plots and lay the pages out.
extension ReportContent {
    static func parts(_ tables: [ExportTable]) -> [Part] {
        tables.flatMap { table -> [Part] in
            let shown = table.shown
            // Columns that are empty in every row only take room.
            let used = shown.headers.indices.filter { j in shown.rows.contains { j < $0.count && !$0[j].isEmpty } }
            return [.heading(table.title), .table(headers: used.map { shown.headers[$0] }, rows: shown.rows.map { row in used.map { $0 < row.count ? row[$0] : "" } })] + table.notes.map(Part.note)
        }
    }

    static func parts(_ report: TestReport) -> [Part] {
        [.paragraph(report.conclusion), .paragraph(report.citation), .note(String(localized: "It assumes: \(String(localized: report.choice.test.info.assumes))"))] + parts(report.tables)
    }

    /// The last line of every report.
    static func signature(version: String) -> Part {
        .note(String(localized: "Made with Open Analysis Studio \(version) on \(Date.now.formatted(date: .long, time: .omitted))."))
    }

    /// Says first that the data are made up.
    static var exampleWarning: [Part] { [.heading(String(localized: "Example data")), .paragraph(String(localized: Example.warning))] }

    /// Letter where it is usual, and A4 elsewhere.
    static var page: CGSize { ["US", "CA", "MX"].contains(Locale.current.region?.identifier) ? CGSize(width: 612, height: 792) : CGSize(width: 595.28, height: 841.89) }
}
