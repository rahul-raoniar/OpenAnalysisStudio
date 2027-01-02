#if os(Windows)
import Foundation
import OASData
import OASModels

/// The Fitted Models screen: every model fitted to the open data, and those that are put side by side.
struct FittedView: Encodable {
    struct Entry: Encodable { let id: Int, name: String, description: String, measure: String?, isTicked: Bool, canTick: Bool }
    let intro: String, entries: [Entry], saveTitle: String, saveNote: String, cards: [CardView]

    @ScreenActor init(_ desk: ModelDesk) {
        let most = ModelDesk.mostSideBySide, all = desk.fitted, chosen = all.filter { desk.ticked.contains($0.id) }
        intro = "Tick two to \(most) models to see them side by side. The list is kept until you open other data or close the app. Save the models to open them again later without fitting them."
        entries = all.map { e in
            let isOn = desk.ticked.contains(e.id)
            return Entry(id: e.id, name: e.name, description: e.description, measure: e.measure,
                         isTicked: isOn, canTick: isOn || chosen.count < most)
        }
        saveTitle = chosen.isEmpty || chosen.count == all.count ? "Save All Models…" : "Save \(chosen.count) Ticked Models…"
        saveNote = "The file will contain your data as well as the results. Share it only with people who may see the data."
        guard chosen.count > 1 else { cards = []; return }
        let fits = chosen.compactMap(\.result.fit), reports = chosen.compactMap(\.result.report)
        let problem = SeriesRanks.problem(reports)
        cards = [fits.count == chosen.count ? SideBySide(entries: chosen, fits: fits).card
            : reports.count == chosen.count ? CardView("Side by side", problem.map { [.warning($0)] } ?? SeriesRanks(zip(chosen.map(\.name), reports).map { ($0, $1) }).parts(canOpen: false))
            : CardView("Side by side", [.warning("Time series models can be compared only with each other. Tick only models of one kind.")])]
    }
}

extension SideBySide {
    var card: CardView {
        let problem = Self.problem(fits), measures = measures(fits), first = coefficients(fits), lines = first + measures
        var table = PartView.table("Coefficient (std. error)", entries.map { "\($0.name)" }, lines.map { .init(name: $0.name, values: $0.values) })
        table.lineAbove = first.count
        if problem == nil, let best = fits.map(\.aic).min(), let row = lines.firstIndex(where: { $0.id == "AIC" }) { table.cells = fits.indices.filter { fits[$0].aic == best }.map { [row, $0 + 1] } }
        let isSimulated = fits.contains { $0.specification.effects == .randomParameters }
        return CardView("Side by side", [table] + (problem.map { [.warning($0)] } ?? [
            .note("The models use the same outcome and the same rows, so their AIC and BIC can be compared. The lowest AIC is in heavier type; a difference below about 2 is too small to prefer one model."),
            isSimulated ? .note("Log-likelihoods with random parameters are simulated, so a difference of 1 or 2 means little.") : nil,
        ]) + [Set(fits.map(\.family)).count > 1 ? .note("Coefficients of different kinds of models can be on different scales. Compare their signs and significance rather than their size.") : nil])
    }
}
#endif
