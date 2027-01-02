import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension SeriesKind {
    /// What search finds.
    var entries: [HelpEntry] { [HelpEntry(title, "\(String(localized: use)) \(String(localized: explanation))")] + forms }

    var explanation: LocalizedStringResource {
        switch self {
        case .arima: "ARIMA(p, d, q) predicts a value from the p values before it and the last q errors, after taking differences d times. **Find the best** lets a unit root test (KPSS) decide how many differences the series needs, and the strength of the season decides about a seasonal difference. All models with up to three lags of each kind, and one seasonal lag of each, are then fitted and ranked by AICc. AICc rewards a close fit and charges for every parameter."
        case .smoothing: "The level moves toward each new value by a share α of the difference. Near 1 it follows the latest value; near 0 it is almost a mean of all of them. A trend (β) and a season (γ) can move in the same way. **Find the best** fits every combination of errors, trend and season that suits the data by maximum likelihood and keeps the one with the lowest AICc. Multiplied parts are tried only if all values are above 0."
        case .best: "The last values are kept aside. The app then finds the best ARIMA model and the best exponential smoothing by AICc, each without these values, and compares the forecasts of both with them. AICc itself cannot decide between the two, because their likelihoods are on different scales. Open the better model and click **Forecast Ahead** to fit it to all values."
        case .structural: "The series is a sum of parts that cannot be seen on their own: a level, a slope, a season, effects of other variables and an irregular rest. Each part moves on by small random steps. How large the steps are is estimated by maximum likelihood with the Kalman filter, which starts from unknown parts. A step size of zero means that the part stays as it is. The smoother then goes back over the series and finds each part at each time from all values, also the later ones."
        case .regimes: "The regime at each time is hidden. What the model knows is how likely each regime is to last or to change from one step to the next, and how the values behave in each. From the values it works out the chance of every regime at every time (Hamilton’s filter and Kim’s smoother), and estimates everything together by maximum likelihood. The regimes are numbered from the lowest values to the highest."
        case .threshold: "Both regimes are ordinary autoregressions. Which of them applies is decided by an earlier value of the series itself: at or below the threshold regime 1, above it regime 2. The app tries every value as a threshold that leaves at least 15% of the series on both sides, and keeps the one with the smallest sum of squares."
        case .counts: "The mean of today’s count depends on earlier counts and, through earlier means, on a longer past with fading weight. So it does for counts what GARCH does for variances. In the **log-linear** form the effects multiply the mean and can have any sign. In the **linear** form they add to it. The negative binomial distribution allows for more variation than Poisson."
        case .interrupted: "A straight line with its season describes the time before the change. The model carries it forward and measures how far the series lies from it: a jump at the start, a new slope, or both. In a series each error often resembles the one before, which makes ordinary limits too narrow. **Each depends on the one before** allows for that by restricted maximum likelihood, and it did best in published trials with short series. **Newey–West errors** suit long series only. With a comparison series the model is fitted to the difference of the two."
        case .relatedErrors: "In a series, one month above the line is often followed by another. Ordinary regression then reports standard errors that are too small. This model estimates the coefficients together with the dependence between errors, usually AR with p = 1, by maximum likelihood. It is ARIMA with predictors and without differences."
        case .neweyWest: "The coefficients are those of ordinary least squares. Only the standard errors change: they count how errors move with the errors a few steps before, with weights that fall to zero. The usual number of lags is 4(n/100)^(2/9), rounded down."
        case .ardl: "Autoregressive distributed lag: the series is explained by its own earlier values and by the present and earlier values of the predictors. The app can find the numbers of lags with the lowest AICc. The bounds test says whether the variables keep together in the long run. It works for series that stay around a level and for series that wander, but not for those that need two differences."
        case .vector: "A VAR has one regression for each series. All of them use the same regressors: the last p values of every series. The app finds the p with the lowest AICc. The coefficients are many and hard to read one by one, so three summaries take their place. **Granger tests** say whether the past of one series helps to predict another. **Responses** follow a surprise in one series through all of them. The **variance decomposition** says whose surprises make the forecasts uncertain."
        case .vectorCorrection: "Each series is explained by changes before and by the gaps to the long-run relations. The Johansen trace test starts with no relation and adds one until the data no longer reject the number. With no relation the model becomes a VAR of the changes. With r relations, each of the first r series is written in terms of the remaining ones. The lags are those of the best VAR by AICc, less one."
        case .volatility: "The variance of today’s error depends on the squared errors before it and on the variance before it. ARCH uses only earlier errors. GARCH adds the earlier variance, so that one of each is usually enough. GJR-GARCH lets falls count for more than rises. EGARCH does that on a logarithmic scale, where the variance cannot fall below zero. **Find the best** fits seven forms, each with normal errors and with Student’s t, and keeps the one with the lowest AICc."
        case .errorCorrection: "Two steps (Engle and Granger). First a regression of the levels gives the long-run relation. Then the changes are explained by the last gap to that relation and by changes of the predictors. The speed of adjustment should be negative: it is the share of the gap that closes in each step."
        }
    }

    /// The models with a name of their own that are settings of this one.
    var forms: [HelpEntry] {
        switch self {
        case .arima: [
            HelpEntry("Autoregressive (AR)", "Set d and q to 0. AR(p) predicts a value from the p values before it. With p = 1 and a coefficient of 0.6, a value 10 above the mean is followed on average by one 6 above it, then 3.6, and so on. The forecasts return to the mean."),
            HelpEntry("Moving average (MA)", "Set p and d to 0. MA(q) predicts a value from the last q errors. What happened more than q steps ago no longer matters, so all forecasts beyond q steps are the mean."),
            HelpEntry("ARMA", "Set d to 0. ARMA(p, q) joins both parts. It often describes a series with fewer coefficients than either part alone."),
            HelpEntry("Differences and drift", "With d = 1 the model describes the changes from one value to the next instead of the values. Its forecasts start from the latest value, and the intervals widen with every step. A drift adds the same amount at each step."),
            HelpEntry("Seasonal ARIMA (SARIMA)", "Turn on **Add a seasonal part**. It is written (p, d, q)(P, D, Q)[m]. The second group works like the first, but on values that are m steps apart: this January and last January. D = 1 takes the change from the same time one season earlier."),
            HelpEntry("ARIMA with predictors (ARIMAX)", "Choose explanatory variables. Each has a coefficient that reads as in linear regression, and the ARIMA part takes care of errors that depend on each other, so that the standard errors are right. To forecast, the model needs later values of the predictors. Put them in rows after the end, with the outcome left empty. Without them, the last known values are used."),
        ]
        case .smoothing: [
            HelpEntry("Simple exponential smoothing", "Trend **None** and season **None**. For a level that shifts slowly. Every forecast is the last level."),
            HelpEntry("Holt’s trend", "Trend **Straight**. The level and the slope both move with new values. A trend that fades out (φ below 1) usually gives safer forecasts far ahead."),
            HelpEntry("Holt–Winters", "A trend and a season. The level, the slope and the figure of each season move with new values. Choose a multiplied season if the swings grow as the level rises."),
            HelpEntry("ETS names", "ETS stands for errors, trend and season. A, M, N and Ad mean added, multiplied, none and damped. ETS(M, Ad, M) has errors and a season that grow with the level, and a trend that fades out."),
        ]
        case .structural: [
            HelpEntry("Local level", "**A level that wanders, without a slope.** The value is a level that takes random steps, and noise. Its forecasts are the last level, as in simple exponential smoothing."),
            HelpEntry("Local linear trend", "**A level and a slope that both change.** The slope says how much the level rises in each step, and can turn over time. If its step size is zero the trend is a straight line on which the level wanders."),
            HelpEntry("Basic structural model", "A level, a slope and a season. This is the usual choice for monthly or quarterly figures. Set the length of the season to 1 to leave the season out."),
            HelpEntry("Coefficients that change over time", "Choose an explanatory variable and turn on **Let them change over time**. Its coefficient then has a value at each time, and the plot shows whether the effect has grown or faded."),
        ]
        case .vector: [
            HelpEntry("Order of the series", "Surprises in two series often come together. The app gives the common part to the one that comes first. So put first the series that the others cannot influence within the same step. If the order changes the responses much, the data cannot tell which series moved first."),
            HelpEntry("Series that wander", "A VAR suits series that return to their levels. If the largest inverse root is close to 1, use the **vector error correction** model, which also covers series with no long-run relation."),
        ]
        case .vectorCorrection: [
            HelpEntry("Johansen test", "The trace test and the test of the largest eigenvalue ask how many long-run relations there are. Read from the top: the first row below its 5% limit is the answer. The tests suit series that need one difference. Check that first with the unit root tests under **Hypothesis Tests**."),
            HelpEntry("VECM or error correction model", "The **error correction model** explains one series by the others. Use VECM if the others also react, or if there may be more than one long-run relation."),
        ]
        case .volatility: [
            HelpEntry("Changes, not prices", "Prices wander, and these models need a series around a fixed level. Use the change from one day to the next in percent, or the difference of the logarithms times 100."),
            HelpEntry("Student’s t errors", "Very large changes are more common than the normal distribution allows. The degrees of freedom say how much: about 5 means frequent extremes, and above 30 there is no real difference from normal errors."),
        ]
        case .interrupted: [
            HelpEntry("Level or trend", "Choose **Only the level** if the effect should come at once and stay, such as a new speed limit. Choose **Only the trend** if it should build up slowly. If you do not know, keep both. Decide before you see the results."),
            HelpEntry("While it was being introduced", "If a program took three months to start, set three times. These months then count neither as before nor as after."),
            HelpEntry("Comparison series", "Take a place that is alike in other ways but had no change. If both series rise because of the weather or the economy, the comparison removes that. Use the logarithm if the two are of different size."),
            HelpEntry("How long a series", "At least 24 values are advised, with about as many before the change as after it. With a season there should be a few whole years on each side."),
        ]
        case .regimes: [
            HelpEntry("How many regimes", "Start with two. The ordinary tests do not work for the number of regimes, so compare the AICc of models with two and three, and with a single regime, which the table **Model** shows. Regimes should also last: if one lasts only a step or two, it describes single unusual values."),
            HelpEntry("What may differ", "The level always differs. Let the spread differ if one regime is more restless. Let the coefficients differ only for long series, because every regime then needs its own."),
            HelpEntry("Changes that never happen", "With three regimes some changes may never occur in the data, such as from calm straight to crisis. Their chance is then estimated as 0 and has no standard error."),
        ]
        case .threshold: [
            HelpEntry("Test for a threshold", "A model with two regimes always fits better than one with a single regime. Hansen’s test compares the gain with that for 1,000 series of pure noise, as restless at each time as your series. A small p-value says that one equation is not enough."),
            HelpEntry("Markov switching or threshold", "In a threshold model the series itself decides which regime applies. In **Markov switching** something unseen does."),
        ]
        case .counts: [
            HelpEntry("When ordinary models will do", "If the counts are large, say above 50 on average, ARIMA or exponential smoothing work as well. This model is for small counts with many zeros, ones and twos, for which intervals below zero make no sense."),
        ]
        default: []
        }
    }

    var reading: LocalizedStringResource {
        switch self {
        case .arima: "The coefficients have standard errors and p-values, but their size matters less than the forecasts and the residuals. The residuals should look like noise: a Ljung–Box p-value below 0.05 says that the model missed something."
        case .smoothing: "The smoothing parameters say how fast each part changes. The first state is where the level, slope and season start. They have no standard errors here. A Ljung–Box p-value below 0.05 says that the residuals still hold a pattern."
        case .best: "The model with the smallest average error (MAE) comes first. MASE below 1 means better than simply repeating the last value, or the last season. If the two are close, either will do. With fewer than about eight values kept aside, the order can be chance."
        case .structural: "Look at the plots of the parts first. They show where the level, the slope and the season are at each time. Then read the step sizes: a part with a step size near zero has hardly changed. The estimates at the end of the series are what the forecasts start from. A Ljung–Box p-value below 0.05 says that the model missed something."
        case .ardl: "Read the long-run effects first: what a lasting rise of a predictor by 1 does in the end. Trust them only if the bounds test finds a long-run relation. Single lags are often uncertain, because neighboring months resemble each other."
        case .errorCorrection: "Check the Engle–Granger test first. Without a long-run relation this model does not fit. Then read the long-run relation and the speed of adjustment: −0.4 means that 40% of a gap closes in each step."
        case .interrupted: "Look at the plot first: the gap between the series and the orange line is the effect. Then read the average effect and its interval. If the interval includes 0, the data do not show a clear change. The effect at the last time is less certain, because the earlier trend has been carried far. The result shows that something changed at that time, not what caused it."
        case .neweyWest: "Each coefficient reads as in linear regression. The Breusch–Godfrey test says whether the errors depend on earlier ones. If they do not, ordinary standard errors would do as well."
        case .vector: "Look at **What a shock does** first. If the band stays away from zero, the effect is clear at that step. Then read the Granger tests. The portmanteau test should have a p-value above 0.05; if not, try more lags."
        case .vectorCorrection: "Read the Johansen table first. Then read the long-run relations, and **Return to the long-run relation**: a series with a clear coefficient there is one that closes the gap. Responses need not fade out, because these series keep what a shock leaves behind."
        case .volatility: "Look at the plot of the volatility first. The forecast of the series itself is nearly flat, and what the model forecasts is the width of its interval. A persistence near 1 means that stormy times last long. The ARCH test should have a p-value above 0.05; otherwise the size of the errors still follows a pattern. The effects cannot be negative in GARCH, so the p-values of effects near zero are rough."
        case .regimes: "Look at the plot of the chances first. It should be near 0 or 1 most of the time. If it stays around one half, the regimes cannot be told apart. Then compare the intercepts and spreads of the regimes, and read how long each one lasts. The forecasts mix the regimes by their chances."
        case .threshold: "Read Hansen’s test first. Without a clear sign of a threshold, an ordinary AR model will do. Then compare the coefficients of both regimes. The interval of the threshold says how well the data can place it."
        case .counts: "In the log-linear form a coefficient of 0.1 for a predictor means about 10% more events for one unit more. In the linear form it is a number of events. For Poisson, look at the variation of the errors in the table **Model**: well above 1 means that the negative binomial distribution suits better."
        case .relatedErrors: "Each coefficient reads as in linear regression. The AR coefficient says how much of an error is carried to the next step."
        }
    }

    /// The choices of the guide, for its data sheet.
    func exampleDraft(_ columns: [DataColumn]) -> SeriesDraft {
        func id(_ name: String) -> Int? { columns.first { $0.name == name }?.id }
        var d = SeriesDraft()
        (d.kind, d.time, d.value) = (self, id("month"), id("sales"))
        switch self {
        case .arima, .smoothing: break
        case .best: d.holdout = 12
        case .structural: d.predictors = [id("price")].compactMap { $0 }
        case .relatedErrors, .neweyWest, .ardl: (d.value, d.predictors, d.horizon) = (id("visits"), [id("ads")].compactMap { $0 }, 6)
        case .interrupted: (d.value, d.start, d.comparison) = (id("power"), TimePeriod.month.start(of: 12 * 2021), id("power elsewhere"))
        case .vector: (d.time, d.value, d.predictors) = (id("day"), id("ships"), [id("trucks")].compactMap { $0 })
        case .vectorCorrection: (d.value, d.predictors) = (id("cost"), [id("supplier")].compactMap { $0 })
        case .volatility: (d.time, d.value) = (id("day"), id("change"))
        case .regimes: (d.time, d.value) = (id("day"), id("waiting"))
        case .threshold: (d.time, d.value) = (id("day"), id("queue"))
        case .counts: (d.time, d.value, d.predictors) = (id("day"), id("repairs"), [id("wind")].compactMap { $0 })
        case .errorCorrection: (d.value, d.predictors, d.horizon) = (id("cost"), [id("supplier")].compactMap { $0 }, 6)
        }
        return d
    }
}

extension ExampleSheet {
    /// Ten years of a made-up shop, and half a year in which only the plans are known.
    static func shop() -> ExampleSheet {
        var random = ExampleNumbers(19), level = 200.0, last = 0.0
        // Numbers of their own, for the regressions.
        var more = ExampleNumbers(41), ads = 20.0, gap = 0.0, supplier = 30.0, cost = 25.0
        // The power of two shops. In the seventh year one of them gets new lights.
        var power = ExampleNumbers(53), both = 0.0, own = 0.0, other = 0.0
        let season = [0.88, 0.86, 0.95, 1.0, 1.06, 1.12, 1.15, 1.1, 1.0, 0.96, 0.9, 1.02]
        let rows: [[ExportTable.Value]] = (0..<126).map { i in
            let price = random.rounded(12 + 0.02 * Double(i) + 0.9 * random.normal(), 2)
            level += 1.1 + 2.5 * random.normal()
            last = 0.6 * last + 4 * random.normal()
            let sales = random.rounded((level - 5 * (price - 12)) * season[i % 12] * (1 + 0.015 * random.normal()), 1), returns = random.rounded(50 + last, 1), isKnown = i < 120
            let before = ads
            ads = more.rounded(20 + 0.5 * (ads - 20) + 3 * more.normal(), 1)
            gap = 0.6 * gap + 9 * more.normal()
            let visits = more.rounded(300 + 4 * ads + 3 * before + gap, 0), relation = 4 + 0.7 * supplier
            supplier = more.rounded(supplier + 0.05 + 0.6 * more.normal(), 2)
            cost = more.rounded(cost + 0.4 * (relation - cost) + 0.3 * more.normal(), 2)
            both = 0.5 * both + 9 * power.normal()
            own = 0.4 * own + 6 * power.normal()
            other = 0.4 * other + 6 * power.normal()
            let winter = 40 * cos(Double(i % 12) / 12 * 2 * .pi), months = Double(i)
            let here = power.rounded(900 + 0.8 * months + winter + both + own - (i >= 72 ? 70 + 0.5 * (months - 72) : 0), 0), there = power.rounded(820 + 0.7 * months + winter + both + other, 0)
            return [.text(String(format: "%d-%02d-01", 2015 + i / 12, i % 12 + 1)), isKnown ? .number(sales) : .text(""), isKnown ? .number(returns) : .text(""), .number(price), isKnown ? .number(visits) : .text(""), .number(ads), isKnown ? .number(cost) : .text(""), .number(supplier), isKnown ? .number(here) : .text(""), isKnown ? .number(there) : .text("")]
        }
        return ExampleSheet(fileName: "Example Time series", story: "Each row is one month of a made-up shop. In the last six rows only the plans are known: the price, the advertising and the price of the supplier.", columns: [
            .init(name: "month", meaning: "The first day of the month. It puts the rows in order."),
            .init(name: "sales", meaning: "What was sold. It rises over the years and has a season."),
            .init(name: "returns", meaning: "What was brought back. It varies around a fixed level."),
            .init(name: "price", meaning: "The average price, also planned for the six months to come."),
            .init(name: "visits", meaning: "People who came in. Advertising brings them in the same month and the next."),
            .init(name: "ads", meaning: "What was spent on advertising, in hundreds."),
            .init(name: "cost", meaning: "What one product costs the shop. It follows the price of the supplier with a delay."),
            .init(name: "supplier", meaning: "The price of the supplier. It wanders."),
            .init(name: "power", meaning: "The electricity that the shop used. New lights were put in at the start of 2021."),
            .init(name: "power elsewhere", meaning: "The electricity of a similar shop that kept its old lights."),
        ], rows: rows, family: .linear, outcome: "", predictors: [], hasDates: true)
    }
}

extension ExampleSheet {
    /// Two years of a made-up harbor, for the models that need many values.
    static func harbor() -> ExampleSheet {
        var random = ExampleNumbers(2), variance = 1.0, error = 0.0
        // Numbers of their own for each part.
        var traffic = ExampleNumbers(7), ships = 20.0, trucks = 150.0
        var port = ExampleNumbers(13), isBlocked = false, waiting = 5.0, queue = [40.0, 40.0]
        var yard = ExampleNumbers(29), repairs = 4.0, mean = 4.0
        /// A count whose mean varies by itself too.
        func count(_ mean: Double) -> Double { yard.poisson(mean * exp(0.3 * yard.normal() - 0.045)) }
        let rows: [[ExportTable.Value]] = (0..<730).map { i in
            variance = 0.06 + (0.05 + (error < 0 ? 0.12 : 0)) * error * error + 0.84 * variance
            error = variance.squareRoot() * random.normal()
            let before = ships
            ships = (20 + 0.5 * (ships - 20) + 3 * traffic.normal()).rounded()
            trucks = (150 + 0.3 * (trucks - 150) + 3 * (ships - 20) + 4 * (before - 20) + 9 * traffic.normal()).rounded()
            isBlocked = port.uniform() < (isBlocked ? 0.94 : 0.02)
            waiting = port.rounded((isBlocked ? 7.5 : 3.5) + 0.3 * waiting + (isBlocked ? 1.6 : 0.7) * port.normal(), 2)
            queue = [queue[1], (queue[1] > 50 ? 24 + 0.2 * queue[1] : 12 + 0.85 * queue[1]) + 6 * port.normal()].map { port.rounded(max(0, $0), 0) }
            let wind = yard.rounded(max(0, 12 + 5 * sin(Double(i) / 58) + 4 * yard.normal()), 1)
            mean = exp(0.1 + 0.3 * log(repairs + 1) + 0.35 * log(mean) + 0.02 * wind)
            repairs = count(mean)
            return [.text(Date(timeIntervalSince1970: 1_672_531_200 + 86_400 * Double(i)).formatted(.iso8601.year().month().day())), .number(random.rounded(0.04 + error, 3)), .number(ships), .number(trucks),
                    .number(waiting), .number(queue[1]), .number(repairs), .number(wind)]
        }
        return ExampleSheet(fileName: "Example Daily series", story: "Each row is one day of a made-up harbor.", columns: [
            .init(name: "day", meaning: "The date. It puts the rows in order."),
            .init(name: "change", meaning: "The change of the price of fuel since the day before, in percent. Calm and stormy times follow each other."),
            .init(name: "ships", meaning: "Ships that came in."),
            .init(name: "trucks", meaning: "Trucks that left. Most of the cargo of a ship leaves on the same day and the next."),
            .init(name: "waiting", meaning: "Hours that a ship waits. It is much longer while the harbor is blocked, which nobody wrote down."),
            .init(name: "queue", meaning: "Trucks in the queue. An extra team comes the day after a queue of more than 50."),
            .init(name: "repairs", meaning: "How many machines broke down."),
            .init(name: "wind", meaning: "The speed of the wind, in meters per second."),
        ], rows: rows, family: .linear, outcome: "", predictors: [], hasDates: true)
    }
}

extension SeriesKind {
    /// The data of its guide.
    var sheet: ExampleSheet { [.volatility, .vector, .regimes, .threshold, .counts].contains(self) ? .harbor() : .shop() }
}

extension HelpEntry {
    static let series = [
        HelpEntry("What these models need", "One numeric variable, measured at regular times: every month, every day, every hour. Put each time in its own row. Ordinary regression treats rows as unrelated; these models use the order."),
        HelpEntry("Where to find them", "On the **Model** screen, open **Time series** and choose a model. Choose the series at **Outcome**, and click **Fit Model**. The app fills in the date, the season and the settings, and you can change all of them. The results appear in **Results**, and every model stays in **Fitted Models**."),
        HelpEntry("Set the time", "The app takes the first date in your sheet. Choose another one at **Date or order**. The app finds out whether the dates are days, weeks, months, quarters or years. To turn daily rows into months, choose **Month** at **One value per**, and a sum or a mean. Without dates, a column of numbers or the order of the sheet works too."),
        HelpEntry("Gaps", "A missing month would shift everything after it, so the app stops and tells you which value is missing. **Fill gaps along a straight line** draws a line between the neighbors instead. Use it for a few gaps only."),
        HelpEntry("Which model", "For a forecast, start with **Find the best forecast model**. It compares ARIMA and exponential smoothing on values that were kept aside. Use **ARIMA** with explanatory variables if you also want to know what moves the series."),
        HelpEntry("What a series is made of", "**Structural model (state space)** shows the level, the slope and the season of a series at each time, and lets the effect of another variable change over time. Use it to see when something changed, and for forecasts with a season that shifts slowly."),
        HelpEntry("Explaining a series", "**Regression with autocorrelated errors** or **Newey–West errors** suit effects that come at once. **ARDL** suits effects that are spread over several steps, and the **error correction model** suits series that wander but keep together. Two series that both rise are not proof of an effect: check for a long-run relation first."),
        HelpEntry("Before and after", "**Interrupted time series** asks whether a series changed when something was introduced, such as a law or a repair. It needs many times before and after, not only two averages."),
        HelpEntry("Several series at once", "**Vector autoregression** suits series that influence each other in both directions and stay around fixed levels. **Vector error correction** suits series that wander. Both show what a shock to one series does to the others."),
        HelpEntry("Swings that come in waves", "If calm and stormy times follow each other, use **Volatility (GARCH)**. It forecasts how large the swings will be, not where the series goes."),
        HelpEntry("Different times, different rules", "**Markov switching** suits a series that changes between states that cannot be seen, such as normal times and a crisis. **Threshold autoregression** suits a series that behaves in another way once it has passed a certain value."),
        HelpEntry("Small counts", "For numbers of events, such as accidents in a day, use **Count series (INGARCH)**. Its forecasts are never below zero, and its intervals are whole numbers."),
        HelpEntry("Season", "A pattern that returns after a fixed number of steps: 12 for months, 4 for quarters, 7 for days. The app fills this in from the dates. The series should cover at least three seasons."),
        HelpEntry("Differences", "ARMA models suit a series that stays around one level. If it wanders or has a trend, model its changes instead: d = 1. More than two differences in all are hardly ever needed. The unit root tests under **Hypothesis Tests** help to decide."),
        HelpEntry("Logarithm", "Use it if the ups and downs grow with the level. Forecasts are turned back to the original units, where they are medians and their intervals are not symmetric."),
        HelpEntry("Autocorrelations", "Open **Autocorrelations of the series** to see how strongly values depend on those some steps before. In an AR(p) series the partial autocorrelations stop after lag p, and in an MA(q) series the autocorrelations stop after lag q."),
        HelpEntry("Check the forecasts", "**Keep the last values aside** fits the model without them and compares its forecasts with what happened. That says more than how well the model fits the past. Then click **Forecast Ahead** in the results to fit the same model to all values. MASE below 1 means better than simply repeating the last value, or the last season."),
        HelpEntry("Forecast intervals", "The value should fall inside the 95% interval 19 times in 20, if the series goes on as before. They cannot know about changes that never happened in the data."),
        HelpEntry("Comparing AICc", "Lower is better, but only among models of the same series with the same differences and the same scale. Do not compare the AICc of ARIMA with that of exponential smoothing. Keep the same number of last values aside in both instead, and tick the two models in **Fitted Models**."),
    ]
}
