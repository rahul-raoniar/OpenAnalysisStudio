#if os(Windows)
import Foundation
import OASData
import OASModels

/// Every test, to choose one.
struct TestListView: Encodable {
    struct Test: Encodable { let id: String, title: String, use: String, badge: String?, isParametric: Bool }
    struct Topic: Encodable { let title: String, tests: [Test] }
    struct Family: Encodable { let id: String, title: String, color: String, topics: [Topic] }
    let families = HypothesisTest.Family.allCases.map { f in
        Family(id: caseName(f), title: text(f.title), color: f.color.hex, topics: f.topics.map { topic, tests in
            Topic(title: text(topic.title), tests: tests.map { Test(id: $0.rawValue, title: text($0.info.title), use: text($0.info.use), badge: $0.kindTitle.map(text), isParametric: $0.isParametric == true) })
        })
    }
}

private func text(_ x: LocalizedStringResource) -> String { String(localized: x) }

/// The chosen test and its choices, in the order of the Mac app's TestSetup.
struct TestStateView: Encodable {
    struct Other: Encodable { let id: String, title: String }
    let test: String, family: String, title: String, familyTitle: String, color: String, use: String, null: String, assumes: String, badge: String?, isParametric: Bool, isChoosing: Bool
    let othersTitle: String, others: [Other], form: [FormSection]

    init(_ choice: TestChoice, _ variables: [Variable], isChoosing: Bool) {
        let t = choice.test, info = t.info
        (test, family, familyTitle, color) = (t.rawValue, caseName(t.family), text(t.family.title), t.family.color.hex)
        (title, use, null, assumes) = (text(info.title), text(info.use), text(info.null), text(info.assumes))
        (badge, isParametric, self.isChoosing) = (t.kindTitle.map(text), t.isParametric == true, isChoosing)
        othersTitle = t.isParametric == true ? "Nonparametric alternative:" : "Parametric alternative:"
        others = t.counterparts.map { Other(id: $0.rawValue, title: text($0.info.title)) }
        form = [FormSection(title: "", fields: choice.inputFields(variables) + choice.settingFields)]
    }
}

extension TestChoice {
    private func levels(_ c: Int?, _ variables: [Variable]) -> [String] { c.flatMap { variables.indices.contains($0) ? variables[$0].column.levels : nil } ?? [] }

    fileprivate func inputFields(_ variables: [Variable]) -> [FormField] {
        let numeric = variables.filter { $0.column.kind == .numeric }, grouping = variables.filter { [.binary, .categorical].contains($0.column.kind) }, binary = grouping.filter { $0.column.levels.count == 2 }
        var fields: [FormField] = []
        func pick(_ title: String, _ id: String, _ value: Int?, _ options: [Variable]) {
            if options.isEmpty { return fields.append(.info(id, title, "This sheet has no suitable variables.")) }
            fields.append(.choice(id, title, value.map { "\($0)" } ?? "", (value == nil ? [("", "Choose…")] : []) + options.map { ("\($0.id)", $0.column.name) }))
        }
        func several(_ title: String, _ options: [Variable]) {
            if options.isEmpty { return fields.append(.info("columns", title, "This sheet has no suitable variables.")) }
            fields.append(.init(id: "columns", kind: .numberedChips, title: title, value: columns.map { "\($0)" }.joined(separator: ","), options: options.map { .init(id: "\($0.id)", title: $0.column.name) }))
        }
        func answer(_ c: Int?, _ title: String = "Answer to count") {
            let names = levels(c, variables)
            if let last = names.last { fields.append(.choice("level", title, level.flatMap { names.contains($0) ? $0 : nil } ?? last, names.map { ($0, $0) })) }
        }
        func twoLevels() {
            guard let (first, second) = comparedGroups(variables) else { return }
            let names = levels(group, variables).map { ($0, $0) }
            fields += [.choice("firstGroup", "Compare", first, names), .choice("secondGroup", "with", second, names)]
        }
        func order() {
            let all = orderedGroups(variables)
            if all.count > 1, all.count <= 20 { fields.append(.init(id: "order", kind: .order, title: "Order", options: all.map { .init(id: $0, title: $0) })) }
        }
        func time() {
            fields.append(.choice("time", "Order by", self.time.map { "\($0)" } ?? "", [("", "Order of the sheet")]
                + variables.filter { [.date, .numeric].contains($0.column.kind) && $0.id != variable && $0.id != second }.map { ("\($0.id)", $0.column.name) }))
        }
        switch test.input {
        case .number: pick("Variable", "variable", variable, numeric)
        case .count: pick("Count", "variable", variable, numeric)
        case .category:
            pick("Variable", "variable", variable, grouping)
            if test == .goodnessOfFit {
                let names = levels(variable, variables)
                if names.count > 1, names.count <= 20 {
                    fields.append(.toggle("equalShares", "Equal expected shares", shares.isEmpty))
                    if !shares.isEmpty {
                        fields += names.map { .number("share.\($0)", "Expected share of \($0)", shares[$0], prompt: "1") }
                        fields[fields.count - 1].note = "Percentages, shares or a ratio such as 1 : 2 : 1."
                    }
                }
            } else { answer(variable) }
        case .twoGroups:
            fields.append(.choice("isInTwoColumns", "Data are in", "\(isInTwoColumns)", [("false", "One column, with a column of groups"), ("true", "Two columns, one for each group")]))
            if isInTwoColumns { pick("First sample", "variable", variable, numeric); pick("Second sample", "second", second, numeric) } else {
                pick("Variable", "variable", variable, numeric)
                pick("Groups", "group", group, grouping)
                twoLevels()
            }
        case .groups, .orderedGroups:
            pick("Variable", "variable", variable, numeric)
            pick("Groups", "group", group, grouping)
            if test == .jonckheere { order() }
        case .pairOfNumbers: pick("First measurement", "variable", variable, numeric); pick("Second measurement", "second", second, numeric)
        case .twoNumbers, .controlled:
            pick("First variable", "variable", variable, numeric)
            pick("Second variable", "second", second, numeric)
            if test == .partialCorrelation { several("Held the same", numeric.filter { $0.id != variable && $0.id != second }) }
        case .numbers: several("Variables", numeric)
        case .yesNoColumns: several("Variables", binary); answer(columns.first)
        case .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups:
            pick("Variable", "variable", variable, grouping)
            answer(variable)
            pick("Groups", "group", group, grouping)
            if test == .twoProportions { twoLevels() }
            if test == .proportionTrend { order() }
        case .twoCategories:
            pick("First variable", "variable", variable, test == .fisherExact ? binary : grouping)
            pick("Second variable", "group", group, test == .fisherExact ? binary : grouping)
        case .sameCategories:
            pick(test == .kappa ? "First rater" : "First answer", "variable", variable, grouping)
            pick(test == .kappa ? "Second rater" : "Second answer", "second", second, grouping)
        case .stratified: pick("First variable", "variable", variable, binary); pick("Second variable", "group", group, binary); pick("Strata", "factor", factor, grouping)
        case .factors: pick("Variable", "variable", variable, numeric); pick("First factor", "group", group, grouping); pick("Second factor", "factor", factor, grouping)
        case .numbersAgainst:
            several("Variables", numeric)
            fields += columns.filter(variables.indices.contains).map { .number("reference.\($0)", "Mean of \(variables[$0].column.name)", references[$0], prompt: "0") }
        case .numbersTwoGroups, .numbersGroups:
            several("Variables", numeric)
            pick("Groups", "group", group, grouping)
            if test == .hotellingTwo { twoLevels() }
        case .survival:
            pick("Time", "variable", variable, numeric)
            pick("Event column", "second", second, grouping)
            answer(second, "The event happened if")
            pick("Groups", "group", group, grouping)
        case .series: pick("Variable", "variable", variable, numeric); time()
        case .twoSeries:
            pick(test == .granger ? "Predictor" : "First series", "variable", variable, numeric)
            pick(test == .granger ? "Predicted" : "Second series", "second", second, numeric)
            time()
        }
        return fields
    }

    fileprivate var settingFields: [FormField] {
        var fields: [FormField] = []
        if let title = test.referenceTitle { fields.append(.number("reference", text(title), reference, prompt: test == .runs ? "Median" : defaultReference.formatted())) }
        if test == .oneSampleZ || test == .twoSampleZ { fields.append(.number("knownDeviation", test == .oneSampleZ ? "Known standard deviation" : "Known std. dev., first", knownDeviation, prompt: "Required")) }
        if test == .twoSampleZ { fields.append(.number("secondDeviation", "Known std. dev., second", secondDeviation, prompt: "Required")) }
        if test.isEquivalence { fields.append(.number("margin", "Margin (±)", margin, prompt: "Required")) }
        if test.hasTrendChoice { fields.append(.choice("hasTrend", "Steady around", "\(hasTrend)", [("false", "A level"), ("true", "A straight trend")])) }
        if let usual = test.usualLags { fields.append(.stepper("lags", "Lags: \(lags ?? usual)", lags ?? usual, 1...100)) } else if test.hasLags {
            fields.append(.toggle("automaticLags", "Automatic lags", lags == nil))
            if let lags { fields.append(.stepper("lags", "Lags: \(lags)", lags, 0...100)) }
        }
        if test.hasDirection { fields.append(.choice("alternative", "Alternative", caseName(alternative), Alternative.allCases.map { (caseName($0), text($0.title)) })) }
        if !test.isEquivalence { fields.append(.choice("confidence", "Confidence level", "\(confidence)", [0.9, 0.95, 0.99].map { ("\($0)", $0.formatted(.percent)) })) }
        return fields
    }

    /// The two groups that are compared: the chosen ones, or the first two.
    private func comparedGroups(_ variables: [Variable]) -> (String, String)? {
        let names = levels(group, variables)
        guard names.count > 1, let first = firstGroup.flatMap({ names.contains($0) ? $0 : nil }) ?? names.first(where: { $0 != secondGroup }),
              let second = secondGroup.flatMap({ names.contains($0) && $0 != first ? $0 : nil }) ?? names.first(where: { $0 != first }) else { return nil }
        return (first, second)
    }

    private func orderedGroups(_ variables: [Variable]) -> [String] {
        let names = levels(group, variables), current = (order ?? []).filter(names.contains)
        return current + names.filter { !current.contains($0) }
    }

    mutating func set(_ field: String, _ value: String, _ variables: [Variable]) {
        let parts = field.split(separator: ".", maxSplits: 1).map(String.init)
        switch parts[0] {
        case "variable": variable = Int(value)
        case "second": second = Int(value)
        case "group": group = Int(value)
        case "factor": factor = Int(value)
        case "time": time = Int(value)
        case "columns": columns = value.split(separator: ",").compactMap { Int($0) }
        case "isInTwoColumns": isInTwoColumns = value == "true"
        case "level": level = value
        case "firstGroup", "secondGroup":
            guard let (first, second) = comparedGroups(variables) else { return }
            // Choosing the other group swaps the two.
            if parts[0] == "firstGroup" { (firstGroup, secondGroup) = (value, value == second ? first : second) } else { (firstGroup, secondGroup) = (value == first ? second : first, value) }
        case "order":
            // The place of a group and how far it moves, such as 2,-1.
            let move = value.split(separator: ",").compactMap { Int($0) }
            var all = orderedGroups(variables)
            guard move.count == 2, all.indices.contains(move[0]), all.indices.contains(move[0] + move[1]) else { return }
            all.swapAt(move[0], move[0] + move[1])
            order = all
        case "equalShares": shares = value == "true" ? [:] : Dictionary(uniqueKeysWithValues: levels(variable, variables).map { ($0, 1) })
        case "share" where parts.count == 2: shares[parts[1]] = Double(value) ?? 0
        case "reference":
            if parts.count == 2, let c = Int(parts[1]) { references[c] = Double(value) } else { reference = Double(value) }
        case "knownDeviation": knownDeviation = Double(value)
        case "secondDeviation": secondDeviation = Double(value)
        case "margin": margin = Double(value)
        case "hasTrend": hasTrend = value == "true"
        case "lags": lags = Int(value)
        case "automaticLags": lags = value == "true" ? nil : 1
        case "alternative": alternative = named(value, Alternative.self) ?? alternative
        case "confidence": confidence = Double(value) ?? confidence
        default: break
        }
    }
}

/// The result of a test in words and tables.
struct TestReportView: Encodable {
    let title: String, conclusion: String, citation: String, isClear: Bool, notes: [String], tables: [TableView]

    init(_ report: TestReport) {
        (title, conclusion, citation) = (report.title, report.conclusion, report.citation)
        isClear = (report.result.p ?? 1) < 1 - report.choice.confidence
        notes = report.result.notes.map { text($0.text) }
        // The first table repeats what the words say.
        tables = report.tables.dropFirst().map(TableView.init)
    }
}
#endif
