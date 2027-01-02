import OASData
import SwiftUI

struct StatisticsScreen: View {
    let model: AppModel

    var body: some View {
        if let file = model.file {
            let numeric = file.variables.filter { $0.column.kind == .numeric && $0.statistics != nil }
            let grouped = file.variables.filter { [.binary, .categorical].contains($0.column.kind) }
            let dates = file.variables.filter { $0.column.kind == .date }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if !numeric.isEmpty { NumericTable(variables: numeric) }
                    ForEach(grouped) { FrequencyTable(variable: $0) }
                    if !dates.isEmpty { DateTable(variables: dates) }
                }
                .largeText()
                .frame(maxWidth: 1000)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Descriptive Statistics")
        } else {
            NoData(model: model).navigationTitle("Descriptive Statistics")
        }
    }
}

struct NumericTable: View {
    let variables: [Variable]

    var body: some View {
        Card(title: "Numeric variables") {
            NumberTable(
                headers: ["Mean", "Std. dev.", "Min", "25%", "Median", "75%", "Max", "Skewness"],
                rows: variables.compactMap { variable in
                    variable.statistics.map { s in
                        .init(id: variable.id, name: variable.column.name, detail: variable.countText,
                              values: [Format.number(s.mean), s.standardDeviation.map(Format.number) ?? "–",
                                       Format.value(s.minimum), Format.value(s.lowerQuartile), Format.value(s.median),
                                       Format.value(s.upperQuartile), Format.value(s.maximum),
                                       s.skewness.map(Format.statistic) ?? "–"])
                    }
                })
        }
    }
}

struct FrequencyTable: View {
    static let limit = 20
    let variable: Variable

    var body: some View {
        let levels = variable.column.levels, counts = variable.levelCounts
        let total = Double(max(1, counts.reduce(0, +)))
        // With very many categories, only the most common are worth a row.
        let shown = levels.count <= Self.limit
            ? Array(levels.indices)
            : Array(levels.indices.sorted { (counts[$0], $1) > (counts[$1], $0) }.prefix(Self.limit))
        Card(title: "\(variable.column.name)") {
            Text(variable.countText).font(.note).foregroundStyle(.secondary)
            Grid(alignment: .trailing, horizontalSpacing: 22, verticalSpacing: 0) {
                GridRow {
                    Text("Category").gridColumnAlignment(.leading)
                    Text("Share of rows with a value").gridColumnAlignment(.leading)
                    Text("Rows")
                    Text("Percent")
                }
                .font(.note.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.bottom, 8)
                ForEach(shown, id: \.self) { i in
                    let share = Double(counts[i]) / total
                    Divider().gridCellUnsizedAxes(.horizontal)
                    GridRow {
                        Text(levels[i]).lineLimit(2)
                        ShareBar(share: share, color: variable.column.kind.color)
                        Text(counts[i], format: .number).fixedSize()
                        Text(Format.percent(share)).fixedSize()
                    }
                    .monospacedDigit()
                    .padding(.vertical, 7)
                }
            }
            .textSelection(.enabled)
            .preference(key: CopyableTables.self, value: [TableText(
                headers: [variable.column.name, String(localized: "Rows"), String(localized: "Percent")],
                rows: shown.map { [levels[$0], counts[$0].formatted(), Format.percent(Double(counts[$0]) / total)] })])
            if shown.count < levels.count {
                Text("The \(shown.count) most common of \(levels.count.formatted()) categories.")
                    .font(.note).foregroundStyle(.secondary)
            }
        }
    }
}

struct ShareBar: View {
    let share: Double
    let color: Color

    var body: some View {
        GeometryReader { area in
            Capsule().fill(color.gradient).frame(width: max(3, area.size.width * share))
        }
        .frame(height: 8)
        .frame(maxWidth: .infinity)
        .background(.quaternary.opacity(0.5), in: .capsule)
        .accessibilityHidden(true)
    }
}

struct DateTable: View {
    let variables: [Variable]

    var body: some View {
        Card(title: "Dates") {
            NumberTable(headers: ["Range"], rows: variables.map {
                .init(id: $0.id, name: $0.column.name, detail: $0.countText, values: [$0.summary])
            })
        }
    }
}
