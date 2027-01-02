import Charts
import OASCore
import OASData
import OASModels
import SwiftUI

/// The choices for a difference-in-differences on the Model screen. Shown only if every selected model can have it.
struct BeforeAfterCard: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    private var choice: BeforeAfterChoice { draft.chosenComparison ?? BeforeAfterChoice() }

    var body: some View {
        if draft.offersBeforeAfter {
            Card(title: "Before and after with a comparison group (optional)") {
                note("For an intervention that only some places, people or other units got. It compares how much they changed with how much the others changed over the same time. This is called a difference-in-differences.")
                if draft.effects != .none {
                    note("Not available together with random effects.")
                } else {
                    Toggle("Estimate the effect of an intervention", isOn: Binding { draft.chosenComparison != nil } set: { draft.setComparison($0 ? BeforeAfterChoice() : nil) })
                    if draft.chosenComparison != nil { choices }
                }
            }
        }
    }

    @ViewBuilder private var choices: some View {
        RolePicker(title: "Which units get it", none: "Choose…", variables: free { $0.column.kind == .binary }, selection: choice.group) { v in
            // Suggest the value only where the coding makes it obvious.
            change { ($0.group, $0.treated) = (v?.id, v?.column.levels.first { ["1", "yes", "true"].contains($0.lowercased()) }) }
        }
        if let id = choice.group {
            Picker("Gets it when the value is", selection: Binding { choice.treated } set: { value in change { $0.treated = value } }) {
                ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
        }
        note("It has two values, and every row of a unit has the same one, also in the rows from before the start.")
        RolePicker(title: "Time", none: "Choose…", variables: free(BeforeAfterChoice.canBeTime), selection: choice.time) { v in
            change { ($0.time, $0.start, $0.after) = (v?.id, nil, v?.column.kind != .binary ? nil : v?.column.levels.first { ["after", "1", "yes", "true"].contains($0.lowercased()) }) }
        }
        if let id = choice.time {
            if variables[id].column.kind == .binary {
                Picker("After the start when the value is", selection: Binding { choice.after } set: { value in change { $0.after = value } }) {
                    ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            } else {
                StartPicker(column: variables[id].column, start: Binding { choice.start } set: { value in change { $0.start = value } })
            }
        }
        RolePicker(title: "Unit", none: "None: every row is another unit", variables: free(ModelDraft.canBeCluster), selection: choice.unit) { v in change { $0.unit = v?.id } }
        note("The place, person or other unit that is seen again and again. The standard errors then allow for its rows being alike. You can change that under Related rows.")
        Toggle("A level for every period, instead of one before and one after", isOn: Binding { choice.hasPeriodLevels } set: { value in change { $0.hasPeriodLevels = value } })
        if draft.offersUnitLevels {
            Toggle("A level for every unit, instead of one for each group", isOn: Binding { choice.hasUnitLevels } set: { value in change { $0.hasUnitLevels = value } })
                .disabled(choice.unit == nil && !choice.hasUnitLevels)
        }
        note("Add explanatory variables only if the intervention itself cannot have changed them.")
    }

    /// Suitable variables without another role.
    private func free(_ isSuitable: (Variable) -> Bool) -> [Variable] {
        variables.filter { isSuitable($0) && $0.id != draft.outcome && $0.id != draft.exposure }
    }

    /// A variable can have only one of the three roles, so a new role ends the old one.
    private func change(_ edit: (inout BeforeAfterChoice) -> Void) {
        var new = choice
        let old = new
        edit(&new)
        for id in [new.group != old.group ? new.group : nil, new.time != old.time ? new.time : nil, new.unit != old.unit ? new.unit : nil].compactMap({ $0 }) {
            if new.group == id, old.group == id { (new.group, new.treated) = (nil, nil) }
            if new.time == id, old.time == id { (new.time, new.start, new.after) = (nil, nil, nil) }
            if new.unit == id, old.unit == id { new.unit = nil }
        }
        draft.setComparison(new)
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

/// The first time with the intervention, from the times in the data.
struct StartPicker: View {
    let column: DataColumn
    @Binding var start: Double?
    @State private var starts: [(label: String, place: Double)] = []

    private struct Source: Equatable { let id: DataColumn.ID, kind: ColumnKind }

    var body: some View {
        Picker("First time with it", selection: $start) {
            Text("Choose…").tag(Double?.none)
            ForEach(starts, id: \.place) { Text($0.label).tag(Optional($0.place)) }
        }
        .fixedSize()
        .task(id: Source(id: column.id, kind: column.kind)) { starts = BeforeAfterForm.starts(column) }
    }
}

/// What a difference-in-differences says, above the ordinary results.
struct BeforeAfterResultCards: View {
    let fit: FittedModel
    let result: BeforeAfterResult

    var body: some View {
        Card(title: "Effect of the intervention") {
            Text(result.effectLine(fit)).font(.title3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            NumberTable(name: "Effect", headers: ["Estimate", "Std. error", fit.inferenceDF != nil ? "t" : "z", "p-value", "95% low", "95% high"],
                        rows: result.effects(fit).enumerated().map { k, row in
                            .init(id: k, name: row.name, values: [Format.number(row.effect.value), Format.number(row.effect.standardError), Format.statistic(row.effect.statistic), Format.p(row.effect.pValue),
                                                                  Format.number(row.effect.lower), Format.number(row.effect.upper)], isSignificant: row.effect.pValue < 0.05)
                        })
            if result.ratio != nil { note("An effect ratio of 0.80 means 20% fewer than expected. For crashes it is known as the crash modification factor (CMF).") }
            note(result.assumption)
            ForEach(result.checks(fit), id: \.self) { note($0) }
            ForEach(result.warnings, id: \.self) { text in
                Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange) }.font(.note)
            }
        }
        if result.periods.count > 1 {
            PlotCard(title: "Both groups over time", fileName: String(localized: "Before and after"), plot: BeforeAfterPlot(result: result, outcome: result.outcomeTitle(fit))) {
                PlotNote("Averages of the data. The dashed line is what the model expects for the group with the intervention if it had not had it. The effect is the distance between the two lines after the start.")
            }
        }
        Card(title: "Averages before and after") {
            NumberTable(name: "Group", headers: ["Before", "After", "Change"], rows: [true, false].enumerated().map { k, treated in
                let own = result.cells.filter { $0.isTreated == treated }, before = own.first { !$0.isAfter }!, after = own.first(where: \.isAfter)!
                let units = treated ? result.treatedUnits : result.otherUnits, rows = before.rows + after.rows
                return .init(id: k, name: treated ? result.treatedName : result.untreatedName, detail: units.map { String(localized: "\($0) units, \(rows) rows") } ?? String(localized: "\(rows) rows"),
                             values: [Format.number(before.mean), Format.number(after.mean), Format.number(after.mean - before.mean)])
            })
            note("\(result.outcomeTitle(fit)), straight from the data. \(result.expectedLine(fit))")
        }
    }

    private func note(_ text: String) -> some View { Text(text).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
}

/// The averages of both groups at each time, and what the group with the intervention was expected to have without it.
struct BeforeAfterPlot: View {
    let result: BeforeAfterResult
    let outcome: String

    private struct Point: Identifiable { let id: Int, y: Double }

    private func points(_ value: (BeforeAfterResult.Period) -> Double?) -> [Point] { result.periods.compactMap { p in value(p).map { Point(id: p.id, y: $0) } } }

    var body: some View {
        let periods = result.periods, step = max(1, Int((Double(periods.count) / 7).rounded(.up)))
        let names = [result.treatedName, result.untreatedName, String(localized: "Expected without it")]
        Chart {
            if let first = periods.first(where: \.isAfter) {
                RuleMark(x: .value("Time", Double(first.id) - 0.5)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            line(points(\.others), names[1], [])
            line(points(\.expected), names[2], [5, 3])
            line(points(\.treated), names[0], [])
        }
        .chartForegroundStyleScale(domain: names, range: [Color.blue, .secondary, .orange])
        .chartXScale(domain: -0.5...(Double(periods.count) - 0.5))
        .chartYScale(domain: .automatic(includesZero: false))
        .plotAxes(x: "\(String(localized: "Time"))", y: "\(outcome)", height: 300, ticks: .places(stride(from: 0, to: periods.count, by: step).map { .init(value: Double($0), name: periods[$0].label) }))
    }

    private func line(_ points: [Point], _ name: String, _ dash: [CGFloat]) -> some ChartContent {
        ForEach(points) { p in
            LineMark(x: .value("Time", Double(p.id)), y: .value("Value", p.y), series: .value("Line", name)).foregroundStyle(by: .value("Line", name)).lineStyle(StrokeStyle(lineWidth: 2, dash: dash))
            PointMark(x: .value("Time", Double(p.id)), y: .value("Value", p.y)).foregroundStyle(by: .value("Line", name)).symbolSize(22)
        }
    }
}
