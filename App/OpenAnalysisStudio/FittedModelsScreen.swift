import OASData
import OASModels
import SwiftUI

/// Every model fitted to the open data, to look at again, rename or put side by side.
struct FittedModelsScreen: View {
    @Bindable var model: AppModel
    @State private var chosen: Set<FittedEntry.ID> = []
    static let mostSideBySide = 5

    var body: some View {
        if model.fitted.isEmpty {
            ContentUnavailableView {
                Label("No fitted models yet", systemImage: "square.stack")
            } description: {
                Text("Every model you fit is kept here until you open other data or quit. You can save them to open again later.")
            } actions: {
                Button("Go to Model") { model.step = .model }
            }
            .navigationTitle("Fitted Models")
        } else {
            let selected = model.fitted.filter { chosen.contains($0.id) }
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Card(title: "Fitted models") {
                        Text("Tick two to \(Self.mostSideBySide) models to see them side by side. The list is kept until you open other data or quit. Save the models to open them again later without fitting them.").foregroundStyle(.secondary)
                        VStack(spacing: 0) {
                            ForEach($model.fitted) { $entry in
                                if entry.id != model.fitted.first?.id { Divider() }
                                FittedRow(entry: $entry, isChosen: chosen.contains(entry.id), canChoose: selected.count < Self.mostSideBySide,
                                          toggle: { chosen.formSymmetricDifference([entry.id]) },
                                          open: { model.show(entry.result) }, remove: { model.removeFitted(entry.id) })
                            }
                        }
                    }
                    Button(selected.isEmpty || selected.count == model.fitted.count ? "Save All Models…" : "Save \(selected.count) Ticked Models…", systemImage: "square.and.arrow.down") {
                        model.save(selected.isEmpty ? model.fitted : selected)
                    }
                    if selected.count > 1 {
                        let fits = selected.compactMap(\.result.fit), reports = selected.compactMap(\.result.report)
                        if fits.count == selected.count { SideBySide(entries: selected, fits: fits) } else {
                            Card(title: "Side by side") {
                                if !fits.isEmpty {
                                    problem("Time series models can be compared only with each other. Tick only models of one kind.")
                                } else if let text = SeriesRanks.problem(reports) { problem(text) } else {
                                    SeriesRanking(items: zip(selected.map(\.name), reports).map { ($0, $1) })
                                }
                            }
                        }
                    }
                }
                .largeText()
                .frame(maxWidth: 1000)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Fitted Models")
        }
    }

    private func problem(_ text: LocalizedStringKey) -> some View {
        Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange) }
    }
}

private struct FittedRow: View {
    @Binding var entry: FittedEntry
    let isChosen: Bool
    let canChoose: Bool
    let toggle: () -> Void
    let open: () -> Void
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Toggle("Show \(entry.name) side by side", isOn: Binding(get: { isChosen }, set: { _ in toggle() }))
                .toggleStyle(.checkbox).labelsHidden()
                .disabled(!isChosen && !canChoose)
            VStack(alignment: .leading, spacing: 2) {
                TextField("Name", text: $entry.name).textFieldStyle(.plain).fontWeight(.medium)
                    .help("Click to rename")
                Text(entry.description).font(.note).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 12)
            if let measure = entry.measure { Text(measure).monospacedDigit().foregroundStyle(.secondary).fixedSize() }
            Button("Open", action: open).controlSize(.small)
                .accessibilityLabel("Open \(entry.name)")
            Button("Remove from the list", systemImage: "xmark", action: remove)
                .labelStyle(.iconOnly).buttonStyle(.borderless)
                .help("Remove from the list")
        }
        .padding(.vertical, 8)
    }
}

extension SideBySide: View {
    var body: some View {
        let problem = Self.problem(fits), measures = measures(fits)
        let lines = coefficients(fits) + measures
        let best = problem == nil ? fits.map(\.aic).min() : nil
        Card(title: "Side by side") {
            ScrollView(.horizontal) {
                Grid(alignment: .trailing, horizontalSpacing: 26, verticalSpacing: 0) {
                    GridRow {
                        Text("Coefficient (std. error)").gridColumnAlignment(.leading)
                        ForEach(entries) { Text($0.name).lineLimit(2).frame(maxWidth: 170, alignment: .trailing) }
                    }
                    .font(.note.weight(.semibold)).foregroundStyle(.secondary)
                    .padding(.bottom, 8)
                    ForEach(lines) { line in
                        // A stronger line above the measures of the whole model.
                        if line.id == measures.first?.id { Rectangle().fill(.secondary).frame(height: 1).gridCellUnsizedAxes(.horizontal) } else { Divider().gridCellUnsizedAxes(.horizontal) }
                        GridRow {
                            Text(line.name).frame(maxWidth: 420, alignment: .leading)
                            ForEach(line.values.indices, id: \.self) { i in
                                Text(line.values[i]).monospacedDigit().fixedSize()
                                    .fontWeight(line.id == "AIC" && fits[i].aic == best ? .semibold : .regular)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .textSelection(.enabled)
                .preference(key: CopyableTables.self, value: [TableText(headers: [String(localized: "Coefficient (std. error)")] + entries.map(\.name),
                                                                       rows: lines.map { [$0.name] + $0.values })])
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            } else {
                Text("The models use the same outcome and the same rows, so their AIC and BIC can be compared. The lowest AIC is in heavier type; a difference below about 2 is too small to prefer one model.")
                    .font(.note).foregroundStyle(.secondary)
                if fits.contains(where: { $0.specification.effects == .randomParameters }) {
                    Text("Log-likelihoods with random parameters are simulated, so a difference of 1 or 2 means little.").font(.note).foregroundStyle(.secondary)
                }
            }
            if Set(fits.map(\.family)).count > 1 {
                Text("Coefficients of different kinds of models can be on different scales. Compare their signs and significance rather than their size.")
                    .font(.note).foregroundStyle(.secondary)
            }
        }
    }
}

/// Offers to fit a model with random parameters again when its draws are too few.
struct MoreDrawsRow: View {
    let model: AppModel
    let result: ModelResult

    static func isNeeded(_ fit: FittedModel) -> Bool { MoreDraws.isNeeded(fit) }
    static func next(after draws: Int, _ kind: DrawKind) -> Int? { MoreDraws.next(after: draws, kind) }

    var body: some View {
        let old = result.fit.specification, draws = Self.next(after: old.draws, old.drawKind)
        if model.isFitting { FittingView(model: model) }
        if draws != nil || old.drawKind == .halton {
            HStack(spacing: 10) {
                if model.isFitting {
                    Button("Stop", action: model.stopFitting)
                } else {
                    if old.drawKind == .halton {
                        Button("Fit with 1,024 Placed Draws") { model.refit(result, draws: 1024, .placed) }
                            .help("Places most of the draws where they fit the data of each \(old.panel == nil ? "row" : "unit"), so far fewer are needed.")
                    }
                    if let draws {
                        Button(old.drawKind == .halton ? "Fit with \(draws) Halton Draws" : "Fit with \(draws) Draws") { model.refit(result, draws: draws, old.drawKind) }
                    }
                    if let error = model.fitError { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }
            }
        }
    }
}
