import Foundation
import OASData
import OASModels
import Synchronization

struct FittingProgress {
    let family: ModelFamily
    let position: Int
    let count: Int
}

/// Tells a calculation on other threads to end.
final class StopSignal: Sendable {
    private let flag = Atomic(false)
    var isSet: Bool { flag.load(ordering: .relaxed) }
    func set() { flag.store(true, ordering: .relaxed) }
}

struct LoadedFile: Sendable {
    /// A model that was saved with the data.
    struct Saved: Sendable {
        let name: String
        let result: KeptResult
    }

    /// New for every file that is opened, even the same one again.
    let id = UUID()
    let name: String
    /// Made-up data, which every screen and report has to say.
    var isExample = false
    /// Set when it was opened from a guide in Help.
    var example: Example?
    /// Nil for a text file, which holds a single table.
    let workbook: ExcelWorkbook?
    let sheet: ExcelWorkbook.Sheet?
    let rowCount: Int
    let missingCount: Int
    let warnings: [String]
    let rows: [DataRow]
    var variables: [Variable]
    var saved: [Saved] = []

    init(name: String, columns: [DataColumn], saved: [Saved], isExample: Bool) {
        self.isExample = isExample
        self.name = name
        self.saved = saved
        workbook = nil
        sheet = nil
        rowCount = columns.first?.cells.count ?? 0
        missingCount = columns.reduce(0) { $0 + $1.missingCount }
        warnings = []
        rows = (0..<rowCount).map(DataRow.init)
        variables = columns.map(Variable.init)
    }

    init(_ saved: SavedModels) {
        // The data are shown as the newest model read them.
        self.init(name: saved.dataName, columns: saved.models.last!.columns, saved: saved.models.map { model in
            switch model.result {
            case .model(let fit): .init(name: model.name, result: .model(ModelResult(fit, columns: model.columns)))
            case .series(let fit): .init(name: model.name, result: .series(SeriesReport(fit: fit, columns: model.columns)))
            }
        }, isExample: saved.isExample)
    }

    init(name: String, example: Example, table: DataTable) {
        self.init(name: name, table: table)
        (isExample, self.example) = (true, example)
    }

    init(name: String, workbook: ExcelWorkbook, sheet: ExcelWorkbook.Sheet) throws {
        self.init(name: name, table: try DataTable(workbook: workbook, sheet: sheet), workbook: workbook, sheet: sheet)
    }

    init(name: String, table: DataTable, workbook: ExcelWorkbook? = nil, sheet: ExcelWorkbook.Sheet? = nil) {
        self.name = name
        self.workbook = workbook
        self.sheet = sheet
        rowCount = table.rowCount
        missingCount = table.columns.reduce(0) { $0 + $1.missingCount }
        warnings = table.warnings
        rows = (0..<table.rowCount).map(DataRow.init)
        variables = table.columns.map(Variable.init)
    }
}

struct DataRow: Identifiable, Sendable {
    let id: Int
}

/// A column with the small summary shown beside it.
struct Variable: Identifiable, Sendable {
    struct Bar: Identifiable, Equatable, Sendable {
        let id: Int
        let label: String
        let count: Int
    }

    private(set) var column: DataColumn
    private(set) var bars: [Bar]
    private(set) var summary: String
    /// Of the values as numbers and as categories, whichever type is chosen.
    let statistics: NumericSummary?
    let levelCounts: [Int]

    var id: Int { column.id }

    init(_ column: DataColumn) {
        self.column = column
        statistics = column.numericSummary
        levelCounts = column.levelCounts
        (bars, summary) = Self.describe(column)
    }

    mutating func setKind(_ kind: ColumnKind) {
        guard column.setKind(kind) else { return }
        (bars, summary) = Self.describe(column)
    }

    private static func describe(_ column: DataColumn) -> (bars: [Bar], summary: String) {
        switch column.kind {
        case .empty:
            return ([], String(localized: "No values"))
        case .numeric:
            let x = (column.numbers ?? []).compactMap { $0 }
            guard let low = x.min(), let high = x.max() else { return ([], "") }
            let mean = x.reduce(0, +) / Double(x.count)
            let format = FloatingPointFormatStyle<Double>.number.precision(.significantDigits(1...4))
            let text = String(localized: "\(low.formatted(format)) to \(high.formatted(format)), mean \(mean.formatted(format))")
            let isDiscrete = column.levels.count <= 12
            return (isDiscrete ? levelBars(column) : histogram(x, low, high), text)
        case .date:
            let dates = column.cells.compactMap { if case .date(let d) = $0 { d } else { nil } }
            guard let low = dates.min(), let high = dates.max() else { return ([], "") }
            return (histogram(dates.map(\.serial), low.serial, high.serial),
                    String(localized: "\(low.description) to \(high.description)"))
        case .binary, .categorical:
            let shown = column.levels.prefix(4).formatted(.list(type: .and, width: .narrow))
            let count = column.levels.count
            return (count <= 24 ? levelBars(column) : [],
                    count <= 4 ? shown : String(localized: "\(count.formatted()) categories"))
        }
    }

    private static func levelBars(_ column: DataColumn) -> [Bar] {
        column.levelCounts.enumerated().map { Bar(id: $0, label: column.levels[$0], count: $1) }
    }

    private static func histogram(_ x: [Double], _ low: Double, _ high: Double) -> [Bar] {
        let bins = 20
        guard high > low else { return [Bar(id: 0, label: "", count: x.count)] }
        var counts = [Int](repeating: 0, count: bins)
        for value in x { counts[min(bins - 1, Int((value - low) / (high - low) * Double(bins)))] += 1 }
        return counts.enumerated().map { Bar(id: $0, label: "", count: $1) }
    }
}
