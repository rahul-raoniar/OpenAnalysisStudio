import OASModels
import SwiftUI

struct ResultsScreen: View {
    @Bindable var model: AppModel

    var body: some View {
        if let result = model.result {
            ResultView(model: model, result: result).id(result.id).navigationTitle("Results")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        let entry = model.entry(of: .model(result)), name = entry.name
                        ExportMenu(name: name, isExample: model.file?.isExample == true, tables: { ResultTables.all(result.fit, name: name) }, document: { ReportDocument(result, name: name) },
                                   saveModel: { model.save([entry]) })
                    }
                    if model.comparison != nil {
                        ToolbarItem(placement: .navigation) {
                            Button("Back to Comparison", systemImage: "chevron.left") { model.open(ModelResult?.none) }
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
        } else if let report = model.seriesReport {
            SeriesResultView(model: model, report: report).id(report.id).navigationTitle("Results")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        let entry = model.entry(of: .series(report)), name = entry.name
                        ExportMenu(name: name, isExample: model.file?.isExample == true, tables: { report.tables }, document: { ReportDocument(report, name: name) }, saveModel: { model.save([entry]) })
                    }
                    if model.seriesComparison != nil {
                        ToolbarItem(placement: .navigation) {
                            Button("Back to Comparison", systemImage: "chevron.left") { model.open(SeriesReport?.none) }
                                .labelStyle(.titleAndIcon)
                        }
                    }
                }
        } else if let comparison = model.comparison {
            ComparisonView(comparison: comparison, open: model.open, criterion: $model.criterion).navigationTitle("Results")
        } else if let comparison = model.seriesComparison {
            SeriesComparisonView(comparison: comparison, open: model.open).navigationTitle("Results")
        } else {
            ContentUnavailableView {
                Label("No results yet", systemImage: "chart.bar.xaxis")
            } description: {
                Text("Fit a model and its results appear here.")
            } actions: {
                Button("Go to Model") { model.step = .model }
            }
            .navigationTitle("Results")
        }
    }
}

struct ResultView: View {
    let model: AppModel
    let result: ModelResult
    @State private var section = ResultSection.coefficients
    @State private var stability = StabilityCard.Status.notAsked
    @State private var effectDesign = MarginalEffectDesign()

    var body: some View {
        let fit = result.fit
        let sections = ResultSection.allCases.filter { section in
            switch section {
            case .effects: !fit.marginalEffects.isEmpty
            // The form asks for one value of each column, which means little for the columns of a comparison of two groups.
            case .prediction: fit.beforeAfter == nil
            default: true
            }
        }
        let shown = sections.contains(section) ? section : .coefficients
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ResultHeader(fit: fit)
                if let problem = PoissonFit(fit) { PoissonFitNote(model: model, result: result, problem: problem) }
                if MoreDrawsRow.isNeeded(fit) { MoreDrawsRow(model: model, result: result) }
                FitStatistics(fit: fit)
                Picker("Section", selection: $section) {
                    ForEach(sections, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                switch shown {
                case .coefficients:
                    if let result = fit.beforeAfter { BeforeAfterResultCards(fit: fit, result: result) }
                    PlainSummary(fit: fit)
                    CoefficientTable(fit: fit)
                    if fit.specification.effects == .randomParameters {
                        StabilityCard(fit: fit, status: $stability)
                        if case .done(let check) = stability, !check.isStable, !MoreDrawsRow.isNeeded(fit) { MoreDrawsRow(model: model, result: result) }
                    }
                case .tests: TestTable(fit: fit)
                case .effects:
                    MarginalEffectCard(fit: fit, design: $effectDesign)
                    MarginalEffectTable(fit: fit)
                case .plots: PlotGrid(result: result)
                case .prediction: PredictionForm(fit: fit)
                }
            }
            .largeText()
            .frame(maxWidth: 1000)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }
}

struct ResultHeader: View {
    let fit: FittedModel

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(fit.family.title).font(.title.weight(.semibold))
            Group {
                if fit.family.isBinary, let event = fit.specification.event {
                    Text("Probability that \(fit.outcomeName) = \(event)")
                } else {
                    Text("Outcome: \(fit.outcomeName)")
                }
            }
            .font(.title3).foregroundStyle(.secondary)
            RandomEffectsNote(fit: fit)
            RandomParametersNote(fit: fit)
            if let exposure = fit.design.exposureName {
                Label("Counts per unit of \(exposure).", systemImage: "info.circle").foregroundStyle(.secondary)
            }
            if let events = fit.design.events {
                Label("\(events.count { $0 == 1 }) durations ended and \(events.count { $0 == 0 }) were censored.",
                      systemImage: "info.circle").foregroundStyle(.secondary)
            }
            if fit.design.droppedRows > 0 {
                Label("\(fit.design.droppedRows.formatted()) rows with missing values were left out.", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            }
            ForEach(fit.design.notes, id: \.self) {
                Label($0, systemImage: "info.circle").foregroundStyle(.secondary)
            }
        }
        .textSelection(.enabled)
    }
}

extension FitStatistics: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 116), spacing: 10)], spacing: 10) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.value).font(.title3.weight(.semibold)).monospacedDigit()
                    Text(LocalizedStringKey(item.id)).font(.note).foregroundStyle(.secondary)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.background.secondary, in: .rect(cornerRadius: 12))
                .help(item.help)
                .accessibilityElement(children: .combine)
            }
        }
        .textSelection(.enabled)
    }
}

/// A plain results table: names on the left, numbers right-aligned.
extension EnvironmentValues {
    /// Set on screens whose text is larger than usual.
    @Entry var isLargeText = false
}

extension Font {
    /// Notes and explanations below the text they belong to.
    static let note = Font.system(size: 13)
}

/// Explanations that not everyone needs, behind one line. Warnings never belong here.
struct MoreAbout<Content: View>: View {
    var title: LocalizedStringKey = "More about this table"
    @ViewBuilder let content: Content
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(.snappy) { isOpen.toggle() } } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).rotationEffect(.degrees(isOpen ? 90 : 0)).accessibilityHidden(true)
                    Text(title)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).foregroundStyle(.tint)
            .accessibilityValue(isOpen ? Text("Open") : Text("Closed"))
            if isOpen {
                VStack(alignment: .leading, spacing: 8) { content }
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
        }
        .font(.note)
    }
}

extension View {
    func largeText() -> some View { font(.system(size: 15)).controlSize(.large).environment(\.isLargeText, true) }
}

struct NumberTable: View {
    struct Row: Identifiable {
        let id: Int
        let name: String
        var detail: String?
        let values: [String]
        var isSignificant = false
    }

    @Environment(\.isLargeText) private var isLarge
    var name: LocalizedStringResource = "Variable"
    let headers: [LocalizedStringResource]
    let rows: [Row]

    var body: some View {
        // In a narrow window, smaller text and gaps keep words in one piece.
        ViewThatFits(in: .horizontal) {
            table(spacing: 22, isCompact: false)
            table(spacing: 12, isCompact: true)
        }
        .textSelection(.enabled)
        .preference(key: CopyableTables.self, value: [TableText(
            headers: [String(localized: name)] + headers.map { String(localized: $0) },
            rows: rows.map { row in [row.name + (row.detail.map { " (\($0))" } ?? "")] + row.values })])
    }

    private func table(spacing: CGFloat, isCompact: Bool) -> some View {
        Grid(alignment: .trailing, horizontalSpacing: spacing, verticalSpacing: 0) {
            GridRow {
                Text(name).gridColumnAlignment(.leading)
                ForEach(headers.indices, id: \.self) { Text(headers[$0]) }
            }
            .font(isLarge && !isCompact ? .system(size: 14, weight: .semibold) : .note.weight(.semibold)).foregroundStyle(.secondary)
            .padding(.bottom, 8)
            ForEach(rows) { row in
                Divider().gridCellUnsizedAxes(.horizontal)
                GridRow {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(row.name)
                        if let detail = row.detail {
                            Text(detail).font(.note).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ForEach(row.values.indices, id: \.self) { Text(row.values[$0]).monospacedDigit().fixedSize() }
                }
                .fontWeight(row.isSignificant ? .medium : .regular)
                .padding(.vertical, 7)
            }
        }
        .font(isCompact ? .system(size: 13) : nil)
    }
}

extension NumberTable.Row {
    init(_ e: Estimate, values: [String]) {
        self.init(id: e.id, name: e.level.map { "\(e.variable): \($0)" } ?? e.variable,
                  detail: e.reference.map { String(localized: "compared with \($0)") },
                  values: values, isSignificant: e.pValue < 0.05)
    }
}

/// What the standard errors allow for, and when there are too few groups of related rows for them.
struct ClusterNote: View {
    let fit: FittedModel

    var body: some View {
        if let line = fit.clusterLine {
            Text(line).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach(fit.clusterWarningTexts, id: \.self) { text in
                Label { Text(text).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange) }.font(.note)
            }
        }
    }
}

/// How to read coefficients when a variable is in an interaction.
struct InteractionNote: View {
    let hasRatios: Bool

    var body: some View {
        Text("A row with × says how much the coefficient of one variable changes with the other. The coefficient of a variable in an interaction holds only where the other variable is 0 or at its reference category. For its effect over all rows, see the average marginal effects.")
            .font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        if hasRatios { Text("The ratio in a row with × is a ratio of two ratios.").font(.note).foregroundStyle(.secondary) }
    }
}

struct CoefficientTable: View {
    let fit: FittedModel

    var body: some View {
        let ratio = fit.family.ratioName, hasIntercepts = fit.specification.effects == .mixed
        // Counts and durations have the same ratio within a group and over all groups.
        let isOnlyWithin = hasIntercepts && (fit.family.isBinary || fit.family.isOrdered || fit.family.isMultinomial)
        ForEach(EstimateGroup.split(fit.shownCoefficients)) { group in
            let slopes = fit.randomSlopes.map(\.name) + fit.categoryEffects.filter { $0.category == group.category }.compactMap(\.variable)
            Card(title: group.category.map { "\($0), compared with \(fit.design.categories[0])" } ?? "Coefficients") {
                NumberTable(
                    headers: ["Coefficient", "Std. error", fit.inferenceDF != nil ? "t" : "z", "p-value", "95% low", "95% high"]
                        + (ratio.map { [!isOnlyWithin ? $0 : fit.family.isMultinomial ? "Relative risk ratio within group" : "Odds ratio within group"] } ?? []),
                    rows: group.estimates.map { e in
                        .init(e, values: [Format.number(e.value), Format.number(e.standardError),
                                          Format.statistic(e.statistic), Format.p(e.pValue),
                                          Format.number(e.lower), Format.number(e.upper)]
                              + (ratio == nil ? [] : [e.isConstant ? "" : Format.ratio(exp(e.value))]))
                    })
                Text("Rows with p below 0.05 are in heavier type.").font(.note).foregroundStyle(.secondary)
                ClusterNote(fit: fit)
                if let note = fit.unitLevelNote { Text(note).font(.note).foregroundStyle(.secondary) }
                if !fit.design.products.isEmpty { InteractionNote(hasRatios: ratio != nil) }
                let random = fit.randomCoefficients.filter { c in group.estimates.contains { $0.id == (fit.family.isOrdered ? c.id - 1 : c.id) } }
                if let note = fit.family.coefficientNote, fit.family.isNoteForReading { Text(note).font(.note).foregroundStyle(.secondary) }
                let hidden = fit.family.isNoteForReading ? nil : fit.family.coefficientNote
                if !slopes.isEmpty || hasIntercepts || !random.isEmpty || hidden != nil {
                    MoreAbout {
                        if !slopes.isEmpty {
                            Text("The coefficient of \(slopes.formatted(.list(type: .and))) is the average over the groups; each group has its own.")
                        }
                        if hasIntercepts {
                            Text(isOnlyWithin
                                 ? slopes.isEmpty && !fit.family.isMultinomial ? "These compare rows of the same group. Over all groups together the effects are smaller; the marginal effects show those."
                                    : "These compare rows of the same group. Over all groups together the effects are usually smaller; the marginal effects show those."
                                 : slopes.isEmpty ? "The ratios hold for rows of the same group and for all groups together."
                                 : "The ratios of the other variables hold for rows of the same group and for all groups together.")
                        }
                        if !random.isEmpty {
                            Text("For \(random.map(\.name).formatted(.list(type: .and))), the table shows the mean of the distribution.\(ratio == nil ? "" : " A ratio there belongs to a row with the mean coefficient; it is not the average ratio.")")
                            if random.contains(where: \.distribution.isLognormal) { Text("A lognormal coefficient cannot be 0, so it has no z or p-value.") }
                        }
                        if let hidden { Text(hidden) }
                    }
                }
            }
        }
        if !fit.secondCoefficients.isEmpty { SecondPartTable(fit: fit) }
        if !fit.randomCoefficients.isEmpty { RandomParameterTable(fit: fit) }
        if !fit.extraParameters.isEmpty { ExtraParameterTable(fit: fit) }
        if !fit.randomSlopes.isEmpty { RandomSlopeTable(fit: fit) }
        if !fit.zeroRandomSlopes.isEmpty { RandomSlopeTable(fit: fit, isForZeros: true) }
        if !fit.categoryEffects.isEmpty { CategoryEffectTable(fit: fit) }
    }
}

/// Coefficients of the chance of an extra zero, or of the dispersion.
struct SecondPartTable: View {
    let fit: FittedModel
    private var hasGroups: Bool { fit.specification.hasRandomZeroIntercept || !fit.zeroRandomSlopes.isEmpty }

    var body: some View {
        Card(title: fit.family.isZeroInflated ? "Chance of an extra zero" : "Dispersion (log ν)") {
            NumberTable(
                headers: ["Coefficient", "Std. error", "z", "p-value", "95% low", "95% high",
                          hasGroups ? "Odds ratio within group" : fit.family.isZeroInflated ? "Odds ratio" : "Ratio of ν"],
                rows: fit.secondCoefficients.map { e in
                    .init(e, values: [Format.number(e.value), Format.number(e.standardError),
                                      Format.statistic(e.statistic), Format.p(e.pValue),
                                      Format.number(e.lower), Format.number(e.upper),
                                      e.isConstant ? "" : Format.ratio(exp(e.value))])
                })
            Text(fit.family.isZeroInflated
                 ? "A positive coefficient makes an extra zero more likely, which lowers the expected count."
                 : "A positive coefficient means counts vary less around their expected value. Software that reports 1/ν, such as R's glmmTMB, shows the opposite signs.")
                .font(.note).foregroundStyle(.secondary)
            if !fit.zeroRandomSlopes.isEmpty {
                Text("The coefficient of \(fit.zeroRandomSlopes.map(\.name).formatted(.list(type: .and))) is the average over the groups; each group has its own.")
                    .font(.note).foregroundStyle(.secondary)
            }
            if hasGroups {
                Text("These compare rows of the same group. Over all groups together the odds ratios are closer to 1.").font(.note).foregroundStyle(.secondary)
            }
        }
    }
}

extension ExtraParameterTable: View {
    var body: some View {
        Card(title: fit.family.isOrdered && fit.specification.effects == .none ? "Cut-points" : "Other parameters") {
            NumberTable(
                headers: ["Estimate", "Std. error", "95% low", "95% high"],
                rows: fit.extraParameters.enumerated().map { i, e in
                    .init(id: i, name: fit.randomSlopes.isEmpty || fit.family.isZeroInflated || e.kind != .groupDeviation ? fit.title(e)
                          : String(localized: "Std. deviation of the intercept"), values: [e.value, e.standardError, e.lower, e.upper].map(Format.number))
                })
            if let note { Text(note).font(.note).foregroundStyle(.secondary) }
            if fit.extraParameters.contains(where: { switch $0.kind { case .correlation, .extraZeroCorrelation: abs($0.value) > 0.95; default: false } }) {
                Label("A correlation this close to 1 or −1 means the data can hardly tell the random effects apart. Try independent random effects, or leave one out.",
                      systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
            let hasGroups = fit.specification.effects == .mixed || !fit.randomSlopes.isEmpty
            if !fit.randomCoefficients.isEmpty || hasGroups || fit.correlationTest != nil && fit.categoryEffects.isEmpty {
                MoreAbout {
                    if !fit.randomCoefficients.isEmpty {
                        Text("The standard deviations show how much the coefficients differ, on the scale of the coefficients. Their intervals never include 0. The Tests section shows whether each is needed.")
                    }
                    if fit.correlationTest != nil, fit.categoryEffects.isEmpty {
                        Text(fit.randomCoefficients.contains(where: \.distribution.isLognormal)
                             ? "A positive correlation means that a high coefficient of one tends to go with a high coefficient of the other. For lognormal coefficients there is also the correlation of the logarithms, which is the one the model estimates; a normal coefficient enters it unchanged."
                             : "A positive correlation means that a high coefficient of one tends to go with a high coefficient of the other.")
                    }
                    if hasGroups { Text(groupNote) }
                }
            }
        }
    }
}

/// How the effects that differ between groups spread over them.
struct RandomSlopeTable: View {
    let fit: FittedModel
    var isForZeros = false

    var body: some View {
        Card(title: isForZeros ? "Effects on the extra zeros that differ between groups" : fit.family.isZeroInflated ? "Effects on the expected count that differ between groups" : "Effects that differ between groups") {
            NumberTable(
                headers: ["Average", "Std. deviation", "95% of groups from", "to", "Above 0"],
                rows: (isForZeros ? fit.zeroRandomSlopes : fit.randomSlopes).map { s in
                    .init(id: s.id, name: s.name, values: [
                        Format.number(s.mean), Format.number(s.deviation), Format.number(s.mean - 1.96 * s.deviation),
                        Format.number(s.mean + 1.96 * s.deviation), Format.percent(s.sharePositive),
                    ])
                })
            MoreAbout {
                Text("The model assumes that the effect has a normal distribution over the groups. The range covers the groups' own effects, and is not a confidence interval. “Above 0” is the share of groups in which the effect is positive.")
            }
        }
    }
}

extension TestTable: View {
    var body: some View {
        let isF = fit.inferenceDF != nil, isClustered = fit.design.clusterCount != nil
        if let test = fit.overallTest {
            Card(title: "Whole model") {
                Text(isF
                     ? "F(\(test.df), \(test.residualDF ?? 0)) = \(Format.statistic(test.statistic)), p \(pText(test.pValue))"
                     : test.reference == .unknown ? "Likelihood ratio χ² = \(Format.statistic(test.statistic)), no p-value"
                     : "Likelihood ratio χ²(\(test.df)) = \(Format.statistic(test.statistic)), p \(pText(test.pValue))")
                    .monospacedDigit().textSelection(.enabled)
                Text(isClustered ? "Tests whether all coefficients but the constant are 0." : "Compared with the same model without explanatory variables.").font(.note).foregroundStyle(.secondary)
                referenceNote(test)
            }
        } else if let count = fit.design.clusterCount, !fit.diagnostics.isEmpty {
            Card(title: "Whole model") {
                Text("There is no test of the whole model, because there are too few groups of related rows for it (\(count)).").fixedSize(horizontal: false, vertical: true)
            }
        }
        if let test = fit.extraTest {
            let words = extraWords
            Card(title: words.title) {
                Text(test.reference == .upperBound && test.pValue >= 0.001
                     ? "Likelihood ratio χ² = \(Format.statistic(test.statistic)), p at most \(Format.p(test.pValue))"
                     : "Likelihood ratio χ² = \(Format.statistic(test.statistic)), p \(pText(test.pValue))")
                    .monospacedDigit().textSelection(.enabled)
                Text(words.note)
                    .font(.note).foregroundStyle(.secondary)
                referenceNote(test)
            }
        }
        if let test = fit.correlationTest {
            let hasGroups = !fit.categoryEffects.isEmpty
            Card(title: hasGroups ? "Are the random effects correlated?" : "Are the random parameters correlated?") {
                Text("Likelihood ratio χ²(\(test.df)) = \(Format.statistic(test.statistic)), p \(pText(test.pValue))").monospacedDigit().textSelection(.enabled)
                Text(hasGroups ? "Compared with the same model with independent random effects. A small p-value favours correlated ones."
                     : "Compared with the same model with independent random parameters. A small p-value favours correlated ones.")
                    .font(.note).foregroundStyle(.secondary)
            }
        }
        if !fit.slopeTests.isEmpty || !fit.zeroSlopeTests.isEmpty || fit.randomConstantTest != nil {
            Card(title: isRandomParameters ? "Does the coefficient differ?" : "Does the effect differ between groups?") {
                NumberTable(
                    headers: ["LR χ²", "p-value"],
                    rows: ([(id: -1, name: String(localized: "Constant"), test: fit.randomConstantTest)]
                           + fit.diagnostics.map { (id: $0.id, name: fit.family.isZeroInflated && !isRandomParameters ? String(localized: "\($0.name), expected count") : $0.name, test: fit.slopeTests[$0.id]) }
                           + fit.secondDiagnostics.map { (id: -2 - $0.id, name: String(localized: "\($0.name), extra zeros"), test: fit.zeroSlopeTests[$0.id]) }).compactMap { d in
                        d.test.map { test in
                            .init(id: d.id, name: d.name, values: [
                                Format.statistic(test.statistic), test.reference == .upperBound && test.pValue >= 0.001 ? "at most \(Format.p(test.pValue))" : Format.p(test.pValue),
                            ], isSignificant: test.pValue < 0.05)
                        }
                    })
                Text(isRandomParameters ? "Each test compares the model with one where that coefficient\(fit.family.isMultinomial ? ", in every outcome category," : "") is the same for everyone. A small p-value favours the random parameter."
                     : "Each test compares the model with one where that variable has the same effect in every group. A small p-value favours the random slope.")
                    .font(.note).foregroundStyle(.secondary)
                if (Array(fit.slopeTests.values) + Array(fit.zeroSlopeTests.values) + [fit.randomConstantTest].compactMap { $0 }).contains(where: { $0.reference == .upperBound }) { Text(boundNote).font(.note).foregroundStyle(.secondary) }
            }
        }
        if let test = fit.interceptTests[.cmpDispersion] {
            Card(title: fit.family == .cmp ? isRandomParameters ? "Does the variation differ from Poisson?" : "Does the variation within groups differ from Poisson?" : "Does the dispersion vary?") {
                NumberTable(
                    headers: ["LR χ²", "p-value"],
                    rows: [.init(id: 0, name: String(localized: "Dispersion"), values: [Format.statistic(test.statistic), Format.p(test.pValue)], isSignificant: test.pValue < 0.05)])
                Text(fit.family == .cmp ? "Compared with a Poisson model with the same random \(isRandomParameters ? "parameters" : "effects"). A small p-value favours CMP."
                     : "Compared with a CMP model with the same random \(isRandomParameters ? "parameters" : "effects") and one dispersion for every row. A small p-value favours the heterogeneous model.")
                    .font(.note).foregroundStyle(.secondary)
            }
        } else if !fit.interceptTests.isEmpty {
            Card(title: "Does each part differ between groups?") {
                NumberTable(
                    headers: ["LR χ²", "p-value"],
                    rows: fit.extraParameters.enumerated().compactMap { i, parameter in
                        fit.interceptTests[parameter.kind].map { test in
                            .init(id: i, name: parameter.kind == .groupDeviation ? String(localized: "Expected count") : String(localized: "Chance of an extra zero"),
                                  values: [Format.statistic(test.statistic), Format.p(test.pValue)], isSignificant: test.pValue < 0.05)
                        }
                    })
                Text("Each test compares the model with one where only the other part differs between groups. A small p-value favours that random intercept.")
                    .font(.note).foregroundStyle(.secondary)
            }
        }
        if !fit.categoryEffects.isEmpty {
            Card(title: "Does each differ between groups?") {
                NumberTable(
                    headers: ["LR χ²", "p-value"],
                    rows: fit.categoryEffects.compactMap { e in
                        e.test.map { test in
                            .init(id: e.id, name: e.name, values: [
                                Format.statistic(test.statistic), test.reference == .upperBound && test.pValue >= 0.001 ? "at most \(Format.p(test.pValue))" : Format.p(test.pValue),
                            ], isSignificant: test.pValue < 0.05)
                        }
                    })
                Text("Each test compares the model with one where that intercept or effect is the same in every group. A small p-value favours the random effect.")
                    .font(.note).foregroundStyle(.secondary)
            }
        }
        if let check = fit.assumption { AssumptionCard(check: check, categories: fit.design.categories) }
        Card(title: "Each variable") {
            NumberTable(
                headers: [isF ? "F" : "LR χ²", "df", "p-value", "VIF"],
                rows: fit.diagnostics.map { d in
                    .init(id: d.id, name: d.testName, values: [
                        Format.statistic(d.test.statistic), "\(d.test.df)", Format.p(d.test.pValue),
                        d.vif.map(Format.number) ?? "–",
                    ], isSignificant: d.test.pValue < 0.05)
                })
            if !fit.secondDiagnostics.isEmpty {
                Text(fit.family.isZeroInflated ? "For the extra zeros" : "For the dispersion").font(.headline).padding(.top, 8)
                NumberTable(
                    headers: ["LR χ²", "df", "p-value"],
                    rows: fit.secondDiagnostics.map { d in
                        .init(id: d.id, name: d.name, values: [
                            Format.statistic(d.test.statistic), "\(d.test.df)", Format.p(d.test.pValue),
                        ], isSignificant: d.test.pValue < 0.05)
                    })
            }
            if fit.diagnostics.contains(where: { !$0.isAvailable && $0.test.kind == .f }) {
                Text("A dash means that there are too few groups of related rows for that test.").font(.note).foregroundStyle(.secondary)
            }
            Text("A small p-value means the variable improves the model. A VIF above 5 to 10 means it overlaps a lot with the others.").font(.note).foregroundStyle(.secondary)
            MoreAbout {
                if isClustered { Text("With related rows, each test asks whether the coefficients of the variable are all 0 (a Wald test), because models can no longer be compared by their likelihood.") }
                Text("Each test compares the model with and without that variable, all its categories together. VIF shows overlap with the other variables: 1 means none. For variables with several categories it is GVIF^(1/df).")
                if !fit.design.products.isEmpty {
                    Text("A variable in an interaction is tested together with it, because a test of its coefficient alone would depend on where the other variable is 0. These have no VIF, because a product always overlaps with its variables.")
                }
                if fit.diagnostics.contains(where: { $0.test.reference == .unknown && $0.isAvailable }) {
                    Text("A lognormal coefficient is never 0, so its test has no known distribution and no p-value.")
                }
                if fit.categoryEffects.contains(where: { $0.variable != nil }) {
                    Text("For a variable with a random effect, the test removes its coefficients, its random effects and their correlations.")
                }
                if !fit.slopeTests.isEmpty || !fit.zeroSlopeTests.isEmpty {
                    Text(isRandomParameters ? "For a variable with a random coefficient, the test removes its mean and its standard deviation. Both are counted in df."
                         : "For a variable with a random slope, the test removes its coefficient, its random slope and their correlations. Both variances and correlations are counted in df.")
                }
            }
        }
    }

    @ViewBuilder private func referenceNote(_ test: SignificanceTest) -> some View {
        if test.reference == .upperBound { Text(boundNote).font(.note).foregroundStyle(.secondary) }
        if test.reference == .unknown {
            Text("The model has a lognormal coefficient, which is never 0, so the distribution of this statistic is not known.").font(.note).foregroundStyle(.secondary)
        }
    }
}

extension AssumptionCard: View {
    var body: some View {
        Card(title: isCox ? "Do the hazard ratios stay the same over time?" : "Is each effect the same at every step of the scale?") {
            NumberTable(
                headers: ["χ²", "df", "p-value"],
                rows: [.init(id: -1, name: String(localized: "All together"), values: values(check.overall), isSignificant: check.overall.pValue < 0.05)]
                    + check.variables.map { .init(id: $0.id, name: $0.name, values: values($0.test), isSignificant: $0.test.pValue < 0.05) })
            Text(verdict).fixedSize(horizontal: false, vertical: true)
            if !check.steps.isEmpty {
                Text("Coefficients at each step").font(.headline).padding(.top, 8)
                NumberTable(headers: categories.dropFirst().map { "≥ \($0)" }, rows: check.steps.map { .init(id: $0.id, name: $0.name, values: $0.values.map(Format.number)) })
            }
            MoreAbout {
                Text(isCox ? "This is the proportional hazards test of Grambsch and Therneau. It asks whether the effect of a variable grows or shrinks as more durations have ended. With many rows even a small change gives a small p-value."
                     : "This is the test of parallel lines of Brant. It compares separate models, one for each step: \(categories.count > 1 ? categories[1] : "") or higher against lower, and so on. If the assumption holds, the coefficients of a row are about equal. With many rows even a small difference gives a small p-value.")
            }
        }
    }
}

struct MarginalEffectTable: View {
    let fit: FittedModel

    var body: some View {
        ForEach(EstimateGroup.split(fit.marginalEffects)) { group in
            Card(title: group.category.map { "Average marginal effects on the probability of \($0)" } ?? "Average marginal effects") {
                NumberTable(
                    headers: ["Effect", "Std. error", fit.inferenceDF != nil ? "t" : "z", "p-value", "95% low", "95% high"],
                    rows: group.estimates.map { e in
                        .init(e, values: [Format.number(e.value), Format.number(e.standardError),
                                          Format.statistic(e.statistic), Format.p(e.pValue),
                                          Format.number(e.lower), Format.number(e.upper)])
                    })
            }
        }
        if fit.specification.effects == .mixed {
            Text("Averaged over the random effects, so they describe all groups together.").font(.note).foregroundStyle(.secondary)
        }
        if fit.specification.effects == .randomParameters {
            Text("Averaged over the draws of the random parameters, so they describe the whole population.").font(.note).foregroundStyle(.secondary)
        }
        if !fit.design.products.isEmpty {
            Text("A row with × is the interaction on this scale: how much the average effect of one variable changes with the other, per unit or compared with the reference category. In a model that is not linear this is not the coefficient of the product, and it can even have the other sign.")
                .font(.note).foregroundStyle(.secondary)
        }
        Text(fit.family == .linear
             ? "The average change in the outcome: per one-unit increase for a numeric variable, or from the reference category to the one shown."
             : fit.family.isCount
             ? "The average change in the expected count, at each row's own exposure: per one-unit increase for a numeric variable, or from the reference category to the one shown."
             : "The average change in probability: per one-unit increase for a numeric variable, or from the reference category to the one shown. 0.05 means 5 percentage points.")
            .font(.note).foregroundStyle(.secondary)
    }
}

extension RandomEffectsNote: View {
    var body: some View {
        if fit.specification.effects == .mixed || !fit.randomSlopes.isEmpty, let name = fit.design.groupVariable {
            let sizes = fit.design.groupSizes
            let least = sizes.min() ?? 0, most = sizes.max() ?? 0
            Label(least == most ? "\(effects) for each of the \(sizes.count.formatted()) groups of \(name), which have \(most) rows each."
                  : "\(effects) for each of the \(sizes.count.formatted()) groups of \(name), which have \(least) to \(most) rows.",
                  systemImage: "square.stack.3d.up").foregroundStyle(.secondary)
            ForEach((fit.design.terms + (fit.design.second?.terms ?? []).filter { term in !fit.design.terms.contains { $0.id == term.id } }).filter { fit.design.groupsWithVariation[$0.id].map { $0 < 20 } ?? false }, id: \.id) { term in
                let varying = fit.design.groupsWithVariation[term.id]!
                warning(varying == 0
                        ? "\(term.name) never varies within a group, so its random slope is poorly identified: it rests only on the assumed normal distribution."
                        : "\(term.name) varies within only \(varying) groups, so its random slope is uncertain.")
            }
            if !fit.randomSlopes.isEmpty || !fit.zeroRandomSlopes.isEmpty || !fit.categoryEffects.isEmpty, (sizes.max() ?? 0) <= randomCount {
                warning("No group has more rows than random effects, so the random effects are hard to tell apart.")
            }
            if !fit.randomSlopes.isEmpty && !fit.specification.hasRandomIntercept || !fit.zeroRandomSlopes.isEmpty && !fit.specification.hasRandomZeroIntercept {
                warning("Without a random intercept, all groups are assumed to be equal where the variables with random slopes are 0.")
            }
            ForEach(fit.randomSlopes.filter { $0.size < 0.01 }) { slope in
                warning("The effect of \(slope.name) hardly differs between groups. A simpler model without its random slope would do.")
            }
            ForEach(fit.zeroRandomSlopes.filter { $0.size < 0.01 }) { slope in
                warning("The effect of \(slope.name) on the extra zeros hardly differs between groups. A simpler model without its random slope would do.")
            }
            // The simulation study in Docs/Maths.md, section 15.
            if !fit.zeroRandomSlopes.isEmpty, sizes.count < 50 {
                warning("Random slopes of the extra zeros need 50 or more groups to be reliable, because the data do not say which zeros are extra ones.")
            }
            CategoryEffectNotes(fit: fit)
            if fit.warnings.contains(.severalMaxima) {
                warning(fit.family.isCMP ? "The search found more than one solution, and this is the one that fits best. Compare the results with a simpler model."
                        : "The search found more than one solution, and this is the one that fits best. Data often say little about whether a zero is an extra zero or just a low count. Compare the results with a simpler model.")
            }
            // The simulation study in Validation covers 8 groups.
            if sizes.count < 20 {
                Label("With this few groups, the difference between them tends to be underestimated, and the standard errors of variables that are constant within a group are too small.",
                      systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
        }
    }

    private func warning(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
    }
}
