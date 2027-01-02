import OASData
import OASModels
import SwiftUI

struct TestScreen: View {
    @Bindable var model: AppModel
    @Binding var help: HelpState
    @Environment(\.openWindow) private var openWindow
    @State private var outcome: Result<TestReport, TestFailure>?
    @State private var family = HypothesisTest.Family.oneSample

    struct TestFailure: Error { let message: String }
    private struct Request: Equatable {
        let choice: TestChoice
        let kinds: [ColumnKind]
        let file: String
    }

    var body: some View {
        if let file = model.file {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TestChooser(family: $family, isOpen: $model.isChoosingTest, test: model.test.test) { test in
                        model.test.use(test, file.variables)
                    }
                    TestSetup(choice: $model.test, variables: file.variables) {
                        help.show(.test(model.test.test))
                        openWindow(id: HelpWindow.id)
                    } open: { other in
                        family = other.family
                        model.test.use(other, file.variables)
                    }
                    switch outcome {
                    case .success(let report): TestResultView(report: report)
                    case .failure(let problem):
                        Card(title: "Result", symbol: "info", tint: .gray) { Label(problem.message, systemImage: "info.circle").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                    case nil: ProgressView().frame(maxWidth: .infinity)
                    }
                }
                .largeText()
                .frame(maxWidth: 1000)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Hypothesis Tests")
            .toolbar {
                if case .success(let report) = outcome {
                    ToolbarItem { ReportMenu(name: report.title, isExample: file.isExample) { ReportDocument(report) } tables: { report.tables } }
                }
            }
            .onAppear {
                family = model.test.test.family
                model.test.makeSuitable(file.variables)
            }
            .onChange(of: model.test.test) { family = model.test.test.family }
            .task(id: Request(choice: model.test, kinds: file.variables.map(\.column.kind), file: file.name)) {
                if outcome != nil { try? await Task.sleep(for: .milliseconds(150)) }
                guard !Task.isCancelled else { return }
                let choice = model.test, columns = file.variables.map(\.column), names = choice.usedColumns.filter(columns.indices.contains).map { columns[$0].name }
                let new = await Task.detached(priority: .userInitiated) { () -> Result<TestReport, TestFailure> in
                    do { return .success(TestReport(choice: choice, result: try choice.run(columns), variables: names)) } catch { return .failure(TestFailure(message: error.localizedDescription)) }
                }.value
                if !Task.isCancelled { outcome = new }
            }
        } else {
            NoData(model: model).navigationTitle("Hypothesis Tests")
        }
    }
}

/// Says whether a test is parametric: filled if it is, and outlined if not.
struct KindBadge: View {
    let test: HypothesisTest

    var body: some View {
        if let title = test.kindTitle {
            let isFilled = test.isParametric == true
            Text(title).font(.system(size: 11.5, weight: .medium)).foregroundStyle(isFilled ? .primary : .secondary).padding(.horizontal, 7).padding(.vertical, 3)
                .background(.primary.opacity(isFilled ? 0.1 : 0), in: .capsule)
                .overlay { if !isFilled { Capsule().strokeBorder(.secondary.opacity(0.6)) } }
                .fixedSize()
        }
    }
}

private struct TestChooser: View {
    @Binding var family: HypothesisTest.Family
    @Binding var isOpen: Bool
    let test: HypothesisTest
    let choose: (HypothesisTest) -> Void

    var body: some View {
        if isOpen { chooser } else {
            Card(title: "Test", symbol: "checkmark.seal", tint: test.family.color) {
                HStack(spacing: 10) {
                    Text(test.info.title).fontWeight(.semibold)
                    Text(test.family.title).foregroundStyle(.secondary)
                    Spacer()
                    Button("Change") {
                        family = test.family
                        withAnimation(.snappy) { isOpen = true }
                    }
                }
            }
        }
    }

    private var chooser: some View {
        Card(title: "Choose a test", symbol: "checkmark.seal", tint: family.color) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], spacing: 10) {
                ForEach(HypothesisTest.Family.allCases, id: \.self) { tab($0) }
            }
            ForEach(family.topics, id: \.topic) { topic, tests in
                VStack(alignment: .leading, spacing: 10) {
                    Text(topic.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(family.color).brightness(-0.12).accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 330), spacing: 10)], spacing: 10) {
                        ForEach(tests) { row($0) }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.opacity(0.75), in: .rect(cornerRadius: 13))
                .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(family.color.opacity(0.28)) }
            }
        }
    }

    private func tab(_ f: HypothesisTest.Family) -> some View {
        let isShown = f == family
        return Button { family = f } label: {
            Label { Text(f.title).lineLimit(1).minimumScaleFactor(0.85) } icon: { Image(systemName: f.symbol).foregroundStyle(isShown ? .white : f.color) }
                .fontWeight(.semibold).foregroundStyle(isShown ? .white : .primary)
                .padding(.horizontal, 13).frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                .background(isShown ? AnyShapeStyle(f.color.gradient) : AnyShapeStyle(f.color.opacity(0.13)), in: .rect(cornerRadius: 11))
                .overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(f.color.opacity(0.45)) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    private func row(_ t: HypothesisTest) -> some View {
        let isChosen = t == test
        return Button {
            choose(t)
            withAnimation(.snappy) { isOpen = false }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: isChosen ? "largecircle.fill.circle" : "circle").foregroundStyle(isChosen ? AnyShapeStyle(family.color) : AnyShapeStyle(.tertiary))
                Text(t.info.title).fontWeight(isChosen ? .semibold : .regular).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                KindBadge(test: t)
            }
            .padding(.horizontal, 11).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(family.color.opacity(isChosen ? 0.17 : 0.045), in: .rect(cornerRadius: 10))
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(family.color.opacity(isChosen ? 0.9 : 0.2), lineWidth: isChosen ? 1.5 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(Text(t.info.use))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private struct TestSetup: View {
    @Binding var choice: TestChoice
    let variables: [Variable]
    let showHelp: () -> Void
    let open: (HypothesisTest) -> Void

    private var numeric: [Variable] { variables.filter { $0.column.kind == .numeric } }
    private var grouping: [Variable] { variables.filter { [.binary, .categorical].contains($0.column.kind) } }
    private var binary: [Variable] { grouping.filter { $0.column.levels.count == 2 } }

    var body: some View {
        let test = choice.test, info = test.info
        Card(title: "\(Text(info.title))", symbol: "slider.horizontal.3", tint: .indigo) {
            Text(info.use).fixedSize(horizontal: false, vertical: true)
            Text("**Null hypothesis:** \(Text(info.null))").fixedSize(horizontal: false, vertical: true)
            Text("**It assumes:** \(Text(info.assumes))").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                KindBadge(test: test)
                if !test.counterparts.isEmpty {
                    Text(test.isParametric == true ? "Nonparametric alternative:" : "Parametric alternative:").foregroundStyle(.secondary)
                    ForEach(test.counterparts) { other in Button { open(other) } label: { Text(other.info.title) }.buttonStyle(.link) }
                }
                Spacer()
                Button("Guide", systemImage: "questionmark.circle", action: showHelp).buttonStyle(.borderless)
            }
            Divider()
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 10) {
                inputs
                settings
            }
        }
    }

    // MARK: Variables

    @ViewBuilder private var inputs: some View {
        switch choice.test.input {
        case .number: picker("Variable", $choice.variable, numeric)
        case .count: picker("Count", $choice.variable, numeric)
        case .category:
            picker("Variable", $choice.variable, grouping)
            if choice.test == .goodnessOfFit { shares } else { answer(choice.variable) }
        case .twoGroups:
            GridRow {
                Text("Data are in")
                Picker("Data are in", selection: $choice.isInTwoColumns) {
                    Text("One column, with a column of groups").tag(false)
                    Text("Two columns, one for each group").tag(true)
                }
                .labelsHidden().fixedSize()
            }
            if choice.isInTwoColumns {
                picker("First sample", $choice.variable, numeric)
                picker("Second sample", $choice.second, numeric)
            } else {
                picker("Variable", $choice.variable, numeric)
                picker("Groups", $choice.group, grouping)
                twoLevels
            }
        case .groups, .orderedGroups:
            picker("Variable", $choice.variable, numeric)
            picker("Groups", $choice.group, grouping)
            if choice.test == .jonckheere { order }
        case .pairOfNumbers:
            picker("First measurement", $choice.variable, numeric)
            picker("Second measurement", $choice.second, numeric)
        case .twoNumbers, .controlled:
            picker("First variable", $choice.variable, numeric)
            picker("Second variable", $choice.second, numeric)
            if choice.test == .partialCorrelation { several("Held the same", numeric.filter { $0.id != choice.variable && $0.id != choice.second }) }
        case .numbers: several("Variables", numeric)
        case .yesNoColumns:
            several("Variables", binary)
            answer(choice.columns.first)
        case .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups:
            picker("Variable", $choice.variable, grouping)
            answer(choice.variable)
            picker("Groups", $choice.group, grouping)
            if choice.test == .twoProportions { twoLevels }
            if choice.test == .proportionTrend { order }
        case .twoCategories:
            picker("First variable", $choice.variable, choice.test == .fisherExact ? binary : grouping)
            picker("Second variable", $choice.group, choice.test == .fisherExact ? binary : grouping)
        case .sameCategories:
            picker(choice.test == .kappa ? "First rater" : "First answer", $choice.variable, grouping)
            picker(choice.test == .kappa ? "Second rater" : "Second answer", $choice.second, grouping)
        case .stratified:
            picker("First variable", $choice.variable, binary)
            picker("Second variable", $choice.group, binary)
            picker("Strata", $choice.factor, grouping)
        case .factors:
            picker("Variable", $choice.variable, numeric)
            picker("First factor", $choice.group, grouping)
            picker("Second factor", $choice.factor, grouping)
        case .numbersAgainst:
            several("Variables", numeric)
            ForEach(choice.columns, id: \.self) { c in
                GridRow {
                    Text("Mean of \(variables[c].column.name)")
                    ReferenceField(value: Binding { choice.references[c] } set: { choice.references[c] = $0 }, prompt: "0")
                }
            }
        case .numbersTwoGroups, .numbersGroups:
            several("Variables", numeric)
            picker("Groups", $choice.group, grouping)
            if choice.test == .hotellingTwo { twoLevels }
        case .survival:
            picker("Time", $choice.variable, numeric)
            picker("Event column", $choice.second, grouping)
            answer(choice.second, title: "The event happened if")
            picker("Groups", $choice.group, grouping)
        case .series:
            picker("Variable", $choice.variable, numeric)
            time
        case .twoSeries:
            picker(choice.test == .granger ? "Predictor" : "First series", $choice.variable, numeric)
            picker(choice.test == .granger ? "Predicted" : "Second series", $choice.second, numeric)
            time
        }
    }

    private var time: some View {
        GridRow {
            Text("Order by")
            Picker("Order by", selection: $choice.time) {
                Text("Order of the sheet").tag(Int?.none)
                ForEach(variables.filter { [.date, .numeric].contains($0.column.kind) && $0.id != choice.variable && $0.id != choice.second }) { Text(verbatim: $0.column.name).tag(Int?.some($0.id)) }
            }
            .labelsHidden().fixedSize()
        }
    }

    private func picker(_ title: LocalizedStringKey, _ selection: Binding<Int?>, _ options: [Variable]) -> some View {
        GridRow {
            Text(title)
            if options.isEmpty { Text("This sheet has no suitable variables.").foregroundStyle(.secondary) } else {
                Picker(title, selection: selection) {
                    if selection.wrappedValue == nil { Text("Choose…").tag(Int?.none) }
                    ForEach(options) { Text(verbatim: $0.column.name).tag(Int?.some($0.id)) }
                }
                .labelsHidden().fixedSize()
            }
        }
    }

    private func several(_ title: LocalizedStringKey, _ options: [Variable]) -> some View {
        GridRow {
            Text(title)
            FlowRow(spacing: 8) {
                ForEach(options) { v in
                    let place = choice.columns.firstIndex(of: v.id)
                    Button {
                        if let place { choice.columns.remove(at: place) } else { choice.columns.append(v.id) }
                    } label: {
                        HStack(spacing: 5) {
                            // The order matters for a trend, and shows in every result.
                            if let place { Text("\(place + 1)").font(.system(size: 13, weight: .bold)).foregroundStyle(.tint) }
                            Text(verbatim: v.column.name)
                        }
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(place != nil ? AnyShapeStyle(.tint.opacity(0.18)) : AnyShapeStyle(.quaternary.opacity(0.6)), in: .capsule)
                        .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(place != nil ? .isSelected : [])
                }
            }
        }
    }

    private func levels(_ c: Int?) -> [String] { c.flatMap { variables.indices.contains($0) ? variables[$0].column.levels : nil } ?? [] }

    @ViewBuilder private func answer(_ c: Int?, title: LocalizedStringKey = "Answer to count") -> some View {
        let names = levels(c)
        if !names.isEmpty {
            GridRow {
                Text(title)
                Picker(title, selection: Binding { choice.level.flatMap { names.contains($0) ? $0 : nil } ?? names.last! } set: { choice.level = $0 }) { ForEach(names, id: \.self) { Text(verbatim: $0) } }
                    .labelsHidden().fixedSize()
            }
        }
    }

    @ViewBuilder private var twoLevels: some View {
        let names = levels(choice.group)
        if names.count > 1 {
            let first = choice.firstGroup.flatMap { names.contains($0) ? $0 : nil } ?? names.first { $0 != choice.secondGroup }!
            let second = choice.secondGroup.flatMap { names.contains($0) && $0 != first ? $0 : nil } ?? names.first { $0 != first }!
            GridRow {
                Text("Compare")
                HStack {
                    Picker("First group", selection: Binding { first } set: { (choice.firstGroup, choice.secondGroup) = ($0, $0 == second ? first : second) }) { ForEach(names, id: \.self) { Text(verbatim: $0) } }.labelsHidden().fixedSize()
                    Text("with")
                    Picker("Second group", selection: Binding { second } set: { (choice.firstGroup, choice.secondGroup) = ($0 == first ? second : first, $0) }) { ForEach(names, id: \.self) { Text(verbatim: $0) } }.labelsHidden().fixedSize()
                }
            }
        }
    }

    @ViewBuilder private var order: some View {
        let names = levels(choice.group), current = (choice.order ?? []).filter(names.contains), all = current + names.filter { !current.contains($0) }
        if names.count > 1, names.count <= 20 {
            GridRow {
                Text("Order")
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(all.enumerated()), id: \.element) { i, name in
                        HStack(spacing: 6) {
                            Text("\(i + 1).").monospacedDigit().foregroundStyle(.secondary)
                            Text(verbatim: name)
                            Button("Move Up", systemImage: "chevron.up") { move(all, i, -1) }.disabled(i == 0)
                            Button("Move Down", systemImage: "chevron.down") { move(all, i, 1) }.disabled(i == all.count - 1)
                        }
                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
            }
        }
    }
    private func move(_ all: [String], _ i: Int, _ by: Int) {
        var new = all
        new.swapAt(i, i + by)
        choice.order = new
    }

    @ViewBuilder private var shares: some View {
        let names = levels(choice.variable)
        if names.count > 1, names.count <= 20 {
            GridRow {
                Text("Expected shares")
                Toggle("Equal", isOn: Binding { choice.shares.isEmpty } set: { choice.shares = $0 ? [:] : Dictionary(uniqueKeysWithValues: names.map { ($0, 1) }) })
            }
            if !choice.shares.isEmpty {
                ForEach(names, id: \.self) { name in
                    GridRow {
                        Text(verbatim: name).padding(.leading, 12)
                        ReferenceField(value: Binding { choice.shares[name] } set: { choice.shares[name] = $0 ?? 0 }, prompt: "1")
                    }
                }
                GridRow { Color.clear.frame(width: 1, height: 1); Text("Percentages, shares or a ratio such as 1 : 2 : 1.").font(.system(size: 13.5)).foregroundStyle(.secondary) }
            }
        }
    }

    // MARK: Settings

    @ViewBuilder private var settings: some View {
        let test = choice.test
        if let title = test.referenceTitle {
            GridRow { Text(title); ReferenceField(value: $choice.reference, prompt: test == .runs ? "Median" : "\(choice.defaultReference.formatted())") }
        }
        if test == .oneSampleZ || test == .twoSampleZ {
            GridRow { Text(test == .oneSampleZ ? "Known standard deviation" : "Known std. dev., first"); ReferenceField(value: $choice.knownDeviation, prompt: "Required") }
        }
        if test == .twoSampleZ { GridRow { Text("Known std. dev., second"); ReferenceField(value: $choice.secondDeviation, prompt: "Required") } }
        if test.isEquivalence { GridRow { Text("Margin (±)"); ReferenceField(value: $choice.margin, prompt: "Required") } }
        if test.hasTrendChoice {
            GridRow {
                Text("Steady around")
                Picker("Steady around", selection: $choice.hasTrend) {
                    Text("A level").tag(false)
                    Text("A straight trend").tag(true)
                }
                .labelsHidden().fixedSize()
            }
        }
        if let usual = test.usualLags {
            GridRow { Text("Lags"); Stepper("\(choice.lags ?? usual)", value: Binding { choice.lags ?? usual } set: { choice.lags = $0 }, in: 1...100).fixedSize() }
        } else if test.hasLags {
            GridRow {
                Text("Lags")
                HStack {
                    Toggle("Automatic", isOn: Binding { choice.lags == nil } set: { choice.lags = $0 ? nil : 1 })
                    if let lags = choice.lags { Stepper("\(lags)", value: Binding { lags } set: { choice.lags = $0 }, in: 0...100).fixedSize() }
                }
            }
        }
        if test.hasDirection {
            GridRow {
                Text("Alternative")
                Picker("Alternative", selection: $choice.alternative) { ForEach(Alternative.allCases, id: \.self) { Text($0.title) } }.labelsHidden().fixedSize()
            }
        }
        if !test.isEquivalence {
            GridRow {
                Text("Confidence level")
                Picker("Confidence level", selection: $choice.confidence) { ForEach([0.9, 0.95, 0.99], id: \.self) { Text($0, format: .percent) } }.labelsHidden().fixedSize()
            }
        }
    }
}

private struct ReferenceField: View {
    @Binding var value: Double?
    let prompt: LocalizedStringKey

    var body: some View {
        TextField("Value", value: $value, format: .number.grouping(.never), prompt: Text(prompt)).labelsHidden().textFieldStyle(.roundedBorder).frame(width: 150)
    }
}

/// The answer in words, and every table of the test.
struct TestResultView: View {
    let report: TestReport
    @State private var isCopied = false

    var body: some View {
        let result = report.result, isClear = (result.p ?? 1) < 1 - report.choice.confidence
        Card(title: "In plain words", symbol: "text.quote", tint: isClear ? .orange : .gray) {
            Label { Text(verbatim: report.conclusion).fixedSize(horizontal: false, vertical: true) } icon: {
                Image(systemName: isClear ? "exclamationmark.circle.fill" : "circle.dashed").foregroundStyle(isClear ? .orange : .secondary)
            }
            HStack {
                Text(verbatim: report.citation).monospacedDigit().foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Button(isCopied ? "Copied" : "Copy Summary", systemImage: isCopied ? "checkmark" : "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("\(report.title). \(report.conclusion) \(report.citation)", forType: .string)
                    isCopied = true
                }
                .buttonStyle(.borderless)
                .task(id: isCopied) { if isCopied { try? await Task.sleep(for: .seconds(1.5)); isCopied = false } }
            }
            ForEach(result.notes.indices, id: \.self) { Text(result.notes[$0].text).font(.system(size: 13.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
        .textSelection(.enabled)
        // The first table repeats what the card above says.
        ForEach(report.tables.dropFirst().map(ShownTable.init)) { shown in
            Card(title: "\(shown.table.title)", symbol: "tablecells", tint: .cyan) {
                ViewThatFits(in: .horizontal) {
                    ExportTableView(table: shown.table)
                    ScrollView(.horizontal) { ExportTableView(table: shown.table) }
                }
            }
        }
    }

    private struct ShownTable: Identifiable {
        let table: ExportTable
        var id: String { table.title }
    }
}

/// A table with numbers rounded for reading.
struct ExportTableView: View {
    let table: ExportTable

    var body: some View {
        let shown = table.shown
        NumberTable(name: "\(shown.headers.first ?? "")", headers: shown.headers.dropFirst().map { "\($0)" },
                    rows: shown.rows.enumerated().map { .init(id: $0, name: $1[0], values: Array($1.dropFirst())) })
    }
}
