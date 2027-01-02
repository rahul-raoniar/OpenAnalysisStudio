#if os(Windows)
import Foundation
import OASData
import OASModels

/// A card as the screens draw it: a title, and its parts from top to bottom.
struct CardView: Encodable {
    let title: String
    var parts: [PartView] = []
    /// A plot fills the card, with these parts above it and `below` under it.
    var plot: PlotContentView?
    var fileName = ""
    var below: [PartView] = []
    var tint: String?

    init(_ title: LocalizedStringResource, _ parts: [PartView?], tint: String? = nil) { (self.title, self.parts, self.tint) = (String(localized: title), parts.compactMap { $0 }, tint) }
    init(_ plot: ResultPlot, above: [PartView] = []) { (title, parts, self.plot, fileName, below) = (plot.title, above, plot.plot, plot.fileName, plot.notes.map { PartView.note("\($0)") }) }
}

struct PartView: Encodable {
    enum Kind: String, Encodable {
        /// Words: ordinary, larger, a small explanation, and with a sign for information, a warning, a good result or a direction.
        case text, large, huge, note, info, warning, good, up, down, heading
        case table, statistics, button, form, more, share
    }
    struct Item: Encodable { let name: String, value: String, help: String }

    let kind: Kind
    var text = "", id = ""
    var table: TableView?
    /// The rows in heavier type, and what "Open" in each row sends.
    var strong: [Bool] = [], opens: [String] = []
    /// Single cells in heavier type, as row and column, and the row under a stronger line.
    var cells: [[Int]] = [], lineAbove: Int?
    var items: [Item] = [], fields: [FormField] = [], parts: [PartView] = []
    var share = 0.0

    private static func words(_ kind: Kind, _ text: LocalizedStringResource) -> Self { .init(kind: kind, text: String(localized: text).replacing("**", with: "")) }
    static func text(_ x: LocalizedStringResource) -> Self { words(.text, x) }
    static func large(_ x: LocalizedStringResource) -> Self { words(.large, x) }
    static func huge(_ x: LocalizedStringResource) -> Self { words(.huge, x) }
    static func note(_ x: LocalizedStringResource) -> Self { words(.note, x) }
    static func info(_ x: LocalizedStringResource) -> Self { words(.info, x) }
    static func warning(_ x: LocalizedStringResource) -> Self { words(.warning, x) }
    static func good(_ x: LocalizedStringResource) -> Self { words(.good, x) }
    static func heading(_ x: LocalizedStringResource) -> Self { words(.heading, x) }
    static func button(_ id: String, _ title: LocalizedStringResource, help: LocalizedStringResource = "") -> Self { .init(kind: .button, text: String(localized: title), id: id, items: [.init(name: "", value: "", help: String(localized: help))]) }
    static func form(_ fields: [FormField]) -> Self { .init(kind: .form, fields: fields) }

    /// Explanations that not everyone needs, behind one line. Nil if there are none.
    static func more(_ parts: [PartView?]) -> Self? {
        let parts = parts.compactMap { $0 }
        return parts.isEmpty ? nil : .init(kind: .more, text: "More about this table", parts: parts)
    }

    struct Row { let name: String; var detail: String?; let values: [String]; var isStrong = false }

    static func table(_ headers: [LocalizedStringResource], _ rows: [Row]) -> Self { table("Variable", headers, rows) }
    static func table(_ name: LocalizedStringResource, _ headers: [LocalizedStringResource], _ rows: [Row], opens: [String] = []) -> Self {
        .init(kind: .table, table: TableView("", TableText(headers: [String(localized: name)] + headers.map { String(localized: $0) }, rows: rows.map { row in [row.name + (row.detail.map { " (\($0))" } ?? "")] + row.values })),
              strong: rows.map(\.isStrong), opens: opens)
    }
}

extension PartView.Row {
    init(_ e: Estimate, _ values: [String]) {
        self.init(name: e.level.map { "\(e.variable): \($0)" } ?? e.variable, detail: e.reference.map { "compared with \($0)" }, values: values, isStrong: e.pValue < 0.05)
    }
}
#endif
