import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

struct TestInput {
    let name: LocalizedStringResource
    let isRequired: Bool
    let use: LocalizedStringResource
}

extension HypothesisTest {
    var layout: LocalizedStringResource {
        switch input {
        case .number: "One row for each observation, with the values in one numeric column."
        case .series: "One row for each time, such as a day or a month, with the values in one numeric column. A column with the date or the number of the period puts the rows in order. Without one, the rows must be in the order of time."
        case .twoSeries: "One row for each time, such as a day or a month, with each series in its own numeric column. A column with the date or the number of the period puts the rows in order."
        case .count: "One row for each unit of time, area or people, with the count in one numeric column. Keep the rows with 0."
        case .category: "One row for each observation, with the category in one column. Do not enter totals: the app counts the rows."
        case .twoGroups: "One row for each observation, with the values in one column and the name of the group in another. The two samples can also be in two columns of their own; then choose **Two columns** at **Data are in**."
        case .groups, .orderedGroups: "One row for each observation, with the values in one column and the name of the group in another."
        case .pairOfNumbers: "One row for each person or thing, with the two measurements in two columns."
        case .twoNumbers, .controlled: "One row for each observation, with each variable in its own numeric column."
        case .numbers: self == .bartlettSphericity ? "One row for each observation, with each variable in its own numeric column." : "One row for each person or thing, with each measurement in its own column."
        case .yesNoColumns: "One row for each person or thing, with each answer in its own column. Every column has the same two values."
        case .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups: "One row for each observation, with the answer in one column and the name of the group in another. Do not enter totals."
        case .twoCategories: "One row for each observation, with the two categories in two columns. Do not enter totals: the app makes the table."
        case .sameCategories: "One row for each person or thing, with the two answers in two columns. Both columns use the same words."
        case .stratified: "One row for each observation, with the two yes-or-no variables and the stratum in three columns."
        case .factors: "One row for each observation, with the values in one column and each factor in its own column."
        case .numbersAgainst, .numbersTwoGroups, .numbersGroups: "One row for each observation, with each measurement in its own numeric column. If there are groups, their names are in one more column."
        case .survival: "One row for each person or thing: how long it was followed, whether the event happened, and the group."
        }
    }

    var guideInputs: [TestInput] {
        var list: [TestInput] = []
        func add(_ name: LocalizedStringResource, _ isRequired: Bool, _ use: LocalizedStringResource) { list.append(TestInput(name: name, isRequired: isRequired, use: use)) }
        func add(_ name: LocalizedStringResource, _ use: LocalizedStringResource) { add(name, true, use) }
        let groups: LocalizedStringResource = "The variable that names the group of each row."
        func answer() { add("Answer to count", false, "Which of the values the proportion is about. The last one is chosen until you change it.") }
        func compare() { add("Compare", false, "Which two groups to compare, if there are more, and which one comes first. The difference is the first minus the second.") }
        func order() { add("Order", true, "The order of the groups, from first to last. Check it: the app starts with the order of the alphabet or of the numbers.") }
        switch input {
        case .number: add("Variable", "The numeric variable to test.")
        case .count: add("Count", "The variable with the counts.")
        case .category:
            add("Variable", "The variable with the categories.")
            if self == .goodnessOfFit { add("Expected shares", false, "Equal until you change it. Otherwise enter percentages, shares or a ratio such as 1 : 2 : 1, for example from a census.") } else { answer() }
        case .twoGroups:
            add("Data are in", false, "One column with a column of groups, or two columns with one sample each.")
            add("Variable", "The numeric variable to compare.")
            add("Groups", groups)
            compare()
        case .groups: add("Variable", "The numeric variable to compare."); add("Groups", groups)
        case .orderedGroups: add("Variable", "The numeric variable to compare."); add("Groups", groups); order()
        case .pairOfNumbers: add("First measurement", "The first value of each row."); add("Second measurement", "The second value of each row. The differences are the first minus the second.")
        case .twoNumbers: add("First variable", "A numeric variable."); add("Second variable", "Another numeric variable. The order of the two does not matter.")
        case .controlled: add("First variable", "A numeric variable."); add("Second variable", "Another numeric variable."); add("Held the same", "One or more numeric variables whose influence is taken out of both.")
        case .numbers: add("Variables", self == .page ? "Three or more columns, clicked in the order you expect. The number on each shows its place." : "Click the columns to use, two or more.")
        case .yesNoColumns: add("Variables", "Click the columns with two values each."); answer()
        case .twoYesNoGroups: add("Variable", "The variable with the answer."); answer(); add("Groups", groups); compare()
        case .yesNoGroups: add("Variable", "The variable with the answer."); answer(); add("Groups", groups)
        case .orderedYesNoGroups: add("Variable", "The variable with the answer."); answer(); add("Groups", groups); order()
        case .twoCategories: add("First variable", "The variable in the rows of the table."); add("Second variable", "The variable in the columns of the table.")
        case .sameCategories: add(self == .kappa ? "First rater" : "First answer", "The first category of each row."); add(self == .kappa ? "Second rater" : "Second answer", "The second category of each row.")
        case .stratified: add("First variable", "A variable with two values."); add("Second variable", "Another variable with two values."); add("Strata", "The groups within which the two are compared, such as hospitals or age groups.")
        case .series, .twoSeries:
            if input == .series { add("Variable", "The numeric variable to test.") } else if self == .granger {
                add("Predictor", "The series whose past may help. The first line of the result is about this direction.")
                add("Predicted", "The series that is predicted.")
            } else {
                add("First series", "The series that is explained by the other one in the long run.")
                add("Second series", "The other series. Swapping the two can change the result a little.")
            }
            add("Order by", false, "A date, or the number of the period. Each value may occur only once. Without it, the rows stay in the order of the sheet.")
        case .factors: add("Variable", "The numeric variable to compare."); add("First factor", "A variable with categories."); add("Second factor", "Another variable with categories.")
        case .numbersAgainst: add("Variables", "Click the numeric variables to test together."); add("Mean of each variable", false, "The value to compare each mean with. It is 0 until you enter one.")
        case .numbersTwoGroups: add("Variables", "Click the numeric variables to test together."); add("Groups", groups); compare()
        case .numbersGroups: add("Variables", "Click the numeric variables to test together."); add("Groups", groups)
        case .survival:
            add("Time", "How long each row was followed, above 0."); add("Event column", "A variable with two values that says whether the event happened.")
            add("The event happened if", "The value that means that the event happened. Check it: the wrong one gives a wrong result."); add("Groups", groups)
        }
        if let title = referenceTitle {
            let isNeeded = [.oneSampleZ, .oneSampleT, .oneSampleEquivalence, .signedRank, .signTest, .oneVariance, .oneRate, .oneProportion, .binomial].contains(self)
            add(title, isNeeded, self == .runs ? "Values above it count as high and below it as low. It is the median until you enter another."
                : isNeeded ? "The value to compare with, from a norm, a claim or an earlier study. If you leave it empty, the app uses the number shown in grey." : "Leave it empty to ask whether there is any difference. Enter a number to ask whether the difference is another one.")
        }
        if self == .oneSampleZ || self == .twoSampleZ { add("Known standard deviation", "The standard deviation of the population, known from elsewhere and not calculated from these rows.") }
        if isEquivalence { add("Margin (±)", "The largest difference that does not matter in practice.") }
        if hasTrendChoice { add("Steady around", false, "Choose **A straight trend** if the series clearly rises or falls all the time, and **A level** otherwise. Look at the time series plot first.") }
        if let usual = usualLags { add("Lags", false, "How many steps back to look. It is \(usual) until you change it.") } else if hasLags {
            add("Lags", false, self == .dickeyFuller || self == .cointegration ? "How many earlier changes to take into account. **Automatic** takes the number with the lowest AIC." : "How many steps back links between the values are corrected for. **Automatic** takes a number that grows slowly with the length of the series.")
        }
        if hasDirection { add("Alternative", false, "**Different** looks in both directions. Choose **Less** or **Greater** only if you decided on it before seeing the data.") }
        if !isEquivalence { add("Confidence level", false, "95% until you change it. It also sets the limit for the p-value: 95% goes with 0.05.") }
        return list
    }

    var steps: [LocalizedStringResource] {
        let title = String(localized: info.title), c = exampleColumns
        func bold(_ names: some Sequence<String>) -> String { names.map { "**\($0)**" }.formatted(.list(type: .and)) }
        var steps: [LocalizedStringResource] = [
            "Choose **File > Open Data File or Saved Models** (⌘O) and open your Excel or CSV file. To practise, click **Try This Example** above, which does the next steps for you.",
            "Open **Data Types** and check that numbers are **Numeric** and groups or answers are **Binary** or **Categorical**.",
            "Open **Hypothesis Tests**, click **\(String(localized: family.title))**, and select **\(title)** under **\(String(localized: topic.title))**.",
        ]
        switch input {
        case .series: steps.append("At **Variable**, choose **\(c[0])**, and at **Order by**, choose **\(c[1])**.")
        case .twoSeries: steps.append("Choose **\(c[0])** and **\(c[1])** as the two series, and at **Order by**, choose **\(c[2])**.")
        case .number, .category: steps.append("At **Variable**, choose **\(c[0])**.")
        case .count: steps.append("At **Count**, choose **\(c[0])**.")
        case .twoGroups, .groups, .twoYesNoGroups, .yesNoGroups: steps.append("At **Variable**, choose **\(c[0])**, and at **Groups**, choose **\(c[1])**.")
        case .orderedGroups, .orderedYesNoGroups:
            steps.append("At **Variable**, choose **\(c[0])**, and at **Groups**, choose **\(c[1])**.")
            steps.append("At **Order**, use the arrows to put the groups in order: **Low**, **Middle**, **High**.")
        case .pairOfNumbers: steps.append("At **First measurement**, choose **\(c[0])**, and at **Second measurement**, choose **\(c[1])**.")
        case .twoNumbers, .twoCategories: steps.append("Choose **\(c[0])** and **\(c[1])** as the two variables.")
        case .controlled: steps.append("Choose **\(c[0])** and **\(c[1])** as the two variables, and click **\(c[2])** at **Held the same**.")
        case .numbers, .yesNoColumns, .numbersAgainst: steps.append("At **Variables**, click \(bold(c)).")
        case .sameCategories: steps.append(self == .kappa ? "Choose **\(c[0])** as the first rater and **\(c[1])** as the second." : "Choose **\(c[0])** as the first answer and **\(c[1])** as the second.")
        case .stratified: steps.append("Choose **\(c[0])** and **\(c[1])** as the two variables, and **\(c[2])** at **Strata**.")
        case .factors: steps.append("At **Variable**, choose **\(c[0])**. Choose **\(c[1])** and **\(c[2])** as the two factors.")
        case .numbersTwoGroups, .numbersGroups: steps.append("At **Variables**, click \(bold(c.dropLast())), and at **Groups**, choose **\(c.last!)**.")
        case .survival:
            steps.append("At **Time**, choose **\(c[0])**, and at **Event column**, choose **\(c[1])**. At **The event happened if**, choose **Yes**.")
            steps.append("At **Groups**, choose **\(c[2])**.")
        }
        if [.category, .twoYesNoGroups, .yesNoGroups, .orderedYesNoGroups, .yesNoColumns].contains(input), self != .goodnessOfFit { steps.append("At **Answer to count**, choose **Yes**.") }
        if let title = referenceTitle, let value = exampleReference { steps.append("At **\(String(localized: title))**, enter the value to compare with, here **\(value.formatted())**.") }
        if hasTrendChoice { steps.append("At **Steady around**, choose **A level**, or **A straight trend** if the plot shows a steady rise or fall.") }
        if self == .hotellingOne { steps.append("Enter the mean to compare each variable with, here **78** and **170**.") }
        if self == .oneSampleZ || self == .twoSampleZ { steps.append("Enter the known standard deviation, here **9**\(self == .twoSampleZ ? " for both groups" : "").") }
        if isEquivalence { steps.append("At **Margin (±)**, enter the largest difference that does not matter, here **5**.") }
        steps.append("Read the result under your choices. It changes at once when you change one, so there is no button to click.")
        steps.append("Click **Save** in the toolbar for a report in Word or PDF, or the tables for Excel or CSV.")
        return steps
    }
}
