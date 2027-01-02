import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The choices for the plot of the average marginal effects.
struct MarginalEffectDesign {
    enum Marks { case points, bars }

    var marks = Marks.points
    var isSorted = false
    var showsValues = false
    var palette = PlotPalette.standard
    /// For models with one table of effects. Nil takes the first of the palette.
    var color: Color?
    /// Rows and outcome categories that are left out.
    var hiddenRows: Set<String> = [], hiddenCategories: Set<String> = []
}

/// Where the marks of the plot of the marginal effects go.
struct MarginalEffectLayout {
    let fit: FittedModel
    let design: MarginalEffectDesign
    let all: [String], shown: [String], names: [String], items: [Item]

    init(fit: FittedModel, design: MarginalEffectDesign) {
        let all = Self.categories(fit), shown = all.filter { !design.hiddenCategories.contains($0) }
        let effects = fit.marginalEffects.filter { $0.value.isFinite && !design.hiddenRows.contains(Self.name($0)) && !design.hiddenCategories.contains($0.category ?? "") }
        let names = Self.names(effects, fit, design)
        (self.fit, self.design, self.all, self.shown, self.names) = (fit, design, all, shown, names)
        items = Self.items(effects, names, shown, all, design)
    }

    func color(_ category: String?) -> Color { Self.color(category, all, design) }

    static func categories(_ fit: FittedModel) -> [String] { EstimateGroup.split(fit.marginalEffects).compactMap(\.category) }

    static func rows(_ fit: FittedModel) -> [String] {
        var names: [String] = []
        for name in fit.marginalEffects.map(name) where !names.contains(name) { names.append(name) }
        return names
    }

    static func name(_ e: Estimate) -> String {
        guard let level = e.level else { return e.variable }
        return "\(e.variable): \(level)" + (e.reference.map { "\n" + String(localized: "compared with \($0)") } ?? "")
    }

    struct Item: Identifiable {
        let id: Int
        let category: String
        let color: Color
        let value: Double, lower: Double, upper: Double
        /// The middle and the height of its place. The first row is at 0 and the next ones below it.
        let y: Double, height: Double
    }

    private static func names(_ effects: [Estimate], _ fit: FittedModel, _ design: MarginalEffectDesign) -> [String] {
        let names = Self.rows(fit).filter { !design.hiddenRows.contains($0) }
        guard design.isSorted else { return names }
        var size: [String: Double] = [:]
        for e in effects { size[Self.name(e), default: 0] = max(size[Self.name(e), default: 0], abs(e.value)) }
        return names.sorted { size[$0, default: 0] > size[$1, default: 0] }
    }

    private static func color(_ category: String?, _ all: [String], _ design: MarginalEffectDesign) -> Color {
        guard let category, let i = all.firstIndex(of: category) else { return design.color ?? design.palette.color(0) }
        return design.palette.color(i)
    }

    private static func items(_ effects: [Estimate], _ names: [String], _ shown: [String], _ all: [String], _ design: MarginalEffectDesign) -> [Item] {
        let height = 0.76 / Double(max(shown.count, 1))
        return effects.compactMap { e in
            guard let row = names.firstIndex(of: Self.name(e)) else { return nil }
            let place = e.category.flatMap(shown.firstIndex) ?? 0
            let y = -Double(row) + 0.38 - (Double(place) + 0.5) * height
            return Item(id: e.id, category: e.category ?? "", color: color(e.category, all, design), value: e.value, lower: e.lower, upper: e.upper, y: y, height: height * 0.86)
        }
    }
}
