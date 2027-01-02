import Charts
import OASModels
import SwiftUI

struct MarginalEffectCard: View {
    let fit: FittedModel
    @Binding var design: MarginalEffectDesign

    var body: some View {
        let categories = MarginalEffectPlot.categories(fit), rows = MarginalEffectPlot.rows(fit)
        PlotCard(title: "Plot of the marginal effects", fileName: String(localized: "Marginal effects"), plot: MarginalEffectPlot(fit: fit, design: design)) {
            HStack(spacing: 14) {
                Picker("Show as", selection: $design.marks) {
                    Text("Points").tag(MarginalEffectDesign.Marks.points)
                    Text("Bars").tag(MarginalEffectDesign.Marks.bars)
                }
                .fixedSize()
                if rows.count > 1 { choice("Variables", rows, $design.hiddenRows) }
                if categories.count > 1 {
                    choice("Outcomes", categories, $design.hiddenCategories)
                    Picker("Colors", selection: $design.palette) { ForEach(PlotPalette.allCases, id: \.self) { Text($0.title).tag($0) } }.fixedSize()
                } else {
                    ColorPicker("Color", selection: Binding { design.color ?? design.palette.color(0) } set: { design.color = $0 }, supportsOpacity: false)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 14) {
                if rows.count > 1 { Toggle("Largest effect first", isOn: $design.isSorted) }
                Toggle("Show values", isOn: $design.showsValues)
            }
        } below: {
            PlotNote("The lines are 95% intervals. An interval that crosses the dashed line at 0 means that the direction of the effect is not clear. The effect of a number is for one unit more of it, so its size depends on the unit.")
        }
    }

    /// A menu that leaves out some of the names, but never all.
    private func choice(_ title: LocalizedStringKey, _ names: [String], _ hidden: Binding<Set<String>>) -> some View {
        Menu(title) {
            ForEach(names, id: \.self) { name in
                let isShown = !hidden.wrappedValue.contains(name)
                Toggle(name.replacing("\n", with: " "), isOn: Binding { isShown } set: { if $0 { hidden.wrappedValue.remove(name) } else { hidden.wrappedValue.insert(name) } })
                    .disabled(isShown && names.count { !hidden.wrappedValue.contains($0) } == 1)
            }
            Divider()
            Button("Show All") { hidden.wrappedValue = [] }.disabled(hidden.wrappedValue.isEmpty)
        }
        .fixedSize()
    }
}

/// The average marginal effects with their 95% intervals, one row for each and one colour for each outcome category.
struct MarginalEffectPlot: View {
    let fit: FittedModel
    var design = MarginalEffectDesign()
    @Environment(\.plotOptions) private var options

    static func categories(_ fit: FittedModel) -> [String] { MarginalEffectLayout.categories(fit) }
    static func rows(_ fit: FittedModel) -> [String] { MarginalEffectLayout.rows(fit) }

    var body: some View {
        let layout = MarginalEffectLayout(fit: fit, design: design), all = layout.all, shown = layout.shown, names = layout.names, items = layout.items
        Chart {
            RuleMark(x: .value("No effect", 0)).foregroundStyle(Color.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            ForEach(items) { item in
                if design.marks == .bars {
                    RectangleMark(xStart: .value("Effect", 0), xEnd: .value("Effect", item.value), yStart: .value("Variable", item.y - item.height / 2), yEnd: .value("Variable", item.y + item.height / 2))
                        .foregroundStyle(item.color.opacity(0.6))
                }
                if item.lower.isFinite, item.upper.isFinite {
                    RuleMark(xStart: .value("Effect", item.lower), xEnd: .value("Effect", item.upper), y: .value("Variable", item.y))
                        .foregroundStyle(design.marks == .points ? item.color : options == nil ? .primary : .black).lineStyle(StrokeStyle(lineWidth: design.marks == .points ? 2 : 1.5))
                }
                PointMark(x: .value("Effect", item.value), y: .value("Variable", item.y))
                    .foregroundStyle(item.color)
                    .symbolSize(design.marks == .bars ? 0 : 50)
                    .annotation(position: .top, spacing: design.marks == .bars ? 4 : 1) {
                        if design.showsValues { Text(Format.number(item.value)).font(.caption).foregroundStyle(options == nil ? Color.primary : .black) }
                    }
            }
        }
        .chartYScale(domain: -(Double(max(names.count, 1)) - 0.5)...0.5)
        .chartForegroundStyleScale(domain: shown, range: shown.map { layout.color($0) })
        .chartLegend(all.isEmpty ? .hidden : .visible)
        .plotAxes(x: fit.family == .linear ? "Average change in the outcome" : fit.family.isCount ? "Average change in the expected count" : "Average change in the probability", y: "",
                  height: 70 + CGFloat(names.count) * max(44, CGFloat(shown.count) * (design.showsValues ? 30 : 18) + 8), rows: names)
        .accessibilityLabel("Average marginal effects with 95% intervals")
    }
}
