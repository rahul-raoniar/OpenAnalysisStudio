import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

enum HelpTopic: String, CaseIterable, Identifiable {
    case start, data, distributions, plots, tests, beforeAfter, series, models, results, otherSoftware

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .start: "Getting started"
        case .data: "Preparing your data"
        case .distributions: "Fitting distributions"
        case .plots: "Making a plot"
        case .tests: "Choosing a test"
        case .beforeAfter: "Counts before and after"
        case .series: "Forecasting a time series"
        case .models: "Choosing a model"
        case .results: "Reading a model’s results"
        case .otherSoftware: "Other software"
        }
    }

    var symbol: String {
        switch self {
        case .start: "play.circle"
        case .data: "tablecells"
        case .distributions: "chart.bar.doc.horizontal"
        case .plots: "chart.xyaxis.line"
        case .tests: "checkmark.seal"
        case .beforeAfter: "arrow.left.arrow.right.square"
        case .series: "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .models: "function"
        case .results: "chart.bar.xaxis"
        case .otherSoftware: "arrow.left.arrow.right"
        }
    }
}

/// A page of the Help window.
enum HelpDestination: Hashable {
    case topic(HelpTopic), guide(Guide), test(HypothesisTest), plot(PlotKind), series(SeriesKind)

    var title: LocalizedStringResource {
        switch self {
        case .topic(let topic): topic.title
        case .guide(let guide): guide.title
        case .test(let test): test.info.title
        case .plot(let kind): kind.title
        case .series(let kind): kind.title
        }
    }

    var symbol: String {
        switch self {
        case .topic(let topic): topic.symbol
        case .guide(let guide): guide.symbol
        case .test(let test): test.family.symbol
        case .plot(let kind): kind.symbol
        case .series(let kind): kind.symbol
        }
    }
}

/// What the Help window shows. Every way of opening it goes through `show`.
struct HelpState {
    private(set) var page = HelpDestination.topic(.start)
    /// Changes each time a page is asked for, even the page already shown, so that a search ends.
    private(set) var requests = 0

    mutating func show(_ topic: HelpTopic) { show(.topic(topic)) }

    mutating func show(_ page: HelpDestination) {
        self.page = page
        requests += 1
    }
}

/// A heading with its paragraph: the unit that pages are made of and that search finds.
struct HelpEntry {
    struct Match: Identifiable {
        let id: Int
        let page: HelpDestination
        let entry: HelpEntry
    }

    let title: LocalizedStringResource
    let text: LocalizedStringResource

    init(_ title: LocalizedStringResource, _ text: LocalizedStringResource) {
        self.title = title
#if os(Windows)
        // The menus, keys and a few buttons are called differently there.
        self.text = WindowsWords.of(text)
#else
        self.text = text
#endif
    }

    /// The entries that contain every word of `query`, those with all of them in the title first.
    static func matches(_ query: String) -> [Match] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        // Nobody types the dash of names such as Holt–Winters.
        func plain(_ text: String) -> String { text.replacing("–", with: "-").replacing("’", with: "'") }
        func holds(_ text: String) -> Bool { let text = plain(text); return words.allSatisfy { text.localizedStandardContains(plain($0)) } }
        let found = (HelpTopic.allCases.flatMap { topic in topic.entries.map { (HelpDestination.topic(topic), $0) } } + HypothesisTest.allCases.map { (.test($0), HelpEntry($0.info.title, $0.info.use)) } + PlotKind.allCases.map { (.plot($0), HelpEntry($0.title, $0.use)) } + SeriesKind.allCases.flatMap { kind in kind.entries.map { (.series(kind), $0) } } + Guide.all.map { (.guide($0), $0.entry) }).enumerated().compactMap { i, item in
            let title = String(localized: item.1.title)
            let text = String(localized: item.1.text).replacing("**", with: "")
            return holds(title + " " + text) ? (match: Match(id: i, page: item.0, entry: item.1), isInTitle: holds(title)) : nil
        }
        return (found.filter(\.isInTitle) + found.filter { !$0.isInTitle }).map(\.match)
    }
}

extension HelpTopic {
    /// The sections of the page.
    var entries: [HelpEntry] {
        switch self {
        case .start: HelpEntry.start
        case .data: HelpEntry.data
        case .distributions: HelpEntry.distributions
        case .plots: HelpEntry.plots
        case .tests: HelpEntry.tests
        case .beforeAfter: HelpEntry.beforeAfter
        case .series: HelpEntry.series
        case .models: HelpEntry.models
        case .results: HelpEntry.results
        case .otherSoftware: HelpEntry.otherSoftware
        }
    }
}

extension HelpEntry {
    static let start = [
        HelpEntry("For every field of research", "The app brings many statistical models together in one place: for measurements, yes or no outcomes, counts, ordered and unordered categories, and durations. They are used in health, engineering, economics, ecology, the social sciences and many other fields. Any table of data will do."),
        HelpEntry("1. Open your data", "Choose **File > Open Data File or Saved Models** (⌘O) and pick an Excel .xlsx or a CSV file. The first row must hold the variable names, with one observation in each row below. To use other data, click **Change File** above the table, or **Remove** to start again. Both clear the current model, and neither changes the file on your Mac. Without a file, **Fit a Model**, **Run a Test** or **Draw a Plot** on the Data screen opens an example with made-up data."),
        HelpEntry("2. Check the variable types", "The Data Types screen shows what each column was read as. Change any type that is wrong, such as a severity code of 1, 2, 3 that was read as a number."),
        HelpEntry("3. Look at the numbers", "The Descriptive Statistics screen summarises every variable. Look for impossible values, such as a speed of 999, before you fit a model."),
        HelpEntry("4. Fit distributions, test or plot, if you like", "**Distribution Fitter** finds the distribution that describes a variable best, **Hypothesis Tests** compares groups and checks relationships, and **Visualize** draws plots. None of them is needed for a model."),
        HelpEntry("5. Fit a model", "Every model has its own guide under **Models** in this window, with an example data sheet. **Try This Example** in a guide opens that sheet with every choice filled in, and tests and plots have the same button. On the Model screen, open a group with **+** and select a model. Then choose the outcome and the explanatory variables, and click **Fit Model**. Select several models of the group to compare them. To forecast a variable measured every day, month or year, open **Time series**. If something is missing, the bar at the bottom says what. While a slow model is being fitted, a panel shows one block for each part of the work and fills it when that part is done: your model, the test of each variable and the average effects. The line under it shows the current search climbing. The parts can take different times. **Stop** ends the fit and keeps your choices."),
        HelpEntry("6. Read the results", "The Results screen has the coefficients, tests, marginal effects where they apply, plots, and a form for predictions. After a comparison it shows the ranking first. Click **Open** to see one model, and **Back to Comparison** to return."),
        HelpEntry("7. Go back to earlier models", "Every model you fit is kept on the **Fitted Models** screen until you open other data or quit. Click a name to change it, and **Open** to see the results again. Tick two or more to see their coefficients side by side."),
        HelpEntry("7. Use the results elsewhere", "**Copy Table** puts a table on the clipboard as it is shown, ready for Word or Excel. The **Save** menu at the top right of the Results screen saves every table of the model to Excel or CSV with all digits. **Save Plot** first asks for the size, the resolution (DPI), the size of the axis labels and tick labels and the words on the axes, shows the result, and then saves a PDF or a PNG image on a white background."),
        HelpEntry("8. Save a model to open later", "Choose **Save Model to Open Later** in the **Save** menu of the Results screen, or **File > Save Fitted Models** (⌘S) for all of them. Open the .oasmodel file like a data file, or double-click it: the summary, tables, plots and predictions are there at once, without fitting again. The file contains your data as well, so share it only with people who may see the data."),
        HelpEntry("Finding help", "Click the **?** icon at the top right of the main window to open the page for the screen you are on, or press ⌘?. To look something up, type in **Search Help** at the top of this window. Model names work too."),
        HelpEntry("Your file is safe", "The app only reads your file. It never changes it, and your data stays on this Mac."),
    ]

    static let data = [
        HelpEntry("Changing a type", "Use the menu on each card of the Data Types screen. The app offers only types that the column's values allow. A link on the card takes you back to the type it found."),
        HelpEntry("Numeric", "Measurements and counts, such as weight or the number of visits."),
        HelpEntry("Binary", "Exactly two values, such as Yes and No, or 0 and 1."),
        HelpEntry("Categorical", "Several named groups. In a model, each category is compared with a reference category, which you can change on the Model screen."),
        HelpEntry("Ordered categories", "Some categories look ordered, such as low, medium and high. The app never decides the order for you. You set it yourself when you choose an ordered model."),
        HelpEntry("Descriptive statistics", "They use every value that is present in a column, so they can cover more rows than a model does. Quartiles are interpolated as in R, Python and Excel. Skewness is 0 for a symmetric variable and positive for one with a long right tail."),
        HelpEntry("CSV files", "Values can be separated by commas, semicolons or tabs. Put text that contains the separator in quotation marks. Write numbers without thousands separators, as 12000 and not 12,000. Write dates as 2024-03-01: other forms, such as 03/01/2024, mean different days in different countries, so they are read as text."),
        HelpEntry("Missing values", "Leave the cell empty. Rows with a missing value in any variable the model uses are left out, and the Results screen shows how many rows were used."),
    ]

    static let distributions = [
        HelpEntry("What the fitter does", "Open **Distribution Fitter**, choose a numeric variable and click **Fit Distributions**. Each distribution is fitted by maximum likelihood, and then they are ranked. Use it to choose a distribution for a simulation or a design value, or to see which kind of model may suit an outcome."),
        HelpEntry("Which distributions to compare", "**Popular** compares the best known ones, **All suitable** the whole catalogue, and **My choice** only those you select. Distributions that cannot produce your values are listed under **Not fitted** with the reason, such as values of 0 for the gamma distribution."),
        HelpEntry("Counts or measurements", "Whole numbers can be counts, such as visits, or rounded measurements, such as minutes. The app guesses from the values, and you can change it. The two kinds are never ranked together, because their likelihoods are on different scales."),
        HelpEntry("The ranking", "AICc rewards a good fit and penalises extra parameters. The lowest is best. A star marks every distribution within 2 units of the best: the data cannot clearly tell these apart, so choose among them by what makes sense for your subject. The weight shares 100% among the fitted distributions. The more distributions you compare, the more easily one comes first by luck."),
        HelpEntry("The p-value", "It tests whether the values could come from that distribution. A small one, such as below 0.05, speaks against it. A large one does not prove it. With thousands of rows nearly every distribution is rejected, even one that is good enough in practice, and with few rows hardly any. Judge the fit by the plots too."),
        HelpEntry("How the p-values are calculated", "The parameters are estimated from the same values that are tested, and the p-values of printed tables are then too large. The app draws 999 samples from the fitted distribution, fits each of them again, and counts how many lie as far from their fit as your values do. The five best get a p-value at once; click **Calculate** for others. Counts use the chi-squared test, whose p-value is approximate."),
        HelpEntry("Anderson–Darling, Cramér–von Mises, Kolmogorov–Smirnov", "All three measure the distance between the values and the distribution, and smaller is better. Anderson–Darling gives the tails more weight and usually finds a poor fit most easily. Its p-value is the one in the ranking."),
        HelpEntry("No best fit of its own", "Some distributions contain a simpler one as a limit. Student’s t turns into the normal when its degrees of freedom grow without end. If your values fit best at such a limit, there is nothing to estimate, and the simpler distribution is the one to use."),
        HelpEntry("Location and scale", "Distributions of positive values start at 0 here and have no extra parameter that shifts them. Programs that add one, such as SciPy unless it is told not to, give other estimates."),
        HelpEntry("Rounded values", "Values that are rounded so much that many are equal can be rejected by these tests for that reason alone."),
    ]

    static let plots = [
        HelpEntry("Read values from a plot", "Point at a bar, a point, a line, a box or a cell to see its values, and click to keep them. Drag across a part of the plot to count its rows and see their averages. **Show values on hover** turns this off. Saved images never show it."),
        HelpEntry("Time series", "Choose a date at **Date or time**. The rows are grouped by hour, day, week, month, quarter or year, and weeks start on Monday. Without **Values** the plot counts rows; with a variable there it can also show its sum or mean. Counts and sums are 0 in periods without rows, and means leave them out. **Moving average** adds a thicker line that smooths the ups and downs."),
        HelpEntry("Numbers on bars", "**Bar labels** puts the count, the proportion or both on each bar of a bar chart or histogram, and **Label position** sets them above the bar, inside at the top, in the middle or at the base. Above stacked bars stands the total of the stack."),
        HelpEntry("Draw a plot", "Open **Visualize**, click a kind of plot and choose its variables. The plot changes at once. Fields marked optional can stay empty."),
        HelpEntry("Compare groups", "Choose a variable at **Color by** to draw each category in its own color, or at **One panel per** to give each category a panel of its own."),
        HelpEntry("Save a plot for a paper", "Click **Save** on the plot. You can set the width, the height, the resolution (DPI), the size of the text and the labels of both axes. Journals often ask for 300 DPI or more. PDF stays sharp at every size."),
        HelpEntry("Plots of a model", "Plots that belong to a fitted model, such as residuals or the ROC curve, are on the **Results** screen."),
    ]

    static let tests = [
        HelpEntry("What a test does", "A test starts from a null hypothesis, such as “both groups have the same mean”, and asks how surprising the data would be if it were true. The p-value is that chance. A small one, usually below 0.05, speaks against the null hypothesis. A large one does not prove that it is true."),
        HelpEntry("Find the right test", "Count the samples first: one sample against a value you name, two samples, or more than two. Then ask what you compare: means, medians, proportions or variances. The screen and this window list the tests in that order. Tests of relationships, checks of the data, and tests of several outcomes have groups of their own."),
        HelpEntry("Parametric or nonparametric", "**Parametric** tests assume a kind of distribution for the values, usually the normal one. They find a difference more easily when that is about right. **Nonparametric** tests mostly use ranks or counts, and suit few rows, skewed values and extreme values. Each test names its alternative of the other kind."),
        HelpEntry("z-test or t-test", "The difference is not the size of the sample. A z-test needs the standard deviation of the whole population, known from elsewhere. If it comes from your data, as nearly always, use the t-test for small and large samples alike."),
        HelpEntry("Two samples or pairs", "Use a test for pairs if both values come from the same rows, such as one person before and after. Use a two-sample test if they come from different people or things."),
        HelpEntry("More than two groups", "Do not run many t-tests. Use one test for all groups, such as Welch’s ANOVA. The table of comparisons below its result shows which groups differ, and is already corrected for making many comparisons."),
        HelpEntry("One-sided or two-sided", "At **Alternative**, keep **Different** unless you decided before seeing the data that only one direction matters."),
        HelpEntry("Effect size", "The p-value does not say how large a difference is. Report the estimate with its confidence interval, or an effect size such as Cohen’s d, too."),
        HelpEntry("Many tests", "One test in twenty gives a p-value below 0.05 by chance alone. Decide on your tests before you look, and report all of them."),
        HelpEntry("Save the result", "**Copy Summary** copies the answer in one sentence. **Save** writes a report for Word or PDF, or all tables with every digit for Excel or CSV."),
    ]

    static let beforeAfter = [
        HelpEntry("What it is for", "The **Before and After** screen asks how many events an intervention prevented: crashes after a junction was rebuilt, falls after a training, infections after a new rule. Three methods there work with counts. The screen also lists **Difference-in-differences**, for measurements, yes or no outcomes and counts, and **Interrupted time series**, for one series. Those two are models, so they open on the Model screen."),
        HelpEntry("Lay out your data", "One row for each unit and period, such as one junction in one year, with the number of events. One column says whether the unit gets the intervention at any time, and it is the same in all its rows. Units that start at different dates do not fit here."),
        HelpEntry("Before and after only", "Compares the two counts and nothing else. If the data also hold units without the intervention, choose the variable that tells them apart, and they are left out. It is a first look: if events became rarer everywhere, that counts as effect too."),
        HelpEntry("Comparison group", "Takes the change in similar units without the intervention as what would have happened anyway. With three or more periods before the start, the app checks whether both groups moved alike. The comparison group must not be changed by the intervention itself, for example if traffic moves to other roads."),
        HelpEntry("Regression to the mean", "Places are often chosen because their last counts were high. Part of such a count is chance, so it tends to fall again without any work. A simple comparison then shows an effect that is not there."),
        HelpEntry("Empirical Bayes", "Takes that fall out. A model of the other units says what is usual for such a place, and the expected number lies between the model and the place’s own count. The model can be fitted here, or you can bring expected numbers and the overdispersion α from a model made elsewhere. Use as many reference units as you can, 200 or more if possible."),
        HelpEntry("Which units can be the reference", "Units like the chosen ones, including some with counts just as high. If every unit with a high count got the intervention, those left over look too safe and rise again later, and a real effect comes out too small. In simulations with the 25 highest of 150 units, a true ratio of 0.80 came out as 0.90. With half of the 50 highest, it was 0.80. If you cannot avoid this, choose **All units before the start**."),
        HelpEntry("All units before the start", "A second way to get the expected numbers in Empirical Bayes. The model is fitted to the periods before the start, of the chosen and the other units together, so high and low counts are both in it. The other units are then compared with their own expected numbers, which shows the general trend. Use it if the chosen units were picked from the same list as the others because of their counts. It needs events after the start in the other units, and both groups must follow the same trend. In the same simulations with the 25 highest it gave the true 0.80."),
        HelpEntry("Effect ratio", "The events that happened, divided by those expected without the intervention, with a small correction. 0.80 means 20% fewer. For crashes it is known as the crash modification factor (CMF)."),
        HelpEntry("Which limits to choose", "Keep the log scale: in simulations its 95% limits held the true effect about 95% of the time also with few events. The variance formulas of Hauer (1997) and of the Highway Safety Manual (2010) are there to match other reports. The app is independent and not endorsed by AASHTO, the publisher of the manual."),
    ]

    static let models = [
        HelpEntry("Start from the outcome", "The kind of outcome you want to explain decides which models fit."),
        HelpEntry("Compare models", "Select two or more models in a group, choose the outcome and variables once, and click **Compare**. Each model is fitted and ranked, and a progress bar shows how many are done. Only one group can be used at a time, because models of different kinds of outcome cannot be compared. Click **Clear** to use another group. Zero-inflated models and heterogeneous CMP have a second list of variables: for the extra zeros, and for the dispersion. A row with a missing value in any chosen variable is left out of every model, so that the ranking is fair."),
        HelpEntry("Interactions", "Add an interaction if the effect of one variable may depend on another, such as a treatment that works better for older people. Choose both as explanatory variables, pick them under **Interactions** and click **Add**. Two numbers, a number with categories, and two sets of categories all work, and a model can have several pairs. Every combination of two categories needs rows; if one has none, the app names it. Interactions are available for linear, logit, probit, Poisson and negative binomial models without random effects. If a comparison includes another model, they are not offered."),
        HelpEntry("Random effects", "Use a random intercept when several rows come from the same site, person or other group. Rows of one group are alike, and ignoring that usually makes standard errors too small. Open **Random effects** on the Model screen, select **Random intercept and slopes** (**Random intercept** for Cox), and choose the variable that names the groups. It is available for linear regression, logit, probit, Poisson, negative binomial, Poisson–Lindley, NB–Lindley, both CMP models, ordered logit, ordered probit, multinomial logit, multinomial probit, exponential, Weibull, log-normal, log-logistic and Cox models. In the zero-inflated models you choose them for the expected count, for the chance of an extra zero, or for both, up to three in all. In the multinomial models you choose the intercepts and slopes for each outcome category, up to three in all. The groups need several rows each, and with fewer than about 20 groups the results are less reliable. If the groups do not differ, the app tells you to use the model without random effects."),
        HelpEntry("Random slopes", "Use a random slope when the effect of a variable may differ between groups, such as a treatment working better at some clinics than at others. Tick the variable under **Effects that differ between groups**. The variable must vary within the groups, preferably in 20 or more of them. A group can have up to three random effects, counting the intercept, because data can rarely tell more apart. In the multinomial models, random parameters with the groups as the panel variable allow up to ten. In the linear mixed-effects model a fit takes a moment. In the other models each further effect multiplies the calculation time: a fit with two takes about a second for a few hundred rows; with three it can take half a minute or more, and **Stop** ends it. The Cox model has a random intercept only."),
        HelpEntry("Correlated or independent", "Correlated random effects are the usual choice: groups with a higher intercept may also have a stronger or weaker slope. With independent effects the results depend on where a variable has its zero, so choose them only when the correlations cannot be estimated. If a variance is estimated as zero, or a correlation as 1 or −1, the app says which part to leave out."),
        HelpEntry("Random parameters", "Use random parameters when the effect of a variable may differ from one row to the next for reasons that were not measured, such as price mattering more to some people than to others. Open **Random effects** on the Model screen, select **Random parameters**, and choose a distribution for each coefficient that differs. They are available for linear regression, logit, probit, Poisson, negative binomial, Poisson–Lindley, NB–Lindley, both CMP models, ordered logit, ordered probit, multinomial logit, multinomial probit, exponential, Weibull, log-normal and log-logistic models. The zero-inflated models have them too, for the coefficients of the expected count. In the multinomial models you choose the coefficients for each outcome category, and random constants need a panel variable."),
        HelpEntry("Correlated random parameters", "With **Independent**, the random parameters vary separately. The results then depend on where a variable has its zero, or which category is the reference. With **Correlated**, those on whom one variable has a strong effect may also react more, or less, to another. All normal and lognormal coefficients are then correlated with each other; uniform and triangular ones stay independent. Correlations need much data and many units with several rows. Compare both choices: the Tests section shows whether the correlations improve the model. Some correlations can never be estimated, such as that of the constant and a yes-or-no variable without a panel variable, and the app then says so."),
        HelpEntry("Panel variable", "If the same person or site appears in several rows, choose the variable that names it. Its rows then share their random coefficients, which makes them much easier to estimate. Without a panel variable, a random constant and random coefficients of variables with two values are hard to tell apart from the error of the model: the app warns, and it refuses a normal constant in linear regression, probit, ordered probit and log-normal models, where it cannot be done at all, and any random constant in NB–Lindley."),
        HelpEntry("Choosing a distribution", "**Normal** is the usual choice. **Uniform** and **triangular** keep every coefficient within limits. **Lognormal** gives everyone a coefficient of the same sign, which suits effects such as cost; choose the sign yourself. The app always reports the mean and the standard deviation. Some programs report the half-width of uniform and triangular distributions instead, which is 1.73 and 2.45 times the standard deviation. In count models a lognormal coefficient can make the expected count infinite; the app then leaves out marginal effects and predictions and says why."),
        HelpEntry("Draws", "These models are fitted by simulation: the likelihood is averaged over many draws of the random coefficients. Halton draws spread evenly and are not random numbers, so the same choices always give the same results, on any Mac. More draws are more precise and take longer. Under the coefficients, **Check** fits the model again with twice the draws and shows how much each result changes. If there are too few, a button above the results fits the model again with more, or with placed draws."),
        HelpEntry("Placed draws and more than five random parameters", "With ordinary draws, few land near the coefficients that fit the rows of one unit, above all for counts, units with many rows, or many random parameters. Placed draws first look for these values in every unit, put most of the draws around them, and correct for it with weights, so the model stays the same. Zero-inflated, CMP and NB–Lindley models start with them, because a few hundred Halton draws are often too few there, and linear regression always uses them. With a panel variable, up to ten coefficients can then be random. Each one adds a number to estimate, and correlated ones add many more: ten correlated coefficients have 55. As a rough guide, have 25 units for each of these numbers. Such models can take many minutes, and **Stop** ends a fit at any time. If a standard error is still uncertain, a note above the results names it."),
        HelpEntry("Models that are not ranked", "A model that does not suit the data is listed below the ranking with the reason. Cox is always listed there, because its likelihood is on a different scale. CMP and heterogeneous CMP often are: they cannot describe counts that vary much more than Poisson, and then they have no estimate at all. Negative binomial can."),
    ]

    static let results = [
        HelpEntry("In plain words", "The clearest results in sentences, strongest first. They cover coefficients with a p-value below 0.05 and list the others, for which the data are not clear. Use the tables for the full picture."),
        HelpEntry("Coefficient", "The change in the model's scale for a one-unit increase in a numeric variable, or for moving from the reference category to the one shown. The sign gives the direction. For most models the size is easier to read from the ratio or the marginal effect."),
        HelpEntry("Ratios", "Odds, rate, time and hazard ratios multiply. 1.20 means 20% higher and 0.80 means 20% lower, with the other variables held fixed."),
        HelpEntry("p-value and 95% interval", "A small p-value means the data would be surprising if the variable had no effect. It does not say that the effect is large or important. The interval shows the range of effects that fit the data."),
        HelpEntry("Average marginal effects", "The average change in the probability or the expected count, in the outcome's own units. They are often the clearest numbers to report. The plot above the tables shows them with their 95% intervals. Choose points or bars, the variables, the outcomes, the colors and the order, and select **Save Plot** for a PDF or PNG image."),
        HelpEntry("Related rows", "Rows of one place or person are often alike, and ordinary standard errors then are too small. Choose the variable that marks them, and the standard errors allow for it. The coefficients do not change. This works well with about 30 groups or more, and with at least 10 groups on each side of a comparison."),
        HelpEntry("Effect of the intervention", "In a comparison of two groups before and after (a difference-in-differences), the effect is how much the group with the intervention changed beyond what its own past and the change in the other group lead one to expect. For counts, the **effect ratio** says it as a factor: 0.80 means 20% fewer events than expected. For crashes this is known as the crash modification factor (CMF). It is the effect of the intervention only if both groups would have changed alike without it. Nobody can check that. The app checks what can be checked: whether the gap between the groups was steady **before** the start. A large p-value there does not prove that the groups were alike, because small data sets often miss a real difference. If there are fewer than about 10 units in the smaller group, the limits are much too narrow. If units were chosen because their last numbers were unusually high, part of the change would have come by itself, and this model does not remove that."),
        HelpEntry("Interactions", "A row with × says how much the coefficient of one variable changes with the other. The coefficient of a variable in an interaction holds only where the other variable is 0 or at its reference category, so do not read it as the effect for all rows. The **average marginal effects** give that, and their rows with × give the interaction on the scale of the outcome. In a model that is not linear, the two can differ and even have opposite signs (Ai & Norton, 2003). Under **Tests**, the row with × shows whether the effect of one variable depends on the other, and each variable is tested together with its interactions."),
        HelpEntry("Random intercept", "Coefficients compare rows of the same group. For binary and ordered outcomes, odds ratios over all groups together are closer to 1 than those within a group; for counts and durations the ratios are the same. Marginal effects and predictions are averaged over the groups, so they describe the whole population. The standard deviation between groups shows how much the groups differ. The intraclass correlation is the share of the unexplained variance that lies between them. Counts have none, because their variance depends on the mean."),
        HelpEntry("Random slopes", "The coefficient is the average effect over the groups, and the standard deviation shows how much the effect differs between them. With an average of 0.3 and a standard deviation of 0.2, the effect lies between about −0.1 and 0.7 in 95% of groups. The correlation says whether groups with a higher intercept have stronger or weaker slopes; it applies where the variable is 0, so it changes if you shift the variable. There is no intraclass correlation, because the share of variance between groups then differs from row to row."),
        HelpEntry("Random parameters", "The coefficient of a random parameter is its mean, and the standard deviation shows how much it differs. “Above 0” is the share of rows, or of panel units, whose coefficient is positive: with a mean of 0.3 and a standard deviation of 0.4, the effect is positive for 77% and negative for 23%. With correlated random parameters, a correlation of 0.5 between two coefficients says that a high value of one tends to go with a high value of the other. A ratio belongs to a row with the mean coefficient and is not the average ratio. Marginal effects and predictions are averaged over the draws. The log-likelihood is simulated, so a difference in AIC of 1 or 2 between two such models means little."),
        HelpEntry("No standard errors", "If the data cannot tell some parameters apart, their standard errors would be misleading. The app then shows a dash for them and names the likely cause. Use fewer random parameters, or a panel variable."),
        HelpEntry("p at most", "Tests of variances are special, because a variance cannot be below zero. When one variance is tested, the app uses the exact large-sample distribution. When two or more are tested at once that distribution has no simple form, so the app shows the largest p-value it could be."),
        HelpEntry("Random intercept for durations", "It is a shared frailty on the log-time scale: every duration in a group is multiplied by the same factor, so some groups have longer durations throughout. Its standard deviation is on the scale of log time. Programs with frailty models often put the frailty on the hazard instead; for a Weibull model with a log-normal frailty, multiply this standard deviation by the shape p to get theirs. The predicted duration is the median over all groups."),
        HelpEntry("Extra zeros and dispersion", "Zero-inflated models have a second table for the chance that a row is zero for a separate reason. Heterogeneous CMP has one for the dispersion. A variable can appear in both parts. Marginal effects and predictions combine them."),
        HelpEntry("Random effects for zero-inflated counts", "Groups can differ in the expected count, in the chance of an extra zero, or in both, and each has its own standard deviation. The effect of a variable on either part can differ too. Random slopes of the extra zeros need 50 or more groups, because the data do not say which zeros are extra ones. The odds ratios of the extra zeros compare rows of the same group; the rate ratios hold for all groups together. If one standard deviation is estimated as zero, or a zero-inflated negative binomial needs no overdispersion beside the groups, the app names the simpler model. A chance of an extra zero can only be told apart between groups that have both zeros and other counts in some of their rows."),
        HelpEntry("Random effects for CMP", "Groups can differ in the expected count: every count of a group is higher or lower by the same factor. The dispersion describes how much the counts vary within a group. The effect of a variable can differ between groups too. Without these random effects, differences between groups look like extra variation, so the dispersion often changes when you add them. The same holds for random parameters: ν then describes the variation around the expected count of each row. Without a panel variable, a random constant and ν both describe extra variation, so use a panel variable if you have one."),
        HelpEntry("AIC and BIC", "Use them to compare models of the same outcome on the same rows. Lower is better."),
        HelpEntry("Comparing models", "A comparison fits every selected model with the same variables and the same rows, then ranks them. AIC and BIC reward fit and penalise extra parameters, BIC more strongly. The log-likelihood has no penalty, so it favours models with more parameters. An AIC difference below about 2 is too small to prefer one model. A better rank does not make a model right: check that its results and plots make sense too."),
        HelpEntry("Side by side", "The Fitted Models screen shows several models in one table. It says when their AIC cannot be compared, because the outcome or the rows differ. Models with different variables often have different rows, because of missing values."),
        HelpEntry("Each variable", "A likelihood ratio test (F test in linear regression) of the whole variable, with all its categories together. Use it, not single categories, to decide whether a categorical variable matters."),
        HelpEntry("VIF", "How much a variable overlaps with the others. Above 5 to 10, its coefficient is hard to separate from theirs."),
        HelpEntry("Association, not cause", "In observational data, an effect may come from something that was not measured."),
    ]

    static let otherSoftware = [
        HelpEntry("How the results were checked", "Every model is compared with R and Python on the same data, number by number. No package used for these checks has the two Lindley models, so they were compared with likelihoods written separately in R and Python."),
        HelpEntry("Why numbers can differ", "Statistics programs define a few things differently. If a result here does not match another program, look for one of the reasons below."),
        HelpEntry("Tied durations in Cox", "This app uses Efron's method, as R does. Some programs use Breslow's by default, so their results can differ slightly."),
        HelpEntry("Exponential and Weibull", "This app shows effects on the duration, so a positive coefficient means a longer one. Some programs show effects on the hazard instead, where a positive coefficient means a shorter one. Log-likelihoods of duration models can also differ by a constant, and then AIC and BIC differ too."),
        HelpEntry("AIC and BIC in linear regression", "This app counts the error variance as a parameter, as R does. Programs that leave it out show an AIC that is lower by 2."),
        HelpEntry("Linear mixed effects", "Linear regression with a random intercept or random slopes is the model that other programs call a linear mixed effects model. This app uses maximum likelihood. Some programs use REML by default, such as R's lme4 and nlme, which gives slightly larger variances when there are few groups. Switch REML off there before you compare."),
        HelpEntry("Random intercept and slopes", "The linear mixed-effects model needs no approximation. For the other models the app integrates over the random effects until the result no longer changes. Many programs use an approximation by default, such as the Laplace method of R's lme4, or a fixed number of points. Ask them for more points, such as nAGQ = 25 in lme4, before you compare. With random slopes lme4 offers only the Laplace method; R's GLMMadaptive allows more points."),
        HelpEntry("Random intercept in Cox", "This is a normal shared frailty, estimated with the Laplace approximation of the integrated partial likelihood, as in R's coxme. Some programs use a gamma frailty by default, or estimate the variance in another way, and then the results differ. As in those programs, the standard errors of the coefficients take the estimated standard deviation between groups as given."),
        HelpEntry("Random parameters", "Results of simulated models depend on the draws. Programs use different numbers and kinds of draws, so results agree only roughly unless both use many. This app uses Halton sequences with the primes 2, 3, 5, 7 and 11, leaves out the first 100 elements, and gives each row or panel unit its own part of the sequence. Placed draws are scrambled Sobol numbers, moved by importance sampling. Tests of standard deviations allow for the fact that these cannot be negative; programs that do not show larger p-values."),
        HelpEntry("Dispersion in CMP", "Here ν above 1 means less variation than Poisson. Some programs report 1/ν instead."),
        HelpEntry("Quartiles", "They follow the rule used by R, Python and Excel. Other rules give slightly different values."),
        HelpEntry("NB–Lindley and Bayesian studies", "The Lindley parameter θ and the constant both set the average count, and data can hardly tell them apart. Bayesian studies handle this with a prior that keeps the Lindley mean near 1. This app holds it at exactly 1, which makes θ = √2, and estimates everything else by maximum likelihood."),
        HelpEntry("Reference categories", "The app starts with the first category. A program that starts with another one shows different coefficients for the same model. Change the reference on the Model screen."),
    ]
}

extension ModelFamily {
    var advice: LocalizedStringResource {
        switch self {
        case .linear: "For a measurement such as speed or cost, when each row is independent of the others. If several rows come from the same person, site or other group, add a random intercept or random slopes, which makes it a linear mixed effects model. Coefficients can also be random parameters."
        case .mixed: "For measurements taken several times at the same site or on the same person. Rows from one group are alike, and ignoring that usually makes standard errors too small. Each group gets its own intercept, and the effects of variables can differ between groups too."
        case .logit: "For an outcome with two values. Results can be read as odds ratios."
        case .probit: "Like logit, but with normal errors. The two usually lead to the same conclusions."
        case .poisson: "For counts. It assumes the variance equals the mean. Add an exposure, such as segment length, to model rates."
        case .negativeBinomial: "For counts that vary more than Poisson allows, which is common. If the app finds no extra variation, it tells you to use Poisson."
        case .poissonLindley: "For counts with many zeros and a long tail. The extra variation is fixed by the mean instead of estimated, so it suits some data very well and other data badly. Compare its AIC with negative binomial."
        case .negativeBinomialLindley: "Negative binomial–Lindley. For counts with a great many zeros and a few very large counts. It adds a Lindley-distributed effect to the negative binomial, so it always assumes strong extra variation. If your data have less, the app tells you to use a simpler model. Compare its AIC with negative binomial."
        case .zeroInflatedPoisson: "For counts with more zeros than Poisson expects. It assumes some rows are zero for a separate reason, so use it only when such a reason makes sense. You can choose variables that explain it."
        case .zeroInflatedNegativeBinomial: "Zero-inflated, for counts that also vary more than Poisson allows. Compare its AIC with the plain negative binomial, which often explains many zeros on its own."
        case .cmp: "Conway–Maxwell–Poisson. For counts that vary less than Poisson allows, which negative binomial cannot describe, and also for moderate extra variation. It is slower than the other count models."
        case .heterogeneousCMP: "CMP in which the dispersion depends on variables you choose, for example when counts at signalised sites are steadier than elsewhere."
        case .orderedLogit: "For categories from low to high. It assumes each variable has the same effect at every step of the scale. The Tests section of the results checks that."
        case .orderedProbit: "Like ordered logit, but with normal errors."
        case .multinomialProbit: "Like multinomial logit, but with normal errors. The two usually lead to the same conclusions. The errors of the categories are independent, so this model does not show which categories are close substitutes. With random effects or random parameters it takes much longer than the multinomial logit, from seconds to several minutes."
        case .multinomial: "For categories with no order, or when the ordered models' assumption looks wrong. It estimates a separate set of coefficients for each category except the base. It assumes that the odds between two categories do not depend on the others."
        case .exponential: "The simplest duration model. It assumes the chance of ending does not depend on how long the duration has lasted, which is rarely true. It can predict a median duration."
        case .logNormal: "For durations whose chance of ending first rises and then falls, as is common for repair and recovery times. Compare its AIC with the other duration models."
        case .logLogistic: "Similar to log-normal, but it allows for more very long durations."
        case .weibull: "For durations such as waiting or survival time. It assumes the chance of ending rises or falls steadily over time, and it can predict a median duration."
        case .cox: "For durations, without assuming a shape over time. It assumes that hazard ratios stay constant over time. The Tests section of the results checks that."
        }
    }
}
