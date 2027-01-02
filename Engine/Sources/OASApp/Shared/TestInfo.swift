import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension HypothesisTest.Family {
    var title: LocalizedStringResource {
        switch self {
        case .oneSample: "One sample"
        case .twoSamples: "Two samples"
        case .moreSamples: "More than two samples"
        case .relationships: "Relationships"
        case .checks: "Checks of the data"
        case .timeSeries: "Time series"
        case .severalOutcomes: "Several outcomes and survival"
        }
    }
    var symbol: String {
        switch self {
        case .oneSample: "circle"
        case .twoSamples: "circle.lefthalf.filled"
        case .moreSamples: "circle.grid.2x2"
        case .relationships: "point.topleft.down.to.point.bottomright.curvepath"
        case .checks: "checklist"
        case .timeSeries: "calendar"
        case .severalOutcomes: "square.stack.3d.up"
        }
    }
    var color: Color {
        switch self {
        case .oneSample: .blue
        case .twoSamples: .purple
        case .moreSamples: .green
        case .relationships: .orange
        case .checks: .teal
        case .timeSeries: .brown
        case .severalOutcomes: .pink
        }
    }
    /// The tests of the family under their topics, in the order of the list.
    var topics: [(topic: HypothesisTest.Topic, tests: [HypothesisTest])] {
        var topics: [(topic: HypothesisTest.Topic, tests: [HypothesisTest])] = []
        for test in HypothesisTest.allCases where test.family == self {
            if let i = topics.firstIndex(where: { $0.topic == test.topic }) { topics[i].tests.append(test) } else { topics.append((test.topic, [test])) }
        }
        return topics
    }
}

extension HypothesisTest.Topic {
    var title: LocalizedStringResource {
        switch self {
        case .mean: "Mean"
        case .median: "Median and ranks"
        case .proportion: "Proportion"
        case .variance: "Variance"
        case .rate: "Rate of a count"
        case .distribution: "Whole distribution"
        case .pairs: "Pairs: the same rows measured twice"
        case .repeated: "Repeated: the same rows measured several times"
        case .numbers: "Two numeric variables"
        case .categories: "Two categorical variables"
        case .normality: "Normal distribution"
        case .stationarity: "Steady or wandering"
        case .trend: "Trend and change"
        case .dependence: "Links with earlier values"
        case .twoSeries: "Two series"
        case .outcomes: "Several numeric variables at once"
        case .survival: "Time until an event"
        }
    }
}

/// What the screen and Help say about a test.
struct TestInfo {
    let title: LocalizedStringResource
    let use: LocalizedStringResource
    /// What is assumed to be true until the data speak against it.
    let null: LocalizedStringResource
    let assumes: LocalizedStringResource

    private init(_ title: LocalizedStringResource, _ use: LocalizedStringResource, null: LocalizedStringResource, assumes: LocalizedStringResource) {
        (self.title, self.use, self.null, self.assumes) = (title, use, null, assumes)
    }

    static func of(_ test: HypothesisTest) -> TestInfo {
        switch test {
        case .oneSampleZ: .init("One-sample z-test", "Compares the mean of one variable with a value you name, when the standard deviation of the population is known from elsewhere.", null: "The mean equals the value you entered.", assumes: "Independent rows, a known standard deviation, and values that are close to normal or a large sample. The standard deviation is rarely known; then use the t-test, whatever the size of the sample.")
        case .oneSampleT: .init("One-sample t-test", "Compares the mean of one variable with a value you name. The standard deviation comes from the data, so this is the usual choice.", null: "The mean equals the value you entered.", assumes: "Independent rows, and values that are close to normal. With 30 rows or more, the test also works for values that are not.")
        case .oneSampleEquivalence: .init("One-sample equivalence test", "Shows that a mean is close enough to a value, within a margin you choose (TOST). A large p-value in a t-test does not show that.", null: "The mean differs from the value by the margin or more.", assumes: "The same as the one-sample t-test. Choose the margin from what matters in practice, before looking at the data.")
        case .signedRank: .init("Wilcoxon signed-rank test", "Compares the middle of one variable with a value you name, using ranks instead of the values.", null: "The values lie evenly around the median you entered.", assumes: "Independent rows, and a distribution with a similar shape on both sides of its middle.")
        case .signTest: .init("Sign test", "Compares the median of one variable with a value you name. It only counts the values above and below, so it needs the fewest assumptions.", null: "The median equals the value you entered.", assumes: "Independent rows. It is less likely than the signed-rank test to find a difference that is there.")
        case .oneProportion: .init("One-proportion z-test", "Compares the share of rows with one answer to a share you name.", null: "The proportion equals the value you entered.", assumes: "Independent rows, and at least 5 expected rows with and without the answer. With fewer, use the exact binomial test.")
        case .binomial: .init("Exact binomial test", "Compares the share of rows with one answer to a share you name. It is exact, so it also works for few rows.", null: "The proportion equals the value you entered.", assumes: "Independent rows.")
        case .goodnessOfFit: .init("Chi-squared goodness of fit", "Compares the counts of all categories of one variable with the shares you expect.", null: "The categories have the shares you entered, or equal shares.", assumes: "Independent rows, and at least 5 expected rows in each category.")
        case .oneVariance: .init("One-variance chi-squared test", "Compares the spread of one variable with a standard deviation you name.", null: "The standard deviation equals the value you entered.", assumes: "Independent rows, and values that follow a normal distribution. The test is sensitive to values that do not, even in large samples.")
        case .oneRate: .init("One-rate Poisson test", "Compares the average count per row, such as accidents per month, with a rate you name.", null: "The rate equals the value you entered.", assumes: "Counts of independent events that follow a Poisson distribution, with rows that cover the same time or area.")
        case .twoSampleZ: .init("Two-sample z-test", "Compares the means of two independent groups, when both standard deviations are known from elsewhere.", null: "Both groups have the same mean.", assumes: "Independent rows, known standard deviations, and values that are close to normal or large groups.")
        case .pooledT: .init("Two-sample t-test, equal variances", "Compares the means of two independent groups that have the same spread (Student’s t-test).", null: "Both groups have the same mean.", assumes: "Independent rows, values that are close to normal in each group, and equal variances. If you are not sure that they are equal, use Welch’s test.")
        case .welchT: .init("Welch’s two-sample t-test", "Compares the means of two independent groups. The groups may differ in spread, so this is the safest first choice.", null: "Both groups have the same mean.", assumes: "Independent rows, and values that are close to normal in each group, or about 30 rows or more in each.")
        case .twoSampleEquivalence: .init("Two-sample equivalence test", "Shows that two means are close enough to each other, within a margin you choose (TOST).", null: "The means differ by the margin or more.", assumes: "The same as Welch’s t-test. Choose the margin from what matters in practice, before looking at the data.")
        case .mannWhitney: .init("Mann–Whitney U test", "Compares two independent groups using ranks: does one tend to have larger values? It is also called the Wilcoxon rank-sum test.", null: "Both groups have the same distribution.", assumes: "Independent rows. It is a test of the medians only if both distributions have the same shape.")
        case .brunnerMunzel: .init("Brunner–Munzel test", "Asks whether a value from one group tends to be larger than one from the other, when the groups may differ in spread.", null: "A value from either group is equally likely to be the larger one.", assumes: "Independent rows, and about 10 rows or more in each group.")
        case .twoSampleKS: .init("Kolmogorov–Smirnov test", "Compares the whole distribution of two groups: middle, spread and shape together.", null: "Both groups have the same distribution.", assumes: "Independent rows. A small p-value does not say how the groups differ, so look at a plot too.")
        case .pairedT: .init("Paired t-test", "Compares two measurements of the same rows, such as before and after.", null: "The mean of the differences equals the value you entered, usually 0.", assumes: "Independent rows, and differences that are close to normal. The two measurements themselves need not be.")
        case .pairedEquivalence: .init("Paired equivalence test", "Shows that two measurements of the same rows are close enough on average, within a margin you choose (TOST).", null: "The measurements differ on average by the margin or more.", assumes: "The same as the paired t-test. Choose the margin before looking at the data.")
        case .pairedSignedRank: .init("Wilcoxon signed-rank test for pairs", "Compares two measurements of the same rows using the ranks of the differences.", null: "The differences lie evenly around 0.", assumes: "Independent rows, and differences with a similar shape on both sides of their middle.")
        case .pairedSign: .init("Sign test for pairs", "Compares two measurements of the same rows by counting how many went up and how many went down.", null: "Going up and going down are equally likely.", assumes: "Independent rows.")
        case .twoProportions: .init("Two-proportion z-test", "Compares the share of one answer between two independent groups.", null: "Both groups have the same proportion.", assumes: "Independent rows, and at least 5 expected rows with and without the answer in each group. With fewer, use Fisher’s exact test.")
        case .mcNemar: .init("McNemar’s test", "Compares two answers of the same rows, such as yes or no before and after. With more than two categories it becomes Bowker’s test of symmetry.", null: "A change in one direction is as likely as in the other.", assumes: "Independent rows. If fewer than about 25 rows changed, read the exact result.")
        case .twoVariances: .init("Two-variance F-test", "Compares the variances of two independent groups.", null: "Both groups have the same variance.", assumes: "Independent rows, and values that follow a normal distribution. If they do not, use the Brown–Forsythe or Ansari–Bradley test.")
        case .ansariBradley: .init("Ansari–Bradley test", "Compares the spread of two groups using ranks.", null: "Both groups have the same spread.", assumes: "Independent rows, and groups with the same median. If the medians differ, subtract them first.")
        case .moodScale: .init("Mood’s test of scale", "Compares the spread of two groups using squared ranks.", null: "Both groups have the same spread.", assumes: "Independent rows, and groups with the same median. If the medians differ, subtract them first.")
        case .twoRates: .init("Two-rate Poisson test", "Compares the average count per row between two groups.", null: "Both groups have the same rate.", assumes: "Counts of independent events that follow a Poisson distribution, with rows that cover the same time or area.")
        case .anova: .init("One-way ANOVA", "Compares the means of three or more independent groups at once. Tukey’s comparisons then show which groups differ.", null: "All groups have the same mean.", assumes: "Independent rows, values that are close to normal in each group, and equal variances. If the variances differ, use Welch’s ANOVA.")
        case .welchAnova: .init("Welch’s ANOVA", "Compares the means of three or more independent groups that may differ in spread. The comparisons of Games and Howell then show which groups differ.", null: "All groups have the same mean.", assumes: "Independent rows, and values that are close to normal in each group.")
        case .twoWayAnova: .init("Two-way ANOVA", "Tests the effect of two factors on a mean, and whether the effect of one depends on the other. The sums of squares are of type II.", null: "Each factor, and their interaction, makes no difference to the mean.", assumes: "Independent rows, values that are close to normal, and equal variances in all combinations. Read the interaction first: if it is clear, the factors cannot be judged on their own.")
        case .kruskalWallis: .init("Kruskal–Wallis test", "Compares three or more independent groups using ranks. Dunn’s comparisons then show which groups differ.", null: "All groups have the same distribution.", assumes: "Independent rows, and 5 rows or more in each group. It is a test of the medians only if all distributions have the same shape.")
        case .medianTest: .init("Mood’s median test", "Compares the share of values above the overall median between groups. Extreme values do not matter.", null: "All groups have the same median.", assumes: "Independent rows, and at least 5 expected rows in each cell. It is less likely than the Kruskal–Wallis test to find a difference that is there.")
        case .jonckheere: .init("Jonckheere–Terpstra trend test", "Asks whether the values rise or fall steadily over groups that have an order, such as low, middle and high dose.", null: "All groups have the same distribution.", assumes: "Independent rows, and an order of the groups that you chose before looking at the data.")
        case .repeatedAnova: .init("Repeated-measures ANOVA", "Compares the means of three or more measurements of the same rows, such as several weeks. The result is corrected for unequal correlations (Greenhouse–Geisser).", null: "All measurements have the same mean.", assumes: "One row for each person, one column for each measurement, and values that are close to normal.")
        case .friedman: .init("Friedman test", "Compares three or more measurements of the same rows, using the ranks within each row.", null: "All measurements have the same distribution within a row.", assumes: "One row for each person, one column for each measurement, and independent rows.")
        case .quade: .init("Quade test", "Like the Friedman test, but rows whose values differ more count more. Often better with three to five measurements.", null: "All measurements have the same distribution within a row.", assumes: "One row for each person, one column for each measurement, and independent rows.")
        case .page: .init("Page’s trend test", "Asks whether the values rise or fall steadily over measurements of the same rows, in the order of the columns you choose.", null: "All measurements have the same distribution within a row.", assumes: "One row for each person, and an order that you chose before looking at the data.")
        case .severalProportions: .init("Chi-squared test of proportions", "Compares the share of one answer between three or more groups.", null: "All groups have the same proportion.", assumes: "Independent rows, and at least 5 expected rows in each cell.")
        case .proportionTrend: .init("Cochran–Armitage trend test", "Asks whether a proportion rises or falls steadily over groups that have an order.", null: "The proportion does not change over the groups.", assumes: "Independent rows, and an order of the groups that you chose before looking at the data.")
        case .cochranQ: .init("Cochran’s Q test", "Compares three or more yes-or-no answers of the same rows.", null: "All columns have the same proportion.", assumes: "One row for each person, and independent rows.")
        case .levene: .init("Levene’s test", "Compares the variances of two or more groups, using distances from the means. Best for symmetric values.", null: "All groups have the same variance.", assumes: "Independent rows. Values need not be exactly normal.")
        case .brownForsythe: .init("Brown–Forsythe test", "Compares the variances of two or more groups, using distances from the medians. A safe choice when values are skewed.", null: "All groups have the same variance.", assumes: "Independent rows. Values need not be normal.")
        case .bartlett: .init("Bartlett’s test", "Compares the variances of two or more groups with normal values.", null: "All groups have the same variance.", assumes: "Independent rows, and values that follow a normal distribution. Otherwise use the Brown–Forsythe test.")
        case .fligner: .init("Fligner–Killeen test", "Compares the variances of two or more groups using ranks. It holds up best when values are far from normal.", null: "All groups have the same variance.", assumes: "Independent rows.")
        case .pearson: .init("Pearson correlation", "Tests whether two numeric variables rise and fall together along a straight line.", null: "The correlation is 0.", assumes: "Independent rows, a relationship close to a straight line, and no extreme points. Look at a scatter plot first.")
        case .partialCorrelation: .init("Partial correlation", "Tests the correlation of two numeric variables among rows with the same values of others.", null: "The partial correlation is 0.", assumes: "The same as the Pearson correlation, also for the variables that are held the same.")
        case .spearman: .init("Spearman rank correlation", "Tests whether two variables rise and fall together, along a line or a curve that never turns.", null: "The rank correlation is 0.", assumes: "Independent rows. The p-value is an approximation, and good from about 10 rows.")
        case .kendall: .init("Kendall’s tau", "Tests whether pairs of rows have the same order in both variables. A good choice for few rows or many equal values.", null: "Tau is 0.", assumes: "Independent rows.")
        case .chiSquared: .init("Chi-squared test of independence", "Tests whether two categorical variables are related.", null: "The variables are independent.", assumes: "Independent rows, and at least 5 expected rows in each cell. With fewer and two categories each, use Fisher’s exact test.")
        case .gTest: .init("G-test", "Tests whether two categorical variables are related, with the likelihood ratio. It usually agrees with the chi-squared test.", null: "The variables are independent.", assumes: "Independent rows, and at least 5 expected rows in each cell.")
        case .fisherExact: .init("Fisher’s exact test", "Tests whether two variables with two categories each are related. It is exact, so it also works for few rows.", null: "The variables are independent: the odds ratio is 1.", assumes: "Independent rows.")
        case .mantelHaenszel: .init("Cochran–Mantel–Haenszel test", "Tests whether two variables with two categories each are related within strata, such as hospitals, and gives one odds ratio for all.", null: "The variables are independent within every stratum.", assumes: "Independent rows, and a similar odds ratio in all strata.")
        case .cramersV: .init("Cramér’s V association", "Measures how strongly two categorical variables go together, from 0 for no relation to 1 for a perfect one. V has no direction. The corrected value allows for small samples, where V is too high.", null: "The variables are independent.", assumes: "Independent rows. The p-value is that of the chi-squared test, which needs at least 5 expected rows in each cell.")
        case .theilsU: .init("Theil’s U association", "Measures how much of the uncertainty about one categorical variable disappears when the other is known, from 0 for nothing to 1 for everything. It has a direction: city may tell the country, while country does not tell the city.", null: "The variables are independent.", assumes: "Independent rows. The p-value is that of the G-test, which needs at least 5 expected rows in each cell.")
        case .kappa: .init("Cohen’s kappa", "Measures how well two raters agree on the category of the same rows, beyond chance.", null: "The raters agree only as often as by chance.", assumes: "Both raters judged every row, on their own, with the same categories. How large kappa is matters more than its p-value.")
        case .shapiroWilk: .init("Shapiro–Wilk test", "Tests whether a variable follows a normal distribution. Usually the best choice for up to 5,000 rows.", null: "The values come from a normal distribution.", assumes: "Independent rows. In large samples even unimportant differences give a small p-value, so look at a Q–Q plot too.")
        case .andersonDarling: .init("Anderson–Darling test", "Tests whether a variable follows a normal distribution, with more weight on the smallest and largest values.", null: "The values come from a normal distribution.", assumes: "Independent rows, and 8 rows or more.")
        case .lilliefors: .init("Lilliefors test", "The Kolmogorov–Smirnov test of a normal distribution whose mean and spread come from the data.", null: "The values come from a normal distribution.", assumes: "Independent rows. P-values above 0.1 are not calculated.")
        case .dagostino: .init("D’Agostino–Pearson test", "Tests whether a variable is as symmetric and as peaked as a normal distribution, together and separately.", null: "The values come from a normal distribution.", assumes: "Independent rows, and 20 rows or more.")
        case .jarqueBera: .init("Jarque–Bera test", "Tests skewness and kurtosis together. Common for large samples.", null: "The values have the skewness and kurtosis of a normal distribution.", assumes: "Independent rows, and a large sample, such as 2,000 rows. Use another test for few rows.")
        case .runs: .init("Runs test", "Asks whether high and low values come in random order, from the first row to the last.", null: "The order of the rows is random.", assumes: "Rows in the order in which they were measured.")
        case .ljungBox: .init("Ljung–Box test", "Asks whether each value is related to the ones just before it.", null: "The values are not related to earlier ones.", assumes: "Rows in the order of time, with equal steps.")
        case .dickeyFuller: .init("Augmented Dickey–Fuller test", "Asks whether a series wanders like a random walk or returns to a level or trend. The most common test before a time series model.", null: "The series has a unit root: it wanders and does not return to a level or trend.", assumes: "Equal steps of time, and enough lags to take up the links between neighbouring changes.")
        case .phillipsPerron: .init("Phillips–Perron test", "Asks the same as the Dickey–Fuller test, but corrects for links and uneven spread without adding lags to the model.", null: "The series has a unit root: it wanders and does not return to a level or trend.", assumes: "Equal steps of time, and a long series. It can be misleading when neighbouring changes pull in opposite directions.")
        case .kpss: .init("KPSS test", "Asks the question the other way round: here the null hypothesis is that the series is steady. Use it together with the Dickey–Fuller test.", null: "The series is stationary: it stays around a level or trend.", assumes: "Equal steps of time. P-values are given only between 0.01 and 0.1.")
        case .mannKendall: .init("Mann–Kendall trend test", "Asks whether the values tend to rise or fall over time, along any curve. Sen’s slope says by how much for each step.", null: "There is no trend.", assumes: "Values that are not linked with the ones before them. If they are, the p-value is too small.")
        case .pettitt: .init("Pettitt’s test", "Looks for one point in time at which the values jump to another level.", null: "The values have the same distribution all the time.", assumes: "Values that are not linked with the ones before them, and at most one change.")
        case .durbinWatson: .init("Durbin–Watson test", "Asks whether each value is linked with the one just before it. The statistic is near 2 without a link, near 0 when neighbours are alike, and near 4 when they alternate.", null: "Neighbouring values are not linked.", assumes: "Values around a constant mean that follow a normal distribution, with equal steps of time.")
        case .archEffect: .init("Engle’s ARCH test", "Asks whether calm and restless periods take turns, as in prices and returns.", null: "The spread does not depend on how far earlier values were from the mean.", assumes: "Values around a constant mean, with equal steps of time. Take out a trend first.")
        case .granger: .init("Granger causality test", "Asks whether the past of one series helps to predict another one, beyond that series’ own past. It is tested in both directions.", null: "The past of the first series does not help to predict the second.", assumes: "Two stationary series with equal steps of time. It is about prediction and does not prove a cause.")
        case .cointegration: .init("Engle–Granger cointegration test", "Asks whether two wandering series stay close to each other in the long run.", null: "The two series are not cointegrated: they drift apart.", assumes: "Two series that each have a unit root, with equal steps of time.")
        case .hotellingOne: .init("Hotelling’s T², one sample", "Compares the means of several variables with values you name, in one test.", null: "All means equal the values you entered.", assumes: "Independent rows, and variables that are normal together. More rows than variables.")
        case .hotellingTwo: .init("Hotelling’s T², two samples", "Compares the means of several variables between two groups, in one test.", null: "Both groups have the same means.", assumes: "Independent rows, variables that are normal together, and the same covariances in both groups.")
        case .manova: .init("MANOVA", "Compares the means of several variables between two or more groups, in one test.", null: "All groups have the same means.", assumes: "Independent rows, variables that are normal together, and the same covariances in all groups. Pillai’s trace is the safest of the two results.")
        case .boxM: .init("Box’s M test", "Asks whether several variables have the same variances and correlations in all groups, as MANOVA assumes.", null: "All groups have the same covariances.", assumes: "Independent rows, and variables that are normal together. It is very sensitive, so many people use 0.001 as the limit.")
        case .bartlettSphericity: .init("Bartlett’s test of sphericity", "Asks whether several variables are related at all, usually before a factor analysis.", null: "The variables are not correlated.", assumes: "Independent rows, and variables that are normal together.")
        case .logRank: .init("Log-rank test", "Compares the time until an event between groups, when some rows ended before the event happened.", null: "Events come at the same rate in all groups.", assumes: "Independent rows, and rows that ended early for reasons that have nothing to do with the event.")
        }
    }
}

extension HypothesisTest {
    var info: TestInfo { .of(self) }
    var kindTitle: LocalizedStringResource? { isParametric.map { $0 ? "Parametric" : "Nonparametric" } }
}

extension TestResult.Quantity {
    var title: LocalizedStringResource {
        switch self {
        case .mean: "Mean"
        case .meanDifference: "Difference in means"
        case .median: "Median"
        case .proportion: "Proportion"
        case .proportionDifference: "Difference in proportions"
        case .variance: "Variance"
        case .varianceRatio: "Ratio of variances"
        case .standardDeviation: "Standard deviation"
        case .rate: "Rate per row"
        case .rateRatio: "Rate ratio"
        case .cohenD: "Cohen’s d"
        case .rankBiserial: "Rank-biserial correlation"
        case .superiority: "Chance that the first is larger"
        case .etaSquared: "η²"
        case .partialEtaSquared: "Partial η²"
        case .omegaSquared: "ω²"
        case .epsilonSquared: "ε²"
        case .kendallW: "Kendall’s W"
        case .cramerV: "Cramér’s V"
        case .correctedCramerV: "Cramér’s V, corrected"
        case .theilU: "Theil’s U, symmetric"
        case .uncertaintyExplained: "Theil’s U"
        case .oddsRatio: "Odds ratio"
        case .relativeRisk: "Relative risk"
        case .correlation: "Correlation"
        case .kappa: "Kappa"
        case .skewness: "Skewness"
        case .excessKurtosis: "Excess kurtosis"
        case .sphericity: "Greenhouse–Geisser ε"
        case .cohenH: "Cohen’s h"
        case .lags: "Lags used"
        case .slope: "Slope"
        case .autocorrelation: "Correlation with the value before"
        case .changePoint: "Last row before the change"
        }
    }
}

extension TestResult.Note {
    var text: LocalizedStringResource {
        switch self {
        case .exact: "The p-value is exact."
        case .approximate: "The p-value is an approximation that improves with more rows."
        case .smallExpected: "Some expected counts are below 5, so the p-value can be unreliable. An exact test is safer if there is one."
        case .zerosLeftOut(let n): "Values equal to the hypothesized one say nothing about the direction and were left out: \(n)."
        case .sphericityCorrected: "The first line has degrees of freedom corrected by Greenhouse and Geisser. Report that one."
        case .tooManyForShapiro: "This test was made for up to 5,000 rows. With more, the p-value can be unreliable."
        case .largeP: "The p-value is above 0.1. The formula of this test does not give it exactly."
        case .pAtLeast(let p): "The p-value is \(p.formatted()) or larger. The published table ends there."
        case .pAtMost(let p): "The p-value is \(p.formatted()) or smaller. The published table ends there."
        case .equivalence: "Both one-sided tests must have a small p-value, so the larger one is the answer. The limits are for 90%, which matches a test at 5%."
        case .rowsLeftOut(let n): "Rows left out because a value is missing: \(n)."
        }
    }
}

extension TestResult.Method {
    var title: LocalizedStringResource {
        switch self {
        case .tukey: "Which groups differ (Tukey)"
        case .gamesHowell: "Which groups differ (Games–Howell)"
        case .dunnHolm: "Which groups differ (Dunn, with Holm’s correction)"
        case .pairedHolm: "Which columns differ (paired t-tests, with Holm’s correction)"
        }
    }
}
