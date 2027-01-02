import OASData
import OASModels
import SwiftUI

/// The choices of a time series model on the Model screen, below the choice of the model itself.
struct SeriesCards: View {
    @Binding var draft: SeriesDraft
    let kind: SeriesKind
    let variables: [Variable]
    let preview: Result<SeriesData, SeriesProblem>?
    @Binding var help: HelpState
    @Environment(\.openWindow) private var openWindow

    private var data: SeriesData? { if case .success(let d) = preview { d } else { nil } }

    var body: some View {
        Card(title: "Outcome") { outcome }
        Card(title: "Time") { SeriesTime(draft: $draft, variables: variables, data: data, problem: problem) }
        if kind == .interrupted {
            Card(title: "What was introduced, and when") { InterventionSettings(draft: $draft, data: data) }
            Card(title: "Comparison series (optional)") { comparison }
        }
        if kind.takesPredictors { Card(title: kind.isSystem ? "Other series" : kind.needsPredictors ? "Explanatory variables" : "Explanatory variables (optional)") { predictors } }
        Card(title: "Model settings") {
            HStack(alignment: .firstTextBaseline) {
                Text(kind.use).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button("Guide", systemImage: "questionmark.circle") {
                    help.show(.series(kind))
                    openWindow(id: HelpWindow.id)
                }
                .buttonStyle(.borderless)
            }
            SeriesSettings(draft: $draft, kind: kind, variables: variables, data: data)
        }
        if kind.forecasts { Card(title: "Forecast") { SeriesAhead(draft: $draft, kind: kind, data: data) } }
    }

    private var problem: SeriesProblem? { if case .failure(let p) = preview { p } else { nil } }

    private var numeric: [Variable] { variables.filter { $0.column.kind == .numeric && $0.id != draft.time } }

    @ViewBuilder private var outcome: some View {
        if numeric.isEmpty {
            Text("This sheet has no numeric variable. If one should be numeric, change its type on the Data Types screen.").foregroundStyle(.secondary)
        } else {
            Picker("Variable", selection: Binding { draft.value } set: { draft.value = $0; draft.makeSuitable(variables) }) {
                Text("Choose…").tag(Int?.none)
                ForEach(numeric) { Text(verbatim: $0.column.name).tag(Int?.some($0.id)) }
            }
            .fixedSize()
            if let data {
                ForecastPlot(data: data)
                let n = data.values.count, r = SeriesCorrelation.autocorrelations(data.values, lags: SeriesReport.lags(n, data.suggestedSeason ?? 1))
                if !r.isEmpty {
                    DisclosureGroup("Autocorrelations of the series") {
                        HStack(spacing: 18) {
                            CorrelationPlot(values: r, count: n, y: "Autocorrelation")
                            CorrelationPlot(values: SeriesCorrelation.partial(r), count: n, y: "Partial autocorrelation")
                        }
                        .padding(.top, 8)
                    }
                }
            }
        }
    }

    @ViewBuilder private var comparison: some View {
        Text("A similar series without the change, such as another region. What both have in common is then not counted as an effect. It must have the same unit and the same times.").font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        Picker("Series without the change", selection: Binding { draft.comparison } set: { draft.comparison = $0; draft.makeSuitable(variables) }) {
            Text("None").tag(Int?.none)
            ForEach(numeric.filter { $0.id != draft.value }) { Text(verbatim: $0.column.name).tag(Int?.some($0.id)) }
        }
        .fixedSize()
    }

    @ViewBuilder private var predictors: some View {
        let suitable = numeric.filter { $0.id != draft.value && (kind != .interrupted || $0.id != draft.comparison) }
        if suitable.isEmpty { Text("There is no other numeric variable.").foregroundStyle(.secondary) }
        VStack(spacing: 0) {
            ForEach(suitable) { v in
                PredictorRow(variable: v, isSelected: draft.predictors.contains(v.id), reference: nil,
                             toggle: { if draft.predictors.contains(v.id) { draft.predictors.removeAll { $0 == v.id } } else { draft.predictors.append(v.id) } }, setReference: { _ in })
                if v.id != suitable.last?.id { Divider() }
            }
        }
        if variables.contains(where: { [.binary, .categorical].contains($0.column.kind) }) {
            Text("Time series models take numeric variables only. To use a category, add a column with 1 where it applies and 0 elsewhere.").font(.note).foregroundStyle(.secondary)
        }
        if kind.isSystem {
            if !draft.predictors.isEmpty {
                Text("Order: \(([draft.value].compactMap { $0 } + draft.predictors).compactMap { i in variables.first { $0.id == i }?.column.name }.formatted(.list(type: .and, width: .narrow))). In the study of shocks a series reacts at once only to those before it. To change the order, clear the series and choose them again.").font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        } else if kind.forecasts, !draft.predictors.isEmpty {
            Text("Forecasts need later values of these variables. Put them in rows after the end, with the outcome left empty. Without them, the last known values are used.").font(.note).foregroundStyle(.secondary)
        }
    }
}

/// What puts the rows in order, and how they become a series.
private struct SeriesTime: View {
    @Binding var draft: SeriesDraft
    let variables: [Variable]
    let data: SeriesData?
    let problem: SeriesProblem?

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 10) {
            GridRow {
                Text("Date or order")
                Picker("Date or order", selection: Binding { draft.time } set: { draft.setTime($0, variables) }) {
                    Text("Order of the sheet").tag(Int?.none)
                    ForEach(variables.filter { [.date, .numeric].contains($0.column.kind) && $0.id != draft.value }) { Text(verbatim: $0.column.name).tag(Int?.some($0.id)) }
                }
                .labelsHidden().fixedSize()
            }
            if let t = draft.time, variables.indices.contains(t), variables[t].column.kind == .date {
                GridRow {
                    Text("One value per")
                    HStack {
                        Picker("One value per", selection: $draft.spacing) {
                            Text("Found from the dates").tag(SeriesChoice.Spacing.automatic)
                            Text("Row").tag(SeriesChoice.Spacing.rows)
                            ForEach(TimePeriod.allCases, id: \.self) { Text($0.title).tag(SeriesChoice.Spacing.period($0)) }
                        }
                        .labelsHidden().fixedSize()
                        if draft.spacing == .automatic, let period = data?.period { Text(period.title).foregroundStyle(.secondary) }
                    }
                }
                if case .period = draft.spacing {
                    GridRow {
                        Text("Rows put together by")
                        Picker("Rows put together by", selection: $draft.measure) {
                            Text("Mean").tag(TimeSeries.Measure.mean)
                            Text("Sum").tag(TimeSeries.Measure.sum)
                            Text("Count of rows").tag(TimeSeries.Measure.count)
                        }
                        .labelsHidden().fixedSize()
                    }
                }
            }
            GridRow { Text("Missing values"); Toggle("Fill gaps along a straight line", isOn: $draft.fillsGaps) }
            GridRow { Text("Scale"); Toggle("Use the logarithm", isOn: $draft.usesLogarithm).help("For a series whose ups and downs grow with its level. All values must be above 0. Forecasts are turned back.") }
        }
        if let problem {
            Label { Text(problem.message).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
    }
}

private struct SeriesSettings: View {
    @Binding var draft: SeriesDraft
    let kind: SeriesKind
    let variables: [Variable]
    let data: SeriesData?

    var body: some View {
        if kind == .arima || kind == .smoothing || kind == .volatility {
            Picker("Settings", selection: $draft.findsForm.animation(.snappy)) {
                Text("Find the best").tag(true)
                Text("Set them myself").tag(false)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
        }
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 10) {
            switch kind {
            case .arima where !draft.findsForm: arima
            case .smoothing where !draft.findsForm: smoothing
            case .structural: structure
            case .relatedErrors:
                SeriesNumber("Autoregressive order of the errors, p", $draft.errorP, 0...8)
                SeriesNumber("Moving average order of the errors, q", $draft.errorQ, 0...8)
            case .neweyWest, .ardl, .errorCorrection, .vector: lags
            case .vectorCorrection:
                lags
                GridRow { Text("Long-run relations"); Toggle("Find the number with the Johansen test", isOn: $draft.findsRank) }
                if !draft.findsRank { SeriesNumber("Number of relations", $draft.rank, 0...max(1, draft.predictors.count)) }
            case .volatility: volatility
            case .regimes: regimes
            case .threshold:
                SeriesNumber("Earlier values", $draft.threshold.lags, 1...12)
                GridRow { Text("Which value decides"); Toggle("Find how many steps back it is", isOn: $draft.findsDelay) }
                if !draft.findsDelay { SeriesNumber("Steps back", Binding { draft.threshold.delay ?? 1 } set: { draft.threshold.delay = $0 }, 1...12) }
            case .counts: counts
            case .interrupted: interrupted
            default: EmptyView()
            }
            if draft.usesSeason { season }
        }
    }

    @ViewBuilder private var arima: some View {
        SeriesNumber("Autoregressive order, p", $draft.p, 0...8)
        SeriesNumber("Differences, d", $draft.d, 0...2)
        SeriesNumber("Moving average order, q", $draft.q, 0...8)
        GridRow { Text("Season"); Toggle("Add a seasonal part", isOn: $draft.hasSeasonalPart) }
        if draft.hasSeasonalPart {
            SeriesNumber("Seasonal autoregressive, P", $draft.seasonalP, 0...2)
            SeriesNumber("Seasonal differences, D", $draft.seasonalD, 0...1)
            SeriesNumber("Seasonal moving average, Q", $draft.seasonalQ, 0...2)
        }
        if draft.differences < 2 {
            GridRow { Text("Constant"); Toggle(draft.differences == 0 ? "Estimate the mean" : "Estimate a steady drift", isOn: $draft.hasConstant) }
        }
    }

    @ViewBuilder private var smoothing: some View {
        GridRow {
            Text("Trend")
            Picker("Trend", selection: $draft.trend) {
                Text("None").tag(SmoothingForm.Trend.none)
                Text("Straight (Holt)").tag(SmoothingForm.Trend.additive)
                Text("Fades out").tag(SmoothingForm.Trend.damped)
            }
            .labelsHidden().fixedSize()
        }
        GridRow {
            Text("Season")
            Picker("Season", selection: $draft.seasonal) {
                Text("None").tag(SmoothingForm.Season.none)
                Text("Added: always the same size (Holt–Winters)").tag(SmoothingForm.Season.additive)
                Text("Multiplied: grows with the level (Holt–Winters)").tag(SmoothingForm.Season.multiplicative)
            }
            .labelsHidden().fixedSize()
        }
        if draft.seasonal != .multiplicative { GridRow { Text("Errors"); Toggle("Grow with the level", isOn: $draft.hasRelativeErrors) } }
    }

    @ViewBuilder private var structure: some View {
        GridRow {
            Text("Level and slope")
            Picker("Level and slope", selection: $draft.structure.trend) {
                Text("A level that wanders, without a slope").tag(StructuralForm.Trend.level)
                Text("A level and a slope that both change").tag(StructuralForm.Trend.slope)
                Text("A smooth curve: only the slope changes").tag(StructuralForm.Trend.smooth)
            }
            .labelsHidden().fixedSize()
        }
        if !draft.predictors.isEmpty { GridRow { Text("Coefficients"); Toggle("Let them change over time", isOn: $draft.structure.changesCoefficients) } }
    }

    @ViewBuilder private var volatility: some View {
        if !draft.findsForm {
            GridRow {
                Text("Model of the variance")
                Picker("Model of the variance", selection: $draft.volatility.kind) {
                    Text("ARCH and GARCH: falls and rises count the same").tag(VolatilityForm.Kind.garch)
                    Text("GJR-GARCH: falls can count for more").tag(VolatilityForm.Kind.gjr)
                    Text("EGARCH: falls and rises differ, on a log scale").tag(VolatilityForm.Kind.egarch)
                }
                .labelsHidden().fixedSize()
            }
            SeriesNumber("Earlier errors", $draft.volatility.errors, 1...4)
            SeriesNumber("Earlier variances (0 for ARCH)", $draft.volatility.variances, 0...4)
            GridRow { Text("Errors"); Toggle("Allow for rare large ones (Student’s t)", isOn: $draft.volatility.hasHeavyTails) }
        }
        SeriesNumber("Earlier values in the mean", $draft.volatility.lags, 0...4)
    }

    @ViewBuilder private var regimes: some View {
        SeriesNumber("Regimes", $draft.regimes.regimes, 2...3)
        SeriesNumber("Earlier values", $draft.regimes.lags, 0...4)
        GridRow { Text("Spread of the errors"); Toggle("Differs between the regimes", isOn: $draft.regimes.switchesVariance) }
        if draft.regimes.lags > 0 || !draft.predictors.isEmpty { GridRow { Text("Coefficients"); Toggle("Differ between the regimes", isOn: $draft.regimes.switchesCoefficients) } }
    }

    @ViewBuilder private var counts: some View {
        GridRow {
            Text("Distribution")
            Picker("Distribution", selection: $draft.counts.isNegativeBinomial) {
                Text("Negative binomial: varies more than Poisson").tag(true)
                Text("Poisson: the variance equals the mean").tag(false)
            }
            .labelsHidden().fixedSize()
        }
        GridRow {
            Text("Effects")
            Picker("Effects", selection: $draft.counts.isLog) {
                Text("Multiply the mean (log-linear)").tag(true)
                Text("Add to the mean (linear)").tag(false)
            }
            .labelsHidden().fixedSize()
        }
        SeriesNumber("Earlier counts", $draft.counts.counts, 1...8)
        SeriesNumber("Earlier means", $draft.counts.means, 0...4)
    }

    @ViewBuilder private var interrupted: some View {
        GridRow {
            Text("Related errors")
            Picker("Related errors", selection: Binding { draft.errors(data) } set: { draft.chosenErrors = $0 }) {
                Text("Each depends on the one before (advised)").tag(InterventionForm.Errors.related)
                Text("Newey–West errors: for long series").tag(InterventionForm.Errors.neweyWest)
                Text("Independent: for 12 values or fewer").tag(InterventionForm.Errors.independent)
            }
            .labelsHidden().fixedSize()
        }
        if draft.errors(data) == .neweyWest { lags }
        if let note = draft.errorNote(data) { GridRow { Text(verbatim: ""); Text(note).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) } }
    }

    /// How many steps back the model looks.
    @ViewBuilder private var lags: some View {
        GridRow { Text("Lags"); Toggle(kind == .neweyWest || kind == .interrupted ? "Use the usual number for this length" : "Find the best number", isOn: $draft.findsLags) }
        if draft.findsLags {
            if kind == .ardl { SeriesNumber("Most lags to try", $draft.mostLags, 1...12) }
        } else if kind == .ardl {
            SeriesNumber("Lags of \(name(draft.value))", Binding { max(1, draft.lags) } set: { draft.lags = $0 }, 1...12)
            ForEach(draft.predictors, id: \.self) { i in SeriesNumber("Lags of \(name(i))", Binding { draft.predictorLags[i] ?? 1 } set: { draft.predictorLags[i] = $0 }, 0...12) }
        } else if kind == .vector { SeriesNumber("Number of lags", Binding { max(1, draft.lags) } set: { draft.lags = $0 }, 1...12)
        } else { SeriesNumber(kind == .vectorCorrection ? "Lags of the changes" : "Number of lags", $draft.lags, 0...(kind == .neweyWest || kind == .interrupted ? 60 : 12)) }
    }

    private func name(_ i: Int?) -> String { variables.first { $0.id == i }?.column.name ?? String(localized: "the outcome") }

    private var season: some View {
        GridRow {
            Text("Length of the season")
            HStack {
                TextField("Length of the season", value: $draft.season, format: .number.grouping(.never), prompt: Text(draft.season(data).map { "\($0)" } ?? String(localized: "Required"))).labelsHidden().textFieldStyle(.roundedBorder).frame(width: 90)
                Text(draft.seasonIsOptional ? "12 for months, 4 for quarters, 7 for days. 1 means no season." : "12 for months, 4 for quarters, 7 for days.").foregroundStyle(.secondary)
            }
        }
    }
}

/// When something was introduced, and what it may have changed.
private struct InterventionSettings: View {
    @Binding var draft: SeriesDraft
    let data: SeriesData?

    var body: some View {
        if let data, data.count > 4 {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    Text("First time with it")
                    Picker("First time with it", selection: Binding { draft.start.flatMap { data.places.contains($0) ? $0 : nil } } set: { draft.start = $0 }) {
                        Text("Choose…").tag(Double?.none)
                        // At least two values are needed on both sides.
                        ForEach(2..<(data.count - 1), id: \.self) { Text(verbatim: data.labels[$0]).tag(Double?.some(data.places[$0])) }
                    }
                    .labelsHidden().fixedSize()
                }
                GridRow {
                    Text("What may change")
                    Picker("What may change", selection: $draft.change) {
                        Text("The level and the trend").tag(InterventionForm.Change.levelAndSlope)
                        Text("Only the level, at once").tag(InterventionForm.Change.level)
                        Text("Only the trend, little by little").tag(InterventionForm.Change.slope)
                    }
                    .labelsHidden().fixedSize()
                }
                SeriesNumber("Times while it was being introduced", $draft.transition, 0...12)
            }
            Text("Decide what may change before you look at the results. Times while it was being introduced count neither as before nor as after.").font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else { Text("Choose the outcome and the time first.").foregroundStyle(.secondary) }
    }
}

private struct SeriesNumber: View {
    let title: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<Int>

    init(_ title: LocalizedStringKey, _ value: Binding<Int>, _ range: ClosedRange<Int>) { (self.title, _value, self.range) = (title, value, range) }

    var body: some View {
        GridRow { Text(title); Stepper("\(value)", value: $value, in: range).fixedSize().accessibilityLabel(title) }
    }
}

/// How far to look ahead, and how to see whether the forecasts are any good.
private struct SeriesAhead: View {
    @Binding var draft: SeriesDraft
    let kind: SeriesKind
    let data: SeriesData?

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 14, verticalSpacing: 10) {
            SeriesNumber("Steps ahead", $draft.horizon, 1...120)
            if kind == .best {
                SeriesNumber("Last values kept aside", kept, 1...most)
            } else {
                GridRow {
                    Text("Check the forecasts")
                    HStack {
                        Toggle("Keep the last values aside", isOn: Binding { draft.holdout > 0 } set: { draft.holdout = $0 ? draft.suggestedHoldout(data) : 0 })
                        if draft.holdout > 0 { Stepper("\(draft.holdout)", value: kept, in: 1...most).fixedSize().accessibilityLabel("Last values kept aside") }
                    }
                }
            }
        }
        if draft.keptAside(data) > 0 {
            Text("The model is fitted without these values, and its forecasts are compared with them. **Forecast Ahead** in the results then uses all values.").font(.note).foregroundStyle(.secondary)
        }
    }

    private var most: Int { max(1, (data?.count ?? 2) / 2) }
    private var kept: Binding<Int> { Binding { draft.keptAside(data) } set: { draft.holdout = $0 } }
}
