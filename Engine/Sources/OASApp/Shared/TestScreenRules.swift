import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension ExportTable {
    /// The table as people read it: p-values short, and whole numbers without decimals.
    var shown: TableText {
        let p = String(localized: "p-value")
        return TableText(headers: headers, rows: rows.map { row in
            zip(headers, row).map { header, value in
                switch value {
                case .text(let text): text
                case .number(let x): header == p ? Format.p(x) : x.isFinite && x == x.rounded() && abs(x) < 1e9 ? x.formatted(.number.precision(.fractionLength(0))) : Format.number(x)
                }
            }
        })
    }
}

extension TestChoice {
    var usedColumns: [Int] {
        let own: [Int?] = switch test.input {
        case .number, .count, .category: [variable]
        case .twoGroups: isInTwoColumns ? [variable, second] : [variable, group]
        case .groups, .orderedGroups, .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups, .twoCategories: [variable, group]
        case .pairOfNumbers, .twoNumbers, .sameCategories: [variable, second]
        case .controlled: [variable, second] + columns
        case .numbers, .yesNoColumns, .numbersAgainst: columns
        case .stratified, .factors: [variable, group, factor]
        case .numbersTwoGroups, .numbersGroups: columns + [group]
        case .survival: [variable, second, group]
        case .series: [variable, time]
        case .twoSeries: [variable, second, time]
        }
        return own.compactMap { $0 }
    }

    /// Changes the test, and keeps the variables and settings that fit it.
    mutating func use(_ test: HypothesisTest, _ variables: [Variable]) {
        guard test != self.test else { return }
        if test.referenceTitle.map({ String(localized: $0) }) != self.test.referenceTitle.map({ String(localized: $0) }) { reference = nil }
        if test.usualLags != self.test.usualLags { lags = nil }
        if test.family == .timeSeries, self.test.family != .timeSeries, time == nil {
            // A date with one row each is almost certainly the time.
            time = variables.first { $0.column.kind == .date && $0.column.missingCount == 0 && $0.column.levels.count == $0.column.cells.count }?.id
        }
        self.test = test
        makeSuitable(variables)
    }

    /// Leaves out variables that do not suit the test, and fills in those it needs.
    mutating func makeSuitable(_ variables: [Variable]) {
        let useful = variables.filter { !$0.column.hints.contains(.looksLikeIdentifier) }
        let numeric = useful.filter { $0.column.kind == .numeric }.map(\.id), grouping = useful.filter { [.binary, .categorical].contains($0.column.kind) && $0.column.levels.count > 1 }.map(\.id)
        let binary = grouping.filter { variables[$0].column.levels.count == 2 }
        let allNumeric = variables.filter { $0.column.kind == .numeric }.map(\.id), allGrouping = variables.filter { [.binary, .categorical].contains($0.column.kind) }.map(\.id)
        var taken: [Int] = []
        func pick(_ now: Int?, _ allowed: [Int], _ first: [Int]) -> Int? {
            let new = now.flatMap { allowed.contains($0) && !taken.contains($0) ? $0 : nil } ?? first.first { !taken.contains($0) } ?? allowed.first { !taken.contains($0) }
            if let new { taken.append(new) }
            return new
        }
        let input = test.input
        switch input {
        case .number, .count, .twoGroups, .groups, .orderedGroups, .factors, .pairOfNumbers, .twoNumbers, .controlled, .survival, .series, .twoSeries: variable = pick(variable, allNumeric, numeric)
        case .category, .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups, .sameCategories: variable = pick(variable, allGrouping, binary + grouping)
        case .twoCategories: variable = test == .fisherExact ? pick(variable, binary, binary) : pick(variable, allGrouping, grouping)
        case .stratified: variable = pick(variable, binary, binary)
        default: break
        }
        switch input {
        case .pairOfNumbers, .twoNumbers, .controlled, .twoSeries: second = pick(second, allNumeric, numeric)
        case .twoGroups where isInTwoColumns: second = pick(second, allNumeric, numeric)
        case .sameCategories:
            // The second answer has the categories of the first.
            let same = variable.map { v in allGrouping.filter { Set(variables[$0].column.levels) == Set(variables[v].column.levels) } } ?? []
            second = pick(second, allGrouping, same + grouping)
        case .survival: second = pick(second, allGrouping, binary)
        default: break
        }
        switch input {
        case .twoGroups, .groups, .orderedGroups, .factors, .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups, .numbersTwoGroups, .numbersGroups, .survival: group = pick(group, allGrouping, grouping)
        case .twoCategories: group = test == .fisherExact ? pick(group, binary, binary) : pick(group, allGrouping, grouping)
        case .stratified: group = pick(group, binary, binary)
        default: break
        }
        if let t = time, taken.contains(t) || !variables.indices.contains(t) || ![.date, .numeric].contains(variables[t].column.kind) { time = nil }
        if input == .factors || input == .stratified { factor = pick(factor, allGrouping, grouping) }
        switch input {
        case .numbers, .numbersAgainst, .numbersTwoGroups, .numbersGroups: columns = columns.filter(allNumeric.contains)
        case .yesNoColumns: columns = columns.filter(binary.contains)
        case .controlled: columns = columns.filter { allNumeric.contains($0) && !taken.contains($0) }
        default: break
        }
    }
}
