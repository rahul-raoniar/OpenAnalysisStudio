import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The time series models on the Model screen. Each stands for a family: AR, MA and seasonal models are ARIMA with other orders, and Holt–Winters is one form of exponential smoothing.
enum SeriesKind: String, CaseIterable, Identifiable {
    case arima, smoothing, best, structural, interrupted, relatedErrors, neweyWest, ardl, errorCorrection, vector, vectorCorrection, volatility, regimes, threshold, counts

    static let groupTitle: LocalizedStringResource = "Time series"
    static let color = Color.indigo

    var id: Self { self }

    var symbol: String {
        switch self {
        case .arima: "waveform.path.ecg"
        case .smoothing: "chart.line.uptrend.xyaxis"
        case .best: "trophy"
        case .structural: "square.3.layers.3d"
        case .interrupted: "calendar.badge.clock"
        case .relatedErrors: "link"
        case .neweyWest: "ruler"
        case .ardl: "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .errorCorrection: "arrow.triangle.merge"
        case .vector: "arrow.left.arrow.right"
        case .vectorCorrection: "point.3.connected.trianglepath.dotted"
        case .volatility: "waveform"
        case .regimes: "switch.2"
        case .threshold: "arrow.triangle.branch"
        case .counts: "number"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .arima: "ARIMA"
        case .smoothing: "Exponential smoothing"
        case .best: "Find the best forecast model"
        case .structural: "Structural model (state space)"
        case .interrupted: "Interrupted time series"
        case .relatedErrors: "Regression with autocorrelated errors"
        case .neweyWest: "Regression with Newey–West errors"
        case .ardl: "ARDL"
        case .errorCorrection: "Error correction model"
        case .vector: "Vector autoregression (VAR)"
        case .vectorCorrection: "Vector error correction (VECM)"
        case .volatility: "Volatility (GARCH)"
        case .regimes: "Markov switching"
        case .threshold: "Threshold autoregression (TAR)"
        case .counts: "Count series (INGARCH)"
        }
    }

    /// For its card on the Model screen.
    var short: LocalizedStringResource {
        switch self {
        case .arima: "Each value depends on earlier values and errors. Also AR, MA, seasonal and ARIMAX"
        case .smoothing: "A level, a trend and a season that move with every value. Also Holt and Holt–Winters"
        case .structural: "Takes a series apart: level, slope, season and effects that can change over time"
        case .best: "Compares ARIMA and smoothing on the last values, kept aside"
        case .interrupted: "Before and after: did a series change when something was introduced?"
        case .relatedErrors: "A linear regression whose errors depend on the ones before"
        case .neweyWest: "An ordinary regression with standard errors that suit a series"
        case .ardl: "Effects that come partly now and partly later"
        case .errorCorrection: "Series that wander, but keep together in the long run"
        case .vector: "Several series that explain each other. What a shock to one does to the others"
        case .vectorCorrection: "The same for series that wander together. With the Johansen test"
        case .regimes: "A series that moves between hidden states, such as normal times and a crisis"
        case .threshold: "A series that behaves in another way once it has passed a certain value"
        case .counts: "Numbers of events that depend on earlier ones. Poisson or negative binomial"
        case .volatility: "Calm and stormy times follow each other. Also ARCH, GJR-GARCH and EGARCH"
        }
    }

    /// What it gives and what it takes, for the last line of its card.
    var purpose: LocalizedStringResource {
        switch self {
        case .arima, .structural, .regimes, .counts: "Forecasts, predictors optional"
        case .smoothing, .best, .threshold: "Forecasts, without predictors"
        case .volatility: "Forecasts the size of the swings"
        case .vector, .vectorCorrection: "Explains and forecasts all of them"
        case .neweyWest: "Explains, without forecasts"
        case .interrupted: "Measures a change, without forecasts"
        case .relatedErrors, .ardl, .errorCorrection: "Explains and forecasts"
        }
    }

    var use: LocalizedStringResource {
        switch self {
        case .arima: "For a series that depends on its own past: around a fixed level, with a trend, or with a season. The app finds suitable orders, or you set them. Other variables can be added."
        case .smoothing: "For a level that shifts, with or without a trend and a season. The app finds the best form, or you set its parts."
        case .structural: "To see what a series is made of: its level, its slope and its season at each time, with limits. Effects of other variables can be added, and can change over time."
        case .best: "If you want a forecast and do not know which model to use. The app finds the best ARIMA model and the best exponential smoothing without the last values, and shows which of the two forecasts them better."
        case .interrupted: "To find out whether a law, a program or a repair changed a series. The app carries the earlier level and trend forward and compares them with what happened. A second series without the change can be added."
        case .relatedErrors: "To explain a series by other variables whose effects come at once, when the errors depend on the errors before them."
        case .neweyWest: "An ordinary linear regression with standard errors that stay right if the errors depend on each other or vary in size. It explains, and does not forecast."
        case .ardl: "For effects that come partly now and partly later. It also gives the effect in the long run."
        case .errorCorrection: "For series that wander, but keep together in the long run."
        case .vector: "For two to eight series that stay around fixed levels and may influence each other in both directions. Every series is explained by the earlier values of all of them, and all are forecast."
        case .vectorCorrection: "For two to eight series that wander, but may keep together in the long run. The Johansen test finds out how many long-run relations there are."
        case .regimes: "For a series that changes between two or three states that cannot be seen, each with its own level and spread. The model finds when each state applied, and how long it usually lasts."
        case .threshold: "For a series that follows one equation while an earlier value is below a threshold, and another one above it. The model finds the threshold and tests whether there is one."
        case .counts: "For small whole numbers, such as accidents or visits in a day, that depend on the numbers before. Other variables can be added."
        case .volatility: "For a series whose level is steady but whose swings are small for a while and then large for a while, such as daily changes of a price in percent. Use the changes, not the prices themselves."
        }
    }

    var needsPredictors: Bool { [.relatedErrors, .neweyWest, .ardl, .errorCorrection].contains(self) || isSystem }
    /// All chosen series explain each other.
    var isSystem: Bool { self == .vector || self == .vectorCorrection }
    var takesPredictors: Bool { needsPredictors || [.arima, .structural, .regimes, .counts, .interrupted].contains(self) }
    var forecasts: Bool { self != .neweyWest && self != .interrupted }
}

/// The time series choices on the Model screen. What a model does not use stays here for the next one that does.
struct SeriesDraft: Equatable {
    /// Nil while another kind of model is used.
    var kind: SeriesKind?
    var value: Int?
    var time: Int?
    /// The first date is suggested once, and not again after the user chose none.
    private var hasSuggestedTime = false
    var spacing = SeriesChoice.Spacing.automatic
    var measure = TimeSeries.Measure.mean
    var fillsGaps = false
    var usesLogarithm = false
    var predictors: [Int] = []
    /// The app finds the orders of ARIMA or the form of smoothing.
    var findsForm = true
    var p = 1, d = 1, q = 1, seasonalP = 0, seasonalD = 1, seasonalQ = 1
    var hasSeasonalPart = false
    var hasConstant = true
    /// The moving average order of a regression with autocorrelated errors, which is rarely needed.
    var errorP = 1, errorQ = 0
    /// Lags that the app finds itself, unless they are set.
    var findsLags = true
    var mostLags = 4
    var lags = 1
    /// For each predictor by its column.
    var predictorLags: [Int: Int] = [:]
    /// Nil takes the usual one for the dates.
    var season: Int?
    /// The number of long-run relations, unless the trace test finds it.
    var findsRank = true
    var rank = 1
    var hasRelativeErrors = false
    /// The model of the variance. Its lags of the mean count even if the app finds the rest.
    var volatility = VolatilityForm(.garch)
    var trend = SmoothingForm.Trend.additive
    var seasonal = SmoothingForm.Season.none
    /// Its season comes from the length of the season, where 1 means none.
    var structure = StructuralForm(.slope)
    var regimes = RegimeForm()
    /// Its delay counts only if the app does not find it.
    var threshold = ThresholdForm(lags: 1, delay: 1)
    var findsDelay = true
    var counts = CountForm()
    /// When something was introduced, as a place on the axis of time. Nil until the user chooses.
    var start: Double?
    var change = InterventionForm.Change.levelAndSlope
    /// Nil takes what suits the length of the series.
    var chosenErrors: InterventionForm.Errors?
    var transition = 0
    /// A series without the intervention.
    var comparison: Int?
    var horizon = 12
    var holdout = 0

    /// Several models are fitted and the best one is kept.
    var isAutomatic: Bool { kind == .best || findsForm && (kind == .arima || kind == .smoothing || kind == .volatility) }

    var usesSeason: Bool {
        switch kind {
        case .best, .structural, .interrupted: true
        case .volatility: false
        case .arima: findsForm || hasSeasonalPart
        case .smoothing: findsForm || seasonal != .none
        default: false
        }
    }

    /// Nil until a variable is chosen.
    var choice: SeriesChoice? {
        guard let kind, let value else { return nil }
        var c = SeriesChoice(value: value, time: time)
        (c.spacing, c.measure, c.fillsGaps, c.usesLogarithm) = (spacing, measure, fillsGaps, usesLogarithm)
        c.predictors = kind.takesPredictors ? predictors : []
        c.comparison = kind == .interrupted ? comparison : nil
        return c
    }

    /// A length of 1 stands for no season.
    var seasonIsOptional: Bool { isAutomatic || kind == .structural || kind == .interrupted }
    /// Very short series have too few values to see how the errors depend on each other. Docs/Maths.md, section 33.
    func errors(_ data: SeriesData?) -> InterventionForm.Errors { chosenErrors ?? ((data?.count ?? 100) <= 12 ? .independent : .related) }
    func season(_ data: SeriesData?) -> Int? {
        // Every time of the season gets a level of its own here, which takes a few whole seasons.
        if kind == .interrupted, season == nil, let m = data?.suggestedSeason, data!.count < 3 * m { return 1 }
        return usual(data)
    }
    private func usual(_ data: SeriesData?) -> Int? { season ?? data?.suggestedSeason ?? (seasonIsOptional ? 1 : nil) }

    /// The differences of both kinds. With two or more there is no constant.
    var differences: Int { d + (hasSeasonalPart ? seasonalD : 0) }

    /// The best model is found on values that are kept aside, so there are always some.
    func keptAside(_ data: SeriesData?) -> Int {
        kind?.forecasts == false ? 0 : holdout > 0 || kind != .best ? holdout : suggestedHoldout(data)
    }
    func suggestedHoldout(_ data: SeriesData?) -> Int { max(1, min(horizon, (data?.count ?? 10) / 5)) }

    /// What to fit: one model, or two to find the best one. Nil until everything needed has been chosen.
    func specifications(_ data: SeriesData?) -> [SeriesSpecification]? {
        guard let kind, let choice, missing(data) == nil else { return nil }
        let m = max(1, season(data) ?? 1)
        let models: [SeriesModel] = switch kind {
        case .best: [.automaticARIMA(season: m), .automaticSmoothing(season: m)]
        case .arima where findsForm: [.automaticARIMA(season: m)]
        case .arima: [.arima(ARIMAOrders(p, d, q, seasonal: hasSeasonalPart ? (seasonalP, seasonalD, seasonalQ) : (0, 0, 0), season: hasSeasonalPart ? m : 1), hasConstant: hasConstant && differences < 2)]
        case .smoothing where findsForm: [.automaticSmoothing(season: m)]
        case .smoothing: [.smoothing(SmoothingForm(relativeErrors: hasRelativeErrors || seasonal == .multiplicative, trend: trend, seasonal: seasonal, season: m))]
        case .structural: [.structural(StructuralForm(structure.trend, season: m, changesCoefficients: structure.changesCoefficients && !predictors.isEmpty))]
        case .interrupted: [.interrupted(intervention(data, season: m))]
        case .relatedErrors: [.arima(ARIMAOrders(errorP, 0, errorQ), hasConstant: true)]
        case .neweyWest: [.neweyWest(lags: findsLags ? nil : lags)]
        case .ardl: [findsLags ? .automaticARDL(most: mostLags) : .ardl(p: max(1, lags), q: predictors.map { predictorLags[$0] ?? 1 })]
        case .errorCorrection: [.errorCorrection(lags: findsLags ? nil : lags)]
        case .vector: [.vectorAutoregression(lags: findsLags ? nil : max(1, lags))]
        case .vectorCorrection: [.vectorCorrection(lags: findsLags ? nil : lags, rank: findsRank ? nil : min(rank, predictors.count))]
        case .regimes: [.regimes(regimes)]
        case .threshold: [.threshold(ThresholdForm(lags: threshold.lags, delay: findsDelay ? nil : threshold.delay))]
        case .counts: [.counts(counts)]
        case .volatility: [findsForm ? .automaticVolatility(lags: volatility.lags) : .volatility(volatility)]
        }
        return models.map { model in
            var s = SeriesSpecification(data: choice, model: model)
            (s.horizon, s.holdout) = (horizon, keptAside(data))
            return s
        }
    }

    private func intervention(_ data: SeriesData?, season m: Int) -> InterventionForm {
        var form = InterventionForm(start: start ?? 0)
        (form.change, form.errors, form.transition, form.season) = (change, errors(data), transition, m > 1 ? m : nil)
        form.lags = form.errors == .neweyWest && !findsLags ? lags : nil
        return form
    }

    /// What still has to be chosen.
    func missing(_ data: SeriesData?) -> LocalizedStringResource? {
        guard let kind else { return "Choose a model." }
        if value == nil { return kind.forecasts ? "Choose the variable to forecast." : "Choose the variable to explain." }
        if kind.needsPredictors, predictors.isEmpty { return kind.isSystem ? "Choose at least one more series." : "Choose at least one explanatory variable." }
        if kind == .interrupted {
            // Another time variable or another period can have moved the axis.
            guard let start, data.map({ $0.places.contains(start) }) ?? true else { return "Choose when the change was introduced." }
        }
        if kind.isSystem, predictors.count > 7 { return "Choose at most 8 series together." }
        if usesSeason, !seasonIsOptional, (season(data) ?? 1) < 2 { return "Enter the length of the season, such as 12 for months." }
        return nil
    }

    /// The user's own choice, which also may be none.
    mutating func setTime(_ new: Int?, _ variables: [Variable]) {
        (time, hasSuggestedTime) = (new, true)
        makeSuitable(variables)
    }

    /// Leaves out variables that do not suit, and suggests the time.
    mutating func makeSuitable(_ variables: [Variable]) {
        func isNumeric(_ i: Int) -> Bool { variables.indices.contains(i) && variables[i].column.kind == .numeric }
        if let t = time, !variables.indices.contains(t) || ![.date, .numeric].contains(variables[t].column.kind) { time = nil }
        if let v = value, !isNumeric(v) { value = nil }
        if !hasSuggestedTime, time == nil {
            // The first date is almost certainly the time.
            time = variables.first { $0.column.kind == .date }?.id
            hasSuggestedTime = time != nil
        }
        if time == value { time = nil }
        if let c = comparison, !isNumeric(c) || c == value || c == time { comparison = nil }
        predictors = predictors.filter { isNumeric($0) && $0 != value && $0 != time && $0 != comparison }
    }
}
