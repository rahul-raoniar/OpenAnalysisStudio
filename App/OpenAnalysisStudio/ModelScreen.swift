import OASData
import OASModels
import SwiftUI

struct ModelScreen: View {
    @Bindable var model: AppModel
    @Binding var help: HelpState
    /// The time series with the choices made so far, or why there is none.
    @State private var preview: Result<SeriesData, SeriesProblem>?

    private struct Request: Equatable {
        let choice: SeriesChoice?
        let kinds: [ColumnKind]
    }

    var body: some View {
        if let file = model.file {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Card(title: "Model") {
                        FamilyChooser(draft: $model.draft, series: $model.series, variables: file.variables)
                    }
                    if let kind = model.series.kind {
                        SeriesCards(draft: $model.series, kind: kind, variables: file.variables, preview: preview, help: $help)
                    } else if !model.draft.families.isEmpty {
                        Card(title: "Outcome") {
                            OutcomeChooser(draft: $model.draft, variables: file.variables)
                        }
                        RoleCard(draft: $model.draft, variables: file.variables)
                        Card(title: "Explanatory variables") {
                            PredictorChooser(draft: $model.draft, variables: file.variables)
                        }
                        BeforeAfterCard(draft: $model.draft, variables: file.variables)
                        InteractionCard(draft: $model.draft, variables: file.variables)
                        SecondPartCard(draft: $model.draft, variables: file.variables)
                        ClusterCard(draft: $model.draft, variables: file.variables)
                        RandomEffectsCard(draft: $model.draft, variables: file.variables)
                    }
                }
                .largeText()
                .frame(maxWidth: 860)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let kind = model.series.kind { seriesBar(kind) } else {
                    let count = model.draft.families.count
                    FitBar(title: count > 1 ? "Compare \(count) Models" : "Fit Model",
                           isReady: model.draft.specification(file.variables) != nil,
                           summary: model.draft.summary(file.variables),
                           hint: model.draft.missingChoice(file.variables)
                               ?? "Rows with a missing value in any chosen variable are left out.",
                           error: model.fitError, model: model,
                           fit: count > 1 ? model.compare : model.fit, stop: model.stopFitting)
                }
            }
            .task(id: Request(choice: model.series.choice, kinds: file.variables.map(\.column.kind))) {
                guard let choice = model.series.choice else { preview = nil; return }
                let columns = file.variables.map(\.column)
                let new = await Task.detached(priority: .userInitiated) { () -> Result<SeriesData, SeriesProblem> in
                    do { return .success(try SeriesData(choice, columns: columns)) } catch { return .failure(error as? SeriesProblem ?? SeriesProblem(error.localizedDescription)) }
                }.value
                if !Task.isCancelled { preview = new }
            }
            .onChange(of: model.series) { model.forgetError() }
            .navigationTitle("Model")
        } else {
            NoData(model: model).navigationTitle("Model")
        }
    }

    private func seriesBar(_ kind: SeriesKind) -> some View {
        let data: SeriesData? = if case .success(let d) = preview { d } else { nil }
        let specifications = data == nil ? nil : model.series.specifications(data)
        return FitBar(title: kind == .best ? "Compare 2 Models" : "Fit Model", isReady: specifications != nil,
                      summary: data.map { String(localized: "\(String(localized: kind.title)) for \($0.name), \($0.count) values") }, hint: model.series.hint(preview),
                      error: model.fitError, model: model, activity: model.series.isAutomatic ? "Fitting and comparing models…" : "Fitting the model…",
                      fit: { if let specifications { model.fitSeries(specifications) } }, stop: model.stopFitting)
    }
}

/// Variables that explain the extra zeros, the dispersion, or both in a comparison.
struct SecondPartCard: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        let zeros = draft.families.contains(where: \.isZeroInflated), dispersion = draft.families.contains(.heterogeneousCMP)
        if zeros || dispersion {
            Card(title: !dispersion ? "Variables for the extra zeros (optional)"
                 : !zeros ? "Variables for the dispersion" : "Variables for the extra zeros and the dispersion") {
                Text(!dispersion
                     ? "These explain why some rows are zero for a separate reason, such as places where the event cannot happen or goes unrecorded. With none chosen, that chance is the same in every row."
                     : !zeros
                     ? "These explain how much counts vary around their expected value. They can be the same variables as above."
                     : "The zero-inflated models use these for the extra zeros, and heterogeneous CMP for the dispersion. They can be the same variables as above.")
                    .font(.note).foregroundStyle(.secondary)
                PredictorChooser(draft: $draft, variables: variables, isSecond: true)
            }
        }
    }
}

struct Card<Content: View>: View {
    let title: LocalizedStringKey
    var symbol: String?
    /// Sets the section apart with a coloured heading, border and background.
    var tint: Color?
    /// Room at the end of the heading for a button over the card.
    var headingMargin: CGFloat = 0
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let tint {
                HStack(spacing: 10) {
                    if let symbol {
                        Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(width: 30, height: 30)
                            .background(tint.gradient, in: .rect(cornerRadius: 8)).accessibilityHidden(true)
                    }
                    Text(title).font(.system(size: 19, weight: .semibold))
                }
                .padding(.trailing, headingMargin)
            } else { Text(title).font(.system(size: 16, weight: .semibold)).padding(.trailing, headingMargin) }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.map { AnyShapeStyle($0.opacity(0.055)) } ?? AnyShapeStyle(.background.secondary), in: .rect(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(tint.map { AnyShapeStyle($0.opacity(0.4)) } ?? AnyShapeStyle(.separator.opacity(0.5)), lineWidth: tint == nil ? 1 : 1.5) }
        .overlayPreferenceValue(CopyableTables.self, alignment: .topTrailing) { tables in
            if !tables.isEmpty { CopyTableButton(tables: tables).padding(16) }
        }
    }
}

/// Every group of models. Groups open and close, and once a model is selected only its own
/// group can be used, because models of different outcomes cannot be compared.
struct FamilyChooser: View {
    @Binding var draft: ModelDraft
    @Binding var series: SeriesDraft
    let variables: [Variable]
    @State private var open: Set<OutcomeType>
    @State private var isSeriesOpen: Bool
    /// Shows every model again after an outcome was chosen.
    @State private var isChanging = false

    init(draft: Binding<ModelDraft>, series: Binding<SeriesDraft>, variables: [Variable]) {
        _draft = draft
        _series = series
        _isSeriesOpen = State(initialValue: series.wrappedValue.kind != nil)
        self.variables = variables
        _open = State(initialValue: draft.wrappedValue.type.map { [$0] } ?? [])
    }

    var body: some View {
        if let kind = series.kind, series.value != nil, !isChanging {
            chosen(String(localized: kind.title), SeriesKind.groupTitle, SeriesKind.color)
        } else if let type = draft.type, draft.outcome != nil, !isChanging {
            chosen(type.families.filter(draft.families.contains).map { String(localized: $0.title) }.formatted(.list(type: .and)), type.title, type.color)
        } else {
            chooser
            if series.kind != nil ? series.value != nil : draft.type != nil && draft.outcome != nil {
                Button("Done") { withAnimation(.snappy) { isChanging = false } }
            }
        }
    }

    private func chosen(_ names: String, _ group: LocalizedStringResource, _ color: Color) -> some View {
        HStack(spacing: 10) {
            Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
            Text(verbatim: names).fontWeight(.semibold)
            Text(group).foregroundStyle(.secondary)
            Spacer()
            Button("Change") { withAnimation(.snappy) { isChanging = true } }
        }
    }

    @ViewBuilder private var chooser: some View {
        Text(series.kind != nil ? "Select another model of this group to change it. To use another group, clear the selection first."
             : draft.type == nil
             ? "Open a group, then select one model to fit or several to compare."
             : draft.type?.families.count == 1 ? "To use another group, clear the selection first."
             : "Select more models to compare them. To use another group, clear the selection first.")
            .foregroundStyle(.secondary)
        VStack(spacing: 0) {
            ForEach(OutcomeType.allCases, id: \.self) { type in
                let isLocked = series.kind != nil || draft.type != nil && draft.type != type
                if type != OutcomeType.allCases.first { Divider() }
                ModelGroup(
                    title: type.title, color: type.color, items: type.families, selected: draft.families.intersection(type.families), isOpen: open.contains(type) && !isLocked,
                    toggleOpen: { withAnimation(.snappy) { open.formSymmetricDifference([type]) } },
                    toggle: { family in
                        draft.toggle(family, variables)
                        open = [type]
                    },
                    selectAll: { draft.selectAll(type, variables) },
                    clear: { draft.clearModels() })
                    .disabled(isLocked)
                    .opacity(isLocked ? 0.75 : 1)
            }
            Divider()
            let isLocked = draft.type != nil
            ModelGroup(
                title: SeriesKind.groupTitle, color: SeriesKind.color, items: SeriesKind.allCases, selected: Set([series.kind].compactMap { $0 }), isOpen: isSeriesOpen && !isLocked,
                toggleOpen: { withAnimation(.snappy) { isSeriesOpen.toggle() } },
                toggle: { kind in
                    series.kind = series.kind == kind ? nil : kind
                    series.makeSuitable(variables)
                    isSeriesOpen = true
                },
                clear: { series.kind = nil })
                .disabled(isLocked)
                .opacity(isLocked ? 0.75 : 1)
        }
    }
}

/// What the card of a model shows.
protocol ModelChoice: Hashable {
    var title: LocalizedStringResource { get }
    var symbol: String { get }
    var cardText: LocalizedStringResource { get }
    var cardNote: LocalizedStringResource { get }
    var cardNoteSymbol: String { get }
    /// The note is about something the model can do, and not about what it lacks.
    var isNoteStrong: Bool { get }
}

extension ModelFamily: ModelChoice {
    var cardText: LocalizedStringResource { explanation }
    var cardNote: LocalizedStringResource { randomEffectsLabel }
    var cardNoteSymbol: String { "shuffle" }
    var isNoteStrong: Bool { offers(.mixed) || offers(.randomParameters) }
}

extension SeriesKind: ModelChoice {
    var cardText: LocalizedStringResource { short }
    var cardNote: LocalizedStringResource { purpose }
    var cardNoteSymbol: String { forecasts ? "arrow.forward" : "text.magnifyingglass" }
    var isNoteStrong: Bool { true }
}

struct ModelGroup<Item: ModelChoice>: View {
    let title: LocalizedStringResource
    let color: Color
    let items: [Item]
    let selected: Set<Item>
    let isOpen: Bool
    let toggleOpen: () -> Void
    let toggle: (Item) -> Void
    /// Nil if only one of the models can be used at a time.
    var selectAll: (() -> Void)?
    let clear: () -> Void

    /// While closed: the selected models, or else all of them.
    private var names: String {
        items.filter { selected.isEmpty || selected.contains($0) }
            .map { String(localized: $0.title) }.formatted(.list(type: .and))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button(action: toggleOpen) {
                    HStack(spacing: 10) {
                        Image(systemName: isOpen ? "minus.circle.fill" : "plus.circle.fill")
                            .font(.title3).foregroundStyle(color)
                            .contentTransition(.symbolEffect(.replace))
                        Text(title).fontWeight(.semibold).fixedSize()
                        if !isOpen { Text(names).font(.note).foregroundStyle(.secondary).lineLimit(1) }
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityValue(isOpen ? Text("Open") : Text("Closed"))
                if !selected.isEmpty {
                    Text("\(selected.count) selected").font(.note.weight(.medium)).foregroundStyle(color)
                }
                if let selectAll, isOpen, items.count > 1, selected.count < items.count {
                    Button("Select all", action: selectAll).buttonStyle(.link)
                }
                if !selected.isEmpty { Button("Clear", action: clear).buttonStyle(.link) }
            }
            .frame(minHeight: 24)
            if isOpen {
                // A grid makes all cards of a row as tall as the tallest one.
                Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                    ForEach(Array(stride(from: 0, to: items.count, by: 3)), id: \.self) { start in
                        GridRow {
                            ForEach(0..<3, id: \.self) { offset in
                                if start + offset < items.count {
                                    tile(items[start + offset])
                                } else {
                                    Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                                }
                            }
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 4)
            }
        }
        .padding(.vertical, 9)
        .clipped()
    }

    private func tile(_ item: Item) -> some View {
        let isSelected = selected.contains(item)
        return Button { toggle(item) } label: {
            ModelTile(item: item, color: color, isSelected: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(item.title))
        .accessibilityHint(Text("\(Text(item.cardText)). \(Text(item.cardNote))"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .frame(minHeight: 146, maxHeight: .infinity)
    }
}

/// The name of a model group with its colour.
struct OutcomeTypeLabel: View {
    let type: OutcomeType

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(type.color).frame(width: 9, height: 9).accessibilityHidden(true)
            Text(type.title)
        }
    }
}

struct ModelTile<Item: ModelChoice>: View {
    let item: Item
    let color: Color
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: item.symbol).font(.title2).foregroundStyle(color)
                Spacer()
                if isSelected { Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(color) }
            }
            .frame(height: 22)  // icons differ in height, and the titles should line up
            Text(item.title).fontWeight(.semibold)
            Text(item.cardText).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Label { Text(item.cardNote) } icon: { Image(systemName: item.cardNoteSymbol) }
                .font(.note).foregroundStyle(item.isNoteStrong ? AnyShapeStyle(color) : AnyShapeStyle(.secondary))
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(color.opacity(isSelected ? 0.20 : 0.07), in: .rect(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(color.opacity(isSelected ? 1 : 0.25), lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(.rect)
    }
}

struct OutcomeChooser: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        let suitable = variables.filter { ModelDraft.canBeOutcome($0, for: draft.family) }
        if suitable.isEmpty {
            Text(noneSuitable)
                .foregroundStyle(.secondary)
        } else {
            Picker("Variable", selection: Binding(
                get: { draft.outcome },
                set: { id in draft.setOutcome(suitable.first { $0.id == id }) }
            )) {
                Text("Choose…").tag(Variable.ID?.none)
                ForEach(suitable) { Text($0.column.name).tag(Optional($0.id)) }
            }
            .fixedSize()
            if draft.family.isBinary, let id = draft.outcome {
                Picker("Predict the probability of", selection: $draft.event) {
                    ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            if draft.family.isOrdered, let id = draft.outcome {
                OrderChooser(levels: variables[id].column.levels, order: $draft.order)
            }
            if draft.family.isMultinomial, let id = draft.outcome {
                Picker("Compare other outcomes with", selection: Binding(
                    get: { draft.baseOutcome(variables) }, set: { draft.chosenBase = $0 })) {
                    ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) }
                }
                .fixedSize()
            }
        }
    }

    private var noneSuitable: LocalizedStringKey {
        if draft.family.isBinary {
            "This sheet has no binary variable. If one should be binary, change its type on the Data Types screen."
        } else if draft.family.isCategorical {
            "This sheet has no categorical variable. If one should be categorical, such as a severity code, change its type on the Data Types screen."
        } else {
            "This sheet has no numeric variable. If one should be numeric, change its type on the Data Types screen."
        }
    }
}

/// The user builds the order by clicking. Nothing is assumed about it.
struct OrderChooser: View {
    let levels: [String]
    @Binding var order: [String]

    var body: some View {
        let remaining = levels.filter { !order.contains($0) }
        VStack(alignment: .leading, spacing: 10) {
            Text(remaining.isEmpty ? "Order, from lowest to highest:" : "Click the categories from lowest to highest.")
                .foregroundStyle(remaining.isEmpty ? .secondary : .primary)
            if !order.isEmpty {
                FlowRow {
                    ForEach(order, id: \.self) { level in
                        Text("\((order.firstIndex(of: level) ?? 0) + 1). \(level)")
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(.tint.opacity(0.15), in: .capsule)
                    }
                    Button("Start again") { order = [] }.buttonStyle(.link).padding(.vertical, 6)
                }
            }
            if !remaining.isEmpty {
                FlowRow {
                    ForEach(remaining, id: \.self) { level in
                        Button(level) { order.append(level) }.buttonBorderShape(.capsule).controlSize(.large)
                    }
                }
            }
        }
    }
}

/// Lays views out in lines, like words in a paragraph.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, point) in zip(subviews, arrange(subviews, width: bounds.width).points) {
            view.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += line + spacing
                line = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return (points, CGSize(width: widest, height: y + line))
    }
}

/// The extra variable some models need: exposure or status.
struct RoleCard: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        if draft.family.isCount {
            Card(title: "Exposure (optional)") {
                RolePicker(none: "None", variables: candidates([.numeric]), selection: draft.exposure) { draft.setExposure($0) }
                note("Such as time observed, area or population. The expected count is proportional to it, so results are rates.")
            }
        } else if draft.family.isSurvival {
            Card(title: "Did each duration end?") {
                RolePicker(none: "All durations ended", variables: candidates([.binary]), selection: draft.status) { draft.setStatus($0) }
                if let id = draft.status {
                    Picker("Ended when the value is", selection: $draft.event) {
                        ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                note("Durations still running when recording stopped are censored. They count as lasting at least that long.")
            }
        }
    }

    private func candidates(_ kinds: [ColumnKind]) -> [Variable] {
        variables.filter { kinds.contains($0.column.kind) && $0.id != draft.outcome }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.note).foregroundStyle(.secondary)
    }
}

/// Pairs of explanatory variables whose product is added to the model.
struct InteractionCard: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]
    @State private var first: Variable.ID?
    @State private var second: Variable.ID?

    var body: some View {
        if draft.offersInteractions {
            Card(title: "Interactions (optional)") {
                note("Add one if the effect of a variable may depend on another, such as a treatment that works better for some people, or a change that is larger at treated sites.")
                let chosen = variables.filter { draft.predictors.contains($0.id) }
                if draft.effects != .none {
                    note("Interactions are not available together with random effects yet.")
                } else if chosen.count < 2 {
                    note("Choose at least two explanatory variables first.")
                } else {
                    ForEach(draft.interactions, id: \.self) { pair in
                        HStack {
                            Text("\(variables[pair.first].column.name) × \(variables[pair.second].column.name)")
                            Spacer()
                            Button("Remove", systemImage: "minus.circle") { draft.removeInteraction(pair) }.labelStyle(.iconOnly).buttonStyle(.borderless)
                                .accessibilityLabel("Remove \(variables[pair.first].column.name) × \(variables[pair.second].column.name)")
                        }
                    }
                    // A variable can have been removed from the model since it was picked.
                    let a = first.flatMap { id in chosen.first { $0.id == id }?.id }, b = second.flatMap { id in chosen.first { $0.id == id }?.id }
                    HStack(spacing: 10) {
                        RolePicker(title: "First variable", none: "Choose…", variables: chosen, selection: a) { first = $0?.id }.labelsHidden()
                        Text(verbatim: "×").accessibilityHidden(true)
                        RolePicker(title: "Second variable", none: "Choose…", variables: chosen.filter { $0.id != a }, selection: b == a ? nil : b) { second = $0?.id }.labelsHidden()
                        Button("Add") {
                            if let a, let b { draft.addInteraction(a, b) }
                            (first, second) = (nil, nil)
                        }
                        .disabled(!draft.canPair(a, b))
                    }
                    if !draft.canPair(a, b), let a, let b, a != b { note("This pair is in the model already.") }
                }
            }
        }
    }
}

/// Which rows belong together, for standard errors that allow for it. Shown only if every selected model can have them.
struct ClusterCard: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        if draft.offersClusters {
            Card(title: "Related rows (optional)") {
                note("Choose a variable here if several rows come from the same place, person or other unit, such as a site seen in many months. The coefficients stay the same. The standard errors and p-values then allow for rows of one unit being alike.")
                if draft.effects != .none {
                    note("Not needed with random effects, which allow for related rows in their own way.")
                } else {
                    RolePicker(title: "Rows are related within", none: "None: every row is independent", variables: variables.filter(draft.canCluster), selection: draft.cluster) { draft.setCluster($0) }
                    if let id = draft.cluster {
                        let count = Set(variables[id].column.levelIndices.compactMap(\.self)).count
                        if count < Design.enoughClusters {
                            note("There are \(count) groups of related rows. With fewer than about \(Design.enoughClusters), the standard errors can be too small.")
                        }
                    }
                }
            }
        }
    }
}

/// Random effects as an option of an ordinary model. Those that have not been validated for the
/// selected models are shown but cannot be chosen.
struct RandomEffectsCard: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        Card(title: "Random effects (optional)") {
            EffectsAdvice(draft: $draft, variables: variables)
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                ForEach(RandomEffects.allCases, id: \.self) { effects in
                    RandomEffectsRow(effects: effects, isSelected: draft.effects == effects,
                                     isAvailable: draft.supports(effects), hasSeveralModels: draft.isComparison, hasSlopes: !draft.hasInterceptOnly) {
                        draft.setEffects(effects)
                    }
                }
            }
            if draft.effects == .mixed {
                RolePicker(title: "Groups", none: "Choose…", variables: variables.filter {
                    [.numeric, .binary, .categorical].contains($0.column.kind) && $0.id != draft.outcome
                }, selection: draft.group) { draft.setGroup($0) }
                if draft.hasInterceptsByPart { InterceptChooser(draft: $draft) } else if draft.canHaveSlopes {
                    Toggle("Random intercept", isOn: $draft.hasRandomIntercept)
                }
                if draft.families.contains(.cox) {
                    note(draft.isComparison
                         ? "In the Cox model the random intercept is a shared frailty: durations of some groups end sooner than those of others. It has no random slopes, so they can be chosen only without it."
                         : "In the Cox model the random intercept is a shared frailty: at any moment, durations of some groups are more likely to end than those of others, by the same factor for all rows of a group.")
                } else if draft.type == .duration, draft.hasRandomIntercept {
                    note("For durations the random intercept is a shared frailty on the log-time scale: all durations of a group are longer or shorter by the same factor.")
                }
                if draft.canHaveSlopes { RandomSlopeChooser(draft: $draft, variables: variables) }
                if draft.hasCategoryEffects { CategoryEffectChooser(draft: $draft, variables: variables) }
            }
            if draft.effects == .randomParameters { RandomParameterChooser(draft: $draft, variables: variables) }
        }
    }
}

/// One question that leads to the right kind of random effects.
private struct EffectsAdvice: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]
    @State private var hasGroups: Bool?

    /// What the answer suggests.
    private var suggested: RandomEffects? { hasGroups.map { $0 ? .mixed : .none } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { question; Spacer(minLength: 0); answers }
                VStack(alignment: .leading, spacing: 8) { question; answers }
            }
            if let hasGroups {
                Text(hasGroups
                     ? draft.hasInterceptOnly ? "Use a **random intercept**, and choose the variable that names the person, place or group. Rows of one group are alike, and ignoring that usually makes standard errors too small."
                     : "Use a **random intercept**, and choose the variable that names the person, place or group. Add random slopes only if the effect of a variable may differ between groups."
                     : draft.supports(.randomParameters) ? "You need **none**. Choose random parameters only if you expect the effect of a variable to differ from row to row, and have many rows."
                     : "You need **none**.")
                    .font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if let suggested, draft.effects != suggested {
                    Button(hasGroups ? "Use a Random Intercept" : "Use None") { draft.setEffects(suggested) }
                }
            }
        }
    }

    private var question: some View { Text("Do several rows come from the same person, place or other group?").fixedSize(horizontal: false, vertical: true) }

    private var answers: some View {
        Picker("Do several rows come from the same person, place or other group?", selection: $hasGroups) {
            Text("Yes").tag(Bool?.some(true))
            Text("No").tag(Bool?.some(false))
        }
        .pickerStyle(.segmented).labelsHidden().fixedSize()
    }
}

/// Which parts of a zero-inflated model differ between groups.
private struct InterceptChooser: View {
    @Binding var draft: ModelDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Random intercepts")
            Toggle("Expected count", isOn: $draft.hasRandomIntercept).toggleStyle(.checkbox)
            Toggle("Chance of an extra zero", isOn: $draft.hasRandomZeroIntercept).toggleStyle(.checkbox)
            note("Tick the first if some groups have higher counts than others, and the second if some have more extra zeros. With both, the two are independent of each other, and a fit takes several times as long.")
            if draft.isComparison { note("What you choose for the extra zeros is used only by the zero-inflated models.") }
        }
    }
}

/// Which effects differ between groups, and whether the random effects of a group are correlated.
private struct RandomSlopeChooser: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        let most = ModelSpecification.mostRandomEffects, count = draft.randomEffectCount(variables)
        VStack(alignment: .leading, spacing: 8) {
            Text("Effects that differ between groups (random slopes)")
            if draft.predictors.isEmpty {
                note("Choose explanatory variables first.")
            } else {
                if draft.hasInterceptsByPart { note("On the expected count") }
                choices(draft.predictors, count, isForZeros: false)
            }
            if draft.hasInterceptsByPart, !draft.secondPredictors.isEmpty {
                note("On the chance of an extra zero")
                choices(draft.secondPredictors, count, isForZeros: true)
                note("Data say little about which zeros are extra ones, so these need 50 or more groups.")
            }
            note("Up to \(most) random effects for each group, counting the intercept: \(count) chosen. A categorical variable uses one for each category except the reference. Data can rarely tell more apart.")
            if draft.family != .linear { note("Each further random effect multiplies the calculation time.") }
        }
        if !draft.randomSlopes.isEmpty && !draft.hasRandomIntercept || !draft.randomZeroSlopes.isEmpty && !draft.hasRandomZeroIntercept {
            Label("Without a random intercept, all groups are assumed to be equal where these variables are 0. That is seldom true.",
                  systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.note)
        }
        Picker("Random effects of a group are", selection: Binding(get: { count > 1 && draft.correlatesRandomEffects }, set: { draft.correlatesRandomEffects = $0 })) {
            Text("Correlated").tag(true)
            Text("Independent").tag(false)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .disabled(count < 2)
        if draft.hasInterceptsByPart, count > 1 { note("This holds within each part. Random effects of the expected count and of the extra zeros are always independent of each other.") }
        note(count < 2 ? "Correlation needs at least two random effects: tick a variable above, or the random intercept as well."
             : draft.correlatesRandomEffects
             ? "Groups with a higher intercept may also have stronger or weaker slopes. This is the usual choice."
             : "Simpler, but the results then depend on where each variable has its zero. Use it when the correlations cannot be estimated.")
    }
}

private extension RandomSlopeChooser {
    func choices(_ chosen: Set<Variable.ID>, _ count: Int, isForZeros: Bool) -> some View {
        ForEach(variables.filter { chosen.contains($0.id) }) { variable in
            let isOn = (isForZeros ? draft.randomZeroSlopes : draft.randomSlopes).contains(variable.id), needed = ModelDraft.randomEffects(of: variable)
            HStack(spacing: 8) {
                Toggle(variable.column.name, isOn: Binding(get: { isOn }, set: { _ in isForZeros ? draft.toggleZeroSlope(variable) : draft.toggleSlope(variable) }))
                    .toggleStyle(.checkbox)
                    .disabled(!isOn && count + needed > ModelSpecification.mostRandomEffects)
                if needed > 1 { note("uses \(needed)") }
                if isOn, let group = draft.group {
                    VariationWarning(variable: variable, group: variables[group], enough: isForZeros ? 50 : 20)
                }
            }
        }
    }
}

/// Warns when few groups contain more than one value of a variable, because its random slope is then hard to estimate.
struct VariationWarning: View {
    let variable: Variable
    let group: Variable
    /// The groups are the units of a panel.
    var isPanel = false
    /// Fewer groups than this are too few.
    var enough = 20
    @State private var varying: Int?

    private struct Choice: Equatable { let variable: Variable.ID, group: Variable.ID }

    var body: some View {
        HStack(spacing: 0) {
            if let varying, varying < enough {
                Label(isPanel ? "Varies within only \(varying) units, so this is hard to estimate."
                      : varying == 0 ? "Never varies within a group, so its random slope is poorly identified."
                      : "Varies within only \(varying) groups. Fewer than \(enough) give an unreliable random slope.",
                      systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.note)
            }
        }
        .task(id: Choice(variable: variable.id, group: group.id)) {
            let column = variable.column, groups = group.column
            varying = await Task.detached { groupsWithVariation(column.levelIndices, groups.levelIndices) }.value
        }
    }
}

private func note(_ text: LocalizedStringKey) -> some View {
    Text(text).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
}

private struct RandomEffectsRow: View {
    let effects: RandomEffects
    let isSelected: Bool
    let isAvailable: Bool
    let hasSeveralModels: Bool
    let hasSlopes: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                VStack(alignment: .leading, spacing: 1) {
                    Text(effects.title(hasSlopes: hasSlopes))
                    Text(isAvailable ? effects.explanation(hasSlopes: hasSlopes) : hasSeveralModels ? "Not every selected model has this yet." : "Not available for this model yet.")
                        .font(.note).foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isAvailable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct RolePicker: View {
    var title: LocalizedStringKey = "Variable"
    let none: LocalizedStringKey
    let variables: [Variable]
    let selection: Variable.ID?
    let choose: @MainActor (Variable?) -> Void

    var body: some View {
        Picker(title, selection: Binding(
            get: { selection }, set: { id in choose(variables.first { $0.id == id }) })) {
            Text(none).tag(Variable.ID?.none)
            ForEach(variables) { Text($0.column.name).tag(Optional($0.id)) }
        }
        .fixedSize()
    }
}

struct PredictorChooser: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]
    /// Chooses the variables of the model's second part.
    var isSecond = false

    var body: some View {
        let suitable = variables.filter(draft.isAvailable)
        let chosen = isSecond ? draft.secondPredictors : draft.predictors
        VStack(spacing: 0) {
            ForEach(suitable) { variable in
                PredictorRow(
                    variable: variable, isSelected: chosen.contains(variable.id),
                    reference: draft.reference(of: variable), toggle: { isSecond ? draft.toggleSecond(variable) : draft.toggle(variable) },
                    setReference: { draft.references[variable.id] = $0 })
                if variable.id != suitable.last?.id { Divider() }
            }
        }
    }
}

struct PredictorRow: View {
    let variable: Variable
    let isSelected: Bool
    let reference: String?
    let toggle: @MainActor () -> Void
    let setReference: @MainActor (String) -> Void

    var body: some View {
        let column = variable.column
        HStack(spacing: 10) {
            Toggle(isOn: Binding(get: { isSelected }, set: { _ in toggle() })) {
                HStack(spacing: 8) {
                    Image(systemName: column.kind.symbol).foregroundStyle(column.kind.color).frame(width: 18)
                        .accessibilityHidden(true)
                    Text(column.name)
                    if column.hints.contains(.looksLikeIdentifier) {
                        Text("Looks like an ID").font(.note).foregroundStyle(.orange)
                    }
                    if column.missingCount > 0 {
                        Text("\(column.missingCount.formatted()) missing").font(.note).foregroundStyle(.secondary)
                    }
                }
            }
            .toggleStyle(.checkbox)
            Spacer()
            if isSelected, let reference {
                Picker("Compare with", selection: Binding(get: { reference }, set: setReference)) {
                    ForEach(column.levels, id: \.self) { Text($0).tag($0) }
                }
                .controlSize(.small)
                .fixedSize()
                .help("The reference category. Every other category's effect is measured against it.")
            }
        }
        .frame(minHeight: 34)
    }
}

struct FitBar: View {
    let title: LocalizedStringKey
    let isReady: Bool
    /// What will be fitted.
    let summary: String?
    let hint: LocalizedStringResource
    let error: String?
    let model: AppModel
    /// Shown while fitting, for a model that does not tell how far it has come.
    var activity: LocalizedStringKey?
    let fit: () -> Void
    let stop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.isFitting {
                if let activity { HStack(spacing: 10) { ProgressView().controlSize(.small); Text(activity) } } else { FittingView(model: model) }
            }
            bar
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(.bar)
    }

    private var bar: some View {
        HStack(spacing: 14) {
            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.primary, .orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                    // Without a least width the message is also measured one word per line, and
                    // that height pushes the whole window's content out of place.
                    .frame(minWidth: 360, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    if let summary { Text(summary).fontWeight(.medium).lineLimit(2).help(summary) }
                    Text(hint).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer()
            if model.isFitting {
                Button("Stop", systemImage: "stop.fill", action: stop)
                    .controlSize(.large)
                    .keyboardShortcut(.cancelAction)
            } else {
                Button(title, action: fit)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(!isReady)
            }
        }
    }
}
