import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// An example of a guide in Help that the app can open with every choice filled in.
enum Example: Hashable, Sendable {
    case model(Guide), test(HypothesisTest), plot(PlotKind), series(SeriesKind), study

    var sheet: ExampleSheet {
        switch self {
        case .model(let guide): guide.sheet
        case .test(let test): ExampleSheet(test: test)
        case .plot: .homes()
        case .series(let kind): kind.sheet
        case .study: .junctions()
        }
    }

    /// The guide that the example belongs to.
    var page: HelpDestination {
        switch self {
        case .model(let guide): .guide(guide)
        case .test(let test): .test(test)
        case .plot(let kind): .plot(kind)
        case .series(let kind): .series(kind)
        case .study: .topic(.beforeAfter)
        }
    }

    static let warning: LocalizedStringResource = "Example data, not for research. These numbers are made up."

    /// For the names of files, so that they are not mistaken for real results.
    static func fileName(_ name: String) -> String { String(localized: "\(name) (made-up data)") }

    static func marked(_ tables: [ExportTable]) -> [ExportTable] {
        tables.map { ExportTable(title: $0.title, headers: $0.headers, rows: $0.rows, notes: $0.notes + [String(localized: warning)]) }
    }
}
