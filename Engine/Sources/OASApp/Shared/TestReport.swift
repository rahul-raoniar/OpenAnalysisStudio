import Foundation
import OASData
import OASModels

/// A finished test with the words and tables that the screen shows and the files hold.
struct TestReport: Sendable {
    let choice: TestChoice
    let result: TestResult
    /// The names of the variables that were used.
    let variables: [String]

    var title: String { String(localized: choice.test.info.title) }
    private var level: String { (1 - choice.confidence).formatted(.number.precision(.significantDigits(1...3))) }
    private var percent: String { (choice.test.isEquivalence ? 0.9 : choice.confidence).formatted(.percent.precision(.fractionLength(0...1))) }

    /// The answer in one sentence.
    var conclusion: String {
        let null = String(localized: choice.test.info.null)
        guard let p = result.p else { return String(localized: "The p-value is above 0.1. The data do not speak against this: \(null)") }
        let shown = p < 0.001 ? String(localized: "p is below 0.001") : "p = \(Format.p(p))"
        if p < 1 - choice.confidence { return String(localized: "\(shown), which is below \(level). The data speak against this: \(null)") }
        return String(localized: "\(shown), which is not below \(level). The data do not speak against this: \(null) That does not prove that it is true.")
    }

    /// The numbers as papers print them.
    var citation: String {
        guard let row = result.rows.first else { return "" }
        let df = row.df.isEmpty ? "" : "(" + row.df.map(Self.df).joined(separator: ", ") + ")"
        var text = "\(row.symbol)\(df) = \(Self.statistic(row.value))"
        if let p = row.p { text += p < 0.001 ? ", p < 0.001" : ", p = \(Format.p(p))" }
        // One estimate for each group or column would not say which one it is.
        if let e = result.estimates.first, e.term.isEmpty {
            text += ", \(Self.inSentence(String(localized: e.quantity.title))) = \(e.quantity.isCount ? Self.df(e.value) : Format.number(e.value))"
            if let low = e.lower, let high = e.upper { text += ", \(percent) CI [\(Format.number(low)), \(Format.number(high))]" }
        }
        return text
    }

    /// Starts with a small letter, except for names of people.
    private static func inSentence(_ title: String) -> String { title.contains("’") ? title : title.prefix(1).lowercased() + title.dropFirst() }

    static func df(_ x: Double) -> String { x.formatted(.number.precision(.fractionLength(0...2))) }
    /// Counts and rank sums are whole numbers or halves.
    static func statistic(_ x: Double) -> String { x == (x * 2).rounded() / 2 ? x.formatted(.number.precision(.fractionLength(0...1))) : Format.number(x) }

    /// The sentence, the settings and every table with all digits.
    var tables: [ExportTable] {
        typealias V = ExportTable.Value
        func optional(_ x: Double?) -> V { x.map(V.number) ?? .text("") }
        let settings = settings
        var tables = [ExportTable(title: String(localized: "Test"), headers: [String(localized: "Item"), String(localized: "Value")],
                                  rows: settings.map { [.text($0.0), .text($0.1)] }, notes: result.notes.map { String(localized: $0.text) })]
        let mostDF = result.rows.map(\.df.count).max() ?? 0, hasSquares = result.rows.contains { $0.sumOfSquares != nil }, hasTerms = result.rows.contains { !$0.term.isEmpty }
        tables.append(ExportTable(title: String(localized: "Result"),
            headers: (hasTerms ? [String(localized: "Term")] : []) + (hasSquares ? [String(localized: "Sum of squares")] : []) + [String(localized: "Statistic"), String(localized: "Value")]
                + (0..<mostDF).map { mostDF == 1 ? "df" : "df \($0 + 1)" } + [String(localized: "p-value")],
            rows: result.rows.map { r in
                var row: [V] = hasTerms ? [.text(r.term)] : []
                if hasSquares { row.append(optional(r.sumOfSquares)) }
                row += [.text(r.symbol), .number(r.value)]
                row += (0..<mostDF).map { $0 < r.df.count ? .number(r.df[$0]) : .text("") }
                return row + [optional(r.p)]
            }))
        if !result.estimates.isEmpty {
            tables.append(ExportTable(title: String(localized: "Estimates and effect sizes"), headers: [String(localized: "Quantity"), String(localized: "Value"), String(localized: "\(percent) low"), String(localized: "\(percent) high")],
                rows: result.estimates.map { [.text(Self.name($0)), .number($0.value), optional($0.lower), optional($0.upper)] }))
        }
        if !result.groups.isEmpty {
            tables.append(ExportTable(title: String(localized: "Groups"), headers: [String(localized: "Name"), String(localized: "Rows"), String(localized: "Mean"), String(localized: "Std. dev."), String(localized: "Median")],
                rows: result.groups.map { [.text($0.name), .number(Double($0.count)), .number($0.mean), optional($0.standardDeviation), .number($0.median)] }))
        }
        if let method = result.method, !result.comparisons.isEmpty {
            tables.append(ExportTable(title: String(localized: method.title), headers: [String(localized: "First"), String(localized: "Second"), String(localized: "Difference"), String(localized: "\(percent) low"),
                                                                                       String(localized: "\(percent) high"), String(localized: "Statistic"), String(localized: "p-value")],
                rows: result.comparisons.map { [.text($0.first), .text($0.second), .number($0.difference), optional($0.lower), optional($0.upper), .number($0.statistic), .number($0.p)] }))
        }
        if let t = result.table {
            func table(_ title: String, _ values: [[Double]]) -> ExportTable {
                ExportTable(title: title, headers: [""] + t.columns, rows: values.enumerated().map { [.text(t.rows[$0])] + $1.map(V.number) })
            }
            tables.append(table(String(localized: "Counts"), t.counts))
            if let expected = t.expected { tables.append(table(String(localized: "Expected counts"), expected)) }
        }
        return tables
    }

    static func name(_ e: TestResult.Estimate) -> String { String(localized: e.quantity.title) + (e.term.isEmpty ? "" : ": \(e.term)") }

    private var settings: [(String, String)] {
        let test = choice.test
        var list = [(String(localized: "Test"), title)]
        if let kind = test.kindTitle { list.append((String(localized: "Kind"), String(localized: kind))) }
        list.append((String(localized: "Variables"), variables.joined(separator: ", ")))
        list.append((String(localized: "Rows used"), result.observations.formatted(.number.grouping(.never))))
        list.append((String(localized: "Null hypothesis"), String(localized: test.info.null)))
        if let title = test.referenceTitle { list.append((String(localized: title), choice.reference.map { "\($0)" } ?? (test == .runs ? String(localized: "Median") : "\(choice.defaultReference)"))) }
        if test.family == .timeSeries { list.append((String(localized: "Order of the rows"), choice.time == nil ? String(localized: "Order of the sheet") : variables.last ?? "")) }
        if test.hasTrendChoice { list.append((String(localized: "Steady around"), choice.hasTrend ? String(localized: "A straight trend") : String(localized: "A level"))) }
        if let lags = choice.lags ?? test.usualLags, test.hasLags { list.append((String(localized: "Lags"), "\(lags)")) }
        if test.isEquivalence, let margin = choice.margin { list.append((String(localized: "Margin"), "± \(margin)")) }
        if test.hasDirection { list.append((String(localized: "Alternative"), String(localized: choice.alternative.title))) }
        list.append((String(localized: "Result"), citation))
        list.append((String(localized: "Conclusion"), conclusion))
        return list
    }
}

extension TestResult.Quantity {
    /// Whether it is a whole number.
    var isCount: Bool { self == .lags || self == .changePoint }
}

extension Alternative {
    var title: LocalizedStringResource {
        switch self {
        case .twoSided: "Different (two-sided)"
        case .less: "Less"
        case .greater: "Greater"
        }
    }
}

extension HypothesisTest {
    var isEquivalence: Bool { [.oneSampleEquivalence, .twoSampleEquivalence, .pairedEquivalence].contains(self) }

    /// The name of the value to compare with, if the test has one.
    var referenceTitle: LocalizedStringResource? {
        switch self {
        case .oneSampleZ, .oneSampleT, .oneSampleEquivalence: "Hypothesized mean"
        case .signedRank, .signTest: "Hypothesized median"
        case .oneVariance: "Hypothesized standard deviation"
        case .oneProportion, .binomial: "Hypothesized proportion"
        case .oneRate: "Hypothesized rate"
        case .twoSampleZ, .pooledT, .welchT, .pairedT, .pairedSignedRank, .pairedSign: "Hypothesized difference"
        case .runs: "Middle value"
        default: nil
        }
    }
}
