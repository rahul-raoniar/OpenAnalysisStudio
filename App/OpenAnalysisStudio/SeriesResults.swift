import OASData
import OASModels
import SwiftUI

/// A time series model on the Results screen.
struct SeriesResultView: View {
    let model: AppModel
    let report: SeriesReport
    @State private var isNear = true

    var body: some View {
        let fit = report.fit, data = fit.data
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(verbatim: report.name).font(.title.weight(.semibold))
                    (fit.system.map { Text("Series: \($0.names.formatted(.list(type: .and)))") } ?? Text("Outcome: \(data.name)")).font(.title3).foregroundStyle(.secondary)
                    Label("\(data.count.formatted()) values, from \(data.labels[0]) to \(data.labels[data.count - 1]).", systemImage: "info.circle").foregroundStyle(.secondary)
                }
                .textSelection(.enabled)
                if fit.holdoutAccuracy != nil { ahead }
                if fit.forecasts.isEmpty {
                    PlotCard(title: "Observed and fitted", fileName: "Fitted values of \(data.name)", plot: ForecastPlot(data: data, fit: fit)) {
                        if fit.model.isInterrupted { Text("The vertical line is the first time with the change. Orange: what was expected without it\(data.comparison == nil ? ", with its 95% interval" : "").").font(.note).foregroundStyle(.secondary) }
                    }
                } else {
                    PlotCard(title: "Forecast", fileName: "Forecast of \(data.name)", plot: ForecastPlot(data: data, fit: fit, isNear: isNear)) {
                        Toggle("Show only the last part of the series", isOn: $isNear)
                        Text("The darker band is the 80% interval and the lighter one the 95% interval.").font(.note).foregroundStyle(.secondary)
                    }
                }
                ForEach(report.shownPaths) { path in
                    PlotCard(title: "\(SeriesReport.title(path))", fileName: "\(SeriesReport.title(path)) of \(data.name)", plot: SeriesPathPlot(fit: fit, path: path, isNear: isNear)) {
                        if let note = path.note { Text(note).font(.note).foregroundStyle(.secondary) }
                    }
                }
                if let system = fit.system { SystemCards(fit: fit, system: system) }
                Card(title: "In plain words") {
                    ForEach(report.sentences, id: \.self) { Text(verbatim: $0).fixedSize(horizontal: false, vertical: true) }
                    ForEach(report.warnings, id: \.self) { text in
                        Label { Text(verbatim: text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
                    }
                }
                .textSelection(.enabled)
                if !fit.forecasts.isEmpty { card(report.forecasts) }
                ForEach(report.shownTables, id: \.title) { card($0) }
                PlotCard(title: "Residuals over time", fileName: "Residuals of \(data.name)", plot: SeriesResidualPlot(fit: fit)) {
                    Text("They should vary around zero by about the same amount everywhere, without a pattern.").font(.note).foregroundStyle(.secondary)
                }
                PlotCard(title: "Autocorrelations of the residuals", fileName: "Residual autocorrelations of \(data.name)", plot: CorrelationPlot(values: report.residualCorrelations, count: fit.observations, y: "Autocorrelation")) {
                    Text("About 19 in 20 should stay between the dashed lines.").font(.note).foregroundStyle(.secondary)
                }
            }
            .largeText()
            .frame(maxWidth: 1000)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    /// A model that was checked on the last values does not use them, and says nothing about the time after them.
    private var ahead: some View {
        HStack(spacing: 12) {
            if model.isFitting {
                ProgressView().controlSize(.small)
                Text("Fitting the model…")
                Button("Stop", action: model.stopFitting)
            } else {
                Button("Forecast Ahead", systemImage: "arrow.forward") { model.forecastAhead(report) }
                if let error = model.fitError { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) } else {
                    Text("Fits the same model to all values and forecasts \(report.fit.specification.horizon) steps after the last one.").foregroundStyle(.secondary)
                }
            }
        }
    }

    private func card(_ table: ExportTable) -> some View {
        Card(title: "\(table.title)") {
            ViewThatFits(in: .horizontal) {
                ExportTableView(table: table)
                ScrollView(.horizontal) { ExportTableView(table: table) }
            }
            ForEach(table.notes, id: \.self) { Text(verbatim: $0).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

struct SeriesComparisonView: View {
    let comparison: SeriesComparison
    let open: (SeriesReport) -> Void

    var body: some View {
        let reports = comparison.reports
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Model comparison").font(.title.weight(.semibold))
                    if let fit = reports.first?.fit {
                        Text("Outcome: \(fit.data.name)").font(.title3).foregroundStyle(.secondary)
                        Label("The models were fitted to \(fit.data.count) values, without the last \(fit.forecasts.count).", systemImage: "info.circle").foregroundStyle(.secondary)
                    }
                }
                Card(title: "Ranking") {
                    SeriesRanking(items: reports.map { ($0.name, $0) }, open: open)
                    Text("Open a model and click **Forecast Ahead** to fit it to all values and forecast what comes next.").foregroundStyle(.secondary)
                }
                ForEach(comparison.entries) { entry in
                    if case .failure(let problem) = entry.outcome {
                        Card(title: "Not ranked") { Text(entry.kind.title).fontWeight(.medium); Text(verbatim: problem.message).foregroundStyle(.secondary) }
                    }
                }
            }
            .largeText()
            .frame(maxWidth: 1000)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }
}

/// How well models forecast the same values that none of them has seen. AICc does not serve here, because it cannot compare models of different kinds.
struct SeriesRanking: View {
    private let ranks: SeriesRanks
    private let open: ((SeriesReport) -> Void)?

    init(items: [(String, SeriesReport)], open: ((SeriesReport) -> Void)? = nil) { (ranks, self.open) = (SeriesRanks(items), open) }

    var body: some View {
        let headers = SeriesRanks.headers, lines = ranks.lines
        Grid(alignment: .trailing, horizontalSpacing: 20, verticalSpacing: 0) {
            GridRow {
                Text(headers[0])
                Text(headers[1]).gridColumnAlignment(.leading)
                ForEach(headers.dropFirst(2), id: \.self) { Text($0) }
                if open != nil { Color.clear.frame(width: 1, height: 1) }
            }
            .font(.note.weight(.semibold)).foregroundStyle(.secondary)
            .padding(.bottom, 8)
            ForEach(Array(lines.enumerated()), id: \.element.id) { place, line in
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    Text(place + 1, format: .number)
                    HStack(spacing: 8) {
                        Text(verbatim: line.name)
                        if place == 0, lines.count > 1 {
                            Text("Best").font(.note.weight(.semibold)).foregroundStyle(.green)
                                .padding(.horizontal, 7).padding(.vertical, 2)
                                .background(.green.opacity(0.15), in: .capsule)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(Array(SeriesRanks.values(line.accuracy).enumerated()), id: \.offset) { Text($0.element).fixedSize() }
                    if let open { Button("Open") { open(line.report) }.controlSize(.small).accessibilityLabel("Open \(line.name)") }
                }
                .monospacedDigit()
                .fontWeight(place == 0 ? .medium : .regular)
                .padding(.vertical, 7)
            }
        }
        .preference(key: CopyableTables.self, value: [TableText(headers: headers, rows: lines.enumerated().map { ["\($0 + 1)", $1.name] + SeriesRanks.values($1.accuracy) })])
        Text(ranks.note)
            .font(.note).foregroundStyle(.secondary)
    }
}
