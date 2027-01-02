import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

enum Guide: Hashable, Identifiable {
    case model(ModelFamily), linearGroups, linearParameters, groups, zeroGroups, categoryGroups, parameters, zeroParameters, beforeAfter

    var id: Self { self }

    static let effects: [Guide] = [.linearGroups, .linearParameters, .groups, .zeroGroups, .categoryGroups, .parameters, .zeroParameters]
    static let all = OutcomeType.allCases.flatMap(\.families).map(Guide.model) + effects + [.beforeAfter]

    var title: LocalizedStringResource {
        switch self {
        case .model(let family): family.title
        case .linearGroups: "Linear regression with random effects"
        case .linearParameters: "Linear regression with random parameters"
        case .groups: "Random intercept and slopes"
        case .zeroGroups: "Random effects for zero-inflated counts"
        case .categoryGroups: "Random effects of a multinomial logit"
        case .parameters: "Random parameters"
        case .zeroParameters: "Random parameters for zero-inflated counts"
        case .beforeAfter: "Before and after with a comparison group"
        }
    }

    var symbol: String {
        switch self {
        case .model(let family): family.symbol
        case .linearGroups: "chart.line.uptrend.xyaxis"
        case .linearParameters: "chart.dots.scatter"
        case .groups: "square.stack.3d.up"
        case .zeroGroups: "0.circle.fill"
        case .categoryGroups: "arrow.triangle.branch"
        case .parameters: "shuffle"
        case .zeroParameters: "shuffle.circle"
        case .beforeAfter: "arrow.left.arrow.right.square"
        }
    }

    var sheet: ExampleSheet {
        switch self {
        case .model(let family): .example(family)
        case .linearGroups: .bloodPressure()
        case .linearParameters: .households()
        case .groups: .clinics()
        case .zeroGroups: .feedingPlaces()
        case .categoryGroups: .cafes()
        case .parameters: .purchases()
        case .zeroParameters: .gymVisits()
        case .beforeAfter: .careHomes()
        }
    }

    var purpose: LocalizedStringResource {
        switch self {
        case .model(let family): family.advice
        case .beforeAfter: "For an intervention that only some places, people or other units got, such as new cameras at some crossings or a training in some homes. It compares how much they changed with how much the others changed over the same time, so that whatever happened to all of them does not count as effect. This is called a difference-in-differences. It works with linear, logit, probit, Poisson and negative binomial models. It does not work if units start at different dates, or if they were chosen because their last numbers were unusually high: such numbers often fall again by themselves."
        case .linearGroups: "For measurements taken several times at the same site or on the same person. Rows from one group are alike, and ignoring that usually makes standard errors too small. Each group gets its own intercept, and the effects of variables can differ between groups too. This is also called a linear mixed effects model."
        case .linearParameters: "For a measurement in which the effect of a variable differs from one person, or one home, to the next for reasons that were not measured. Each coefficient that differs can have a normal, uniform, triangular or lognormal distribution. If all of them are normal and there are at most three, a random intercept and random slopes describe the same kind of model without simulation, so use that guide first."
        case .groups: "For rows that come in groups, such as patients of the same clinic or pupils of the same school. Each group gets its own intercept, and the effect of a variable can differ between groups. This guide adds them to a binary logit. The steps are the same for every model whose card on the Model screen says that it allows them; the zero-inflated and multinomial models have their own guides."
        case .zeroGroups: "For counts with many zeros and rows that come in groups, such as birds counted on many mornings at each of several places. Some groups may have higher counts, some may have more extra zeros, or both. The effect of a variable can differ between groups too. This guide adds random intercepts to a zero-inflated Poisson model, and random slopes are chosen in the same card. The steps are the same for the zero-inflated negative binomial."
        case .categoryGroups: "For rows that come in groups and an outcome with three or more categories without an order, such as orders in several cafés. Some groups may have more of one category than others, and the effect of a variable can differ between groups too. Each category but the base has its own random effects."
        case .zeroParameters: "For counts with many zeros in which the effect of a variable on the expected count differs from one person, or one row, to the next. The chance of an extra zero has the same coefficients for everyone. If groups may differ there too, use random effects for zero-inflated counts instead."
        case .parameters: "For effects that differ from one row, or one person, to the next for reasons that were not measured. This guide adds them to a binary logit. The steps are the same for every model whose card on the Model screen says that it allows them; the multinomial models ask for each outcome category."
        }
    }

    /// How the data must be laid out, beyond one row for each observation.
    var layout: LocalizedStringResource {
        switch self {
        case .groups, .zeroGroups, .categoryGroups: "One row for each observation, not one for each group. A column names the group, and its value is repeated in every row of that group. Each group needs several rows, and 20 or more groups are best."
        case .parameters, .zeroParameters, .linearParameters: "One row for each observation. If the same person or site has several rows, a column names it, and its value is repeated in each of those rows. Values that belong to the person, such as income, are repeated too."
        case .beforeAfter: "One row for each unit and period, such as one home in one year. One column says whether the unit ever gets the intervention, and it has the same value in all rows of the unit, also before the start. Another column has the time."
        case .linearGroups: "One row for each measurement, not one column for each week. A column names the person or site, and its value is repeated in every row of that person or site."
        case .model(let family) where family.isSurvival: "One row for each duration. The duration is a number above 0, in any unit. If some had not ended when recording stopped, add a column with two values that says which ones ended."
        case .model(let family) where family.isCount: "One row for each unit that was counted, such as a person, a site or an hour. The counts are whole numbers from 0. Keep the rows with 0: the model needs them."
        case .model(let family) where family.isOrdered: "One row for each observation. The outcome is one column with the name or number of the category. If the categories are numbers, such as 1, 2 and 3, change the type of that column to Categorical."
        case .model(.multinomial), .model(.multinomialProbit): "One row for each choice, with the chosen category in one column. The other columns describe the person or the situation. Variables that differ between the alternatives, such as the price of each, cannot be used yet."
        case .model(let family) where family.isBinary: "One row for each observation. The outcome is one column with exactly two values, such as Yes and No, or 1 and 0."
        case .model: "One row for each observation. The outcome is one column of numbers, without units in the cells."
        }
    }

    /// For search.
    var entry: HelpEntry { HelpEntry(title, purpose) }
}

/// One choice on the Model screen.
struct GuideInput: Identifiable {
    enum Need { case required, optional, ifNeeded }

    let id: String
    let name: LocalizedStringResource
    let need: Need
    let use: LocalizedStringResource

    init(_ id: String, _ name: LocalizedStringResource, _ need: Need, _ use: LocalizedStringResource) {
        self.id = id
        self.name = name
        self.need = need
        self.use = use
    }
}

extension Guide {
    /// Every choice the Model screen offers for this model, from top to bottom.
    func inputs(_ family: ModelFamily) -> [GuideInput] {
        var list = [GuideInput("outcome", "Outcome", .required, family.outcomeAdvice)]
        if family.isBinary { list.append(.init("event", "Predict the probability of", .required, "Which of the two values the results describe. Choosing the other one reverses every sign.")) }
        if family.isOrdered { list.append(.init("order", "Order of the categories", .required, "Click them from lowest to highest. The app never guesses the order.")) }
        if family.isMultinomial { list.append(.init("base", "Compare other outcomes with", .required, "The base category. Every coefficient compares another category with it. The first category is chosen until you change it.")) }
        if family.isCount { list.append(.init("exposure", "Exposure", .optional, "A number above 0, such as time observed, area or population. Use it when some rows had more opportunity for events than others. The expected count is proportional to it.")) }
        if family.isSurvival {
            list.append(.init("status", "Did each duration end?", .optional, "A column with two values. Without it, every duration counts as ended. If some were still running, leaving this out makes the results wrong."))
            list.append(.init("ended", "Ended when the value is", .ifNeeded, "Shown after you choose the column above. It says which value means that the duration ended."))
        }
        if self == .beforeAfter {
            list.append(.init("predictors", "Explanatory variables", .optional, "Other things that may explain the outcome. Leave out whatever the intervention itself can have changed."))
        } else { list.append(.init("predictors", "Explanatory variables", .required, "The variables that may explain the outcome. Tick one or more. Leave out names and row numbers.")) }
        list.append(.init("reference", "Compare with", .ifNeeded, "Shown for each variable with categories. The others are compared with this reference category. The first one is chosen until you change it."))
        if family.isZeroInflated { list.append(.init("second", "Variables for the extra zeros", .optional, "Variables that may explain why some rows are zero for a separate reason. With none, that chance is the same in every row.")) }
        if family == .heterogeneousCMP { list.append(.init("second", "Variables for the dispersion", .required, "Variables that may explain why some counts are steadier than others. They can be the same variables as above.")) }
        switch self {
        case .beforeAfter:
            list.append(.init("group", "Which units get it", .required, "A column with two values: one for the units that get the intervention at some time, and one for those that never do."))
            list.append(.init("time", "Time", .required, "Dates, numbers such as years, or a column with two values for before and after."))
            list.append(.init("start", "First time with it", .required, "The same for all units. The units without the intervention need rows before and after it too."))
            list.append(.init("unit", "Unit", .optional, "The place or person that is seen again and again. Choose it whenever units have several rows, because the standard errors are wrong otherwise."))
            list.append(.init("periods", "A level for every period", .optional, "Use it with more than two periods. It allows for anything that happened to all units in a period."))
            list.append(.init("units", "A level for every unit", .optional, "For linear and Poisson regression. It allows for anything about a unit that stays the same over time."))
        case .linearGroups, .groups:
            list.append(.init("effects", "Random intercept and slopes", .required, "Select it under Random effects."))
            list.append(.init("group", "Groups", .required, "The variable that names the group of each row."))
            list.append(.init("intercept", "Random intercept", .optional, "On from the start. Every group gets its own level. Leave it on unless you have a clear reason."))
            list += Self.slopes
        case .zeroGroups:
            list.append(.init("effects", "Random intercept and slopes", .required, "Select it under Random effects."))
            list.append(.init("group", "Groups", .required, "The variable that names the group of each row."))
            list.append(.init("intercept", "Expected count", .optional, "Ticked from the start. Some groups have higher counts than others."))
            list.append(.init("zeros", "Chance of an extra zero", .optional, "Tick it if some groups may have more extra zeros than others. At least one random effect is needed."))
            list.append(.init("slopes", "Effects that differ between groups", .optional, "Tick a variable to give it a random slope, for the expected count or for the extra zeros. It must vary within the groups. Up to three random effects in all, counting the intercepts. Slopes of the extra zeros need 50 or more groups."))
            list.append(.init("correlated", "Correlated or independent", .optional, "Starts as Correlated. It matters only with two or more random effects of the same part."))
        case .categoryGroups:
            list.append(.init("effects", "Random intercept and slopes", .required, "Select it under Random effects."))
            list.append(.init("group", "Groups", .required, "The variable that names the group of each row. Groups with one row only say nothing about how groups differ."))
            list.append(.init("intercept", "Intercept", .optional, "One box for each category that is compared with the base. All are ticked from the start if there are three or fewer. A ticked one means that groups differ in how common that category is."))
            list.append(.init("slopes", "Boxes beside each variable", .optional, "Tick a category to let the effect of the variable on it differ between groups. The variable must vary within the groups. Up to three random effects in all, counting the intercepts."))
            list.append(.init("correlated", "Correlated or independent", .optional, "Starts as Correlated, which is the usual choice. With the same random effects in every category, the results then do not depend on the base."))
        case .parameters, .zeroParameters, .linearParameters:
            list.append(.init("effects", "Random parameters", .required, "Select it under Random effects."))
            list.append(.init("panel", "Panel variable", .optional, "The variable that names the person or site, if it has several rows. Those rows then share their coefficients. Use it whenever you can, because it makes the results much more reliable."))
            list.append(.init("distribution", "Distribution of each coefficient", .required, "Fixed means the same for everyone. Choose Normal, Uniform, Triangular or Lognormal for at least one coefficient. Up to five are possible, or ten with a panel variable. A few well-chosen ones usually serve better than many."))
            list.append(.init("correlated", "Independent or correlated", .optional, "Starts as Independent. Correlated also estimates whether two random coefficients go together. It needs two of them, and much data."))
            list.append(.init("draws", "Draws", .optional, self == .zeroParameters
                              ? "Starts with 512 placed draws, which lie where they fit the data of each unit. Halton draws are possible too, but these models need many more of them."
                              : self == .linearParameters ? "Starts with 512 placed draws, which lie where they fit the data of each unit. More draws are more precise and take longer."
                              : "Starts with 500 Halton draws. More draws are more precise and take longer. Placed draws lie where they fit the data of each unit, so fewer are needed: choose them for counts, for units with many rows, or if the results say that there were too few draws. More than five random coefficients always use them."))
        case .model:
            if family == .cox {
                list.append(.init("effects", "Random effects", .optional, "A random intercept, for rows that come in groups. See its guide at the end of the list. Without it, every row is independent."))
            } else if family == .linear {
                list.append(.init("effects", "Random effects", .optional, "A random intercept and random slopes for rows that come in groups, or random parameters. See the two guides to linear regression at the end of the list. Without them, every row is independent."))
            } else if family.supports(.randomParameters) {
                list.append(.init("effects", "Random effects", .optional, family.supports(.mixed)
                                  ? "For rows that come in groups, or effects that differ between rows. See the guides at the end of the list. Without them, every row is independent."
                                  : "Random parameters, for effects that differ between rows. See their guide at the end of the list. Without them, every row is independent."))
            }
        }
        return list
    }

    static let slopes = [
        GuideInput("slopes", "Effects that differ between groups", .optional, "Tick a variable to give it a random slope. It must vary within the groups. Up to three random effects in all, counting the intercept."),
        GuideInput("correlated", "Correlated or independent", .optional, "Starts as Correlated, which is the usual choice. It matters only with two or more random effects."),
    ]

    func steps(_ sheet: ExampleSheet, _ data: [DataColumn]) -> [LocalizedStringResource] {
        func names(_ list: [String]) -> String { list.map { "**\($0)**" }.formatted(.list(type: .and)) }
        func column(_ name: String) -> DataColumn? { data.first { $0.name == name } }
        let family = sheet.family
        let type = String(localized: OutcomeType(family)!.title), title = String(localized: family.title)
        var steps: [LocalizedStringResource] = [
            "Choose **File > Open Data File or Saved Models** (⌘O) and open your Excel or CSV file. To practise, click **Try This Example** above, which does everything up to **Fit Model** for you.",
            "Open **Data Types** and check each column. Here \(names([sheet.outcome])) should be **\(column(sheet.outcome).map { String(localized: $0.kind.title) } ?? "")**. Change a type that is wrong.",
            "Open **Model**, click **+** beside **\(type)**, and select **\(title)**.",
            "Under **Outcome**, choose \(names([sheet.outcome])).",
        ]
        if family.isBinary, let event = sheet.event { steps.append("At **Predict the probability of**, choose **\(event)**.") }
        if family.isOrdered { steps.append("Click the categories from lowest to highest: \(names(sheet.order)).") }
        if let base = sheet.base { steps.append("At **Compare other outcomes with**, choose the base category, here **\(base)**.") }
        if let exposure = sheet.exposure { steps.append("Under **Exposure (optional)**, choose **\(exposure)**. Leave it at **None** if every row had the same opportunity for events.") }
        if let status = sheet.status, let event = sheet.event { steps.append("Under **Did each duration end?**, choose **\(status)**, and then **\(event)** as the value that means it ended. Leave it at **All durations ended** if that is true of your data.") }
        if !sheet.predictors.isEmpty { steps.append("Under **Explanatory variables**, tick \(names(sheet.predictors)).") }
        let references = (sheet.predictors + sheet.second).filter { column($0)?.kind != .numeric }
        if let first = references.first, let level = column(first)?.levels.first {
            steps.append("Check the reference category at **Compare with**. For **\(first)** it is **\(level)**, so the results say how the others differ from it.")
        }
        if let c = sheet.comparison {
            steps.append("Under **Before and after with a comparison group (optional)**, turn on **Estimate the effect of an intervention**.")
            steps.append("At **Which units get it**, choose **\(c.group)**, and then **\(c.treated)** as the value of those that get it.")
            steps.append("At **Time**, choose **\(c.time)**, and at **First time with it**, choose **\(BeforeAfterForm.text(c.start))**.")
            steps.append("At **Unit**, choose **\(c.unit)**. The app then also uses it under **Related rows (optional)**.")
            steps.append("Turn on **A level for every period**. It is the better choice whenever there are more than two periods.")
        }
        if family.isZeroInflated { steps.append("Under **Variables for the extra zeros (optional)**, tick \(names(sheet.second)).") }
        if family == .heterogeneousCMP { steps.append("Under **Variables for the dispersion**, tick \(names(sheet.second)).") }
        if let differing = sheet.differing, let group = sheet.group {
            if sheet.effects == .randomParameters {
                steps.append("Under **Random effects (optional)**, select **Random parameters**, and choose **\(group)** as the **Panel variable**.")
                steps.append("Beside **\(differing)**, choose **Normal**. Leave the others at **Fixed**, and the draws as they are.")
            } else {
                if sheet.effects == .mixed { steps.append("Under **Random effects (optional)**, select **Random intercept and slopes**, and choose **\(group)** at **Groups**.") }
                steps.append("Leave **Random intercept** on. If the effect of a variable may differ between groups, tick it under **Effects that differ between groups**, here **\(differing)**. This is optional.")
            }
        }
        if family.isZeroInflated, sheet.effects == .mixed, let group = sheet.group {
            steps.append("Under **Random effects (optional)**, select **Random intercept and slopes**, and choose **\(group)** at **Groups**.")
            steps.append("Leave **Expected count** ticked, and tick **Chance of an extra zero** too. If the groups differ in only one of the two, the app says so and names the simpler model.")
        }
        if family.isMultinomial, sheet.effects == .mixed, let group = sheet.group {
            steps.append("Under **Random effects (optional)**, select **Random intercept and slopes**, and choose **\(group)** at **Groups**.")
            steps.append("Leave both boxes beside **Intercept** ticked, and the random effects **Correlated**. To let the effect of a variable differ between groups, tick a category beside it. This is optional.")
        }
        steps.append("Click **Fit Model**. If something is missing, the bar at the bottom says what.")
        steps.append(sheet.comparison == nil ? family.readingAdvice : "On **Results**, read **Effect of the intervention** first, and then the plot of both groups. Before the start, the two lines should rise and fall together. If they already moved apart, do not trust the effect.")
        if sheet.effects == .randomParameters {
            steps.append("Look at **Coefficients that differ between units**: the standard deviation shows how much they differ, and “Above 0” for how many the effect is positive. If the app says that there were too few draws, click the button beside the warning.")
        } else if sheet.differing != nil || sheet.effects == .mixed {
            steps.append("Look at the standard deviations of the random effects: they show how much the groups differ. If one is 0, the app says so and names the simpler model.")
        }
        return steps
    }
}

extension Guide {
    /// True of the example data, which are made to show it.
    var expected: LocalizedStringResource {
        switch self {
        case .beforeAfter: return "With the training, there are about 27% fewer falls than expected without it: an effect ratio of 0.73. Falls became more common in both groups over the years, so a look at the trained homes alone would show a much smaller effect."
        case .linearGroups: return "Blood pressure falls by about 0.8 each week, and it is about 7 higher with the usual treatment than with the new one. The patients differ a lot from each other, and the standard deviation of the random intercept shows it."
        case .linearParameters: return "Each degree of cold adds about 2 to the energy used, guests add about 9, and each square meter about 0.25. The standard deviation of the coefficient of the cold is about 0.8, so some homes need much more heating than others."
        case .groups: return "More sessions make an improvement more likely, and a higher age makes it less likely. The standard deviations are clearly above 0: the clinics differ in how many patients improve, and in how much the sessions help."
        case .zeroGroups: return "Food and warm mornings raise the number of birds, and noise makes an extra zero more likely. Both standard deviations are clearly above 0: the places differ in how many birds come, and in how often none can come."
        case .zeroParameters: return "Reminders raise the number of visits and rain lowers it a little. A holiday makes an extra zero much more likely. The standard deviation of the reminders is about 0.2, so they help some people much more than others."
        case .categoryGroups: return "Juice is chosen more often on warm days, and tea more often by older people. The standard deviations are clearly above 0: the cafés differ in how much juice and tea they sell."
        case .parameters: return "A higher price makes a purchase less likely, and a discount makes it more likely. The standard deviation of the price is about 0.3, so people react differently to the price. For about nine in ten people the effect is negative."
        case .model(let family):
            return switch family {
            case .linear: "Each extra square meter adds about 1.6 to the price, and each year of age takes about 0.6 off. A garden adds about 19. Homes in North and South cost less than those in Center."
            case .logit, .probit: "Visits, a membership and living in West make a subscription more likely, and a higher age makes it less likely. North hardly differs from East."
            case .zeroInflatedPoisson, .zeroInflatedNegativeBinomial: "A longer stay, more people and a guide raise the catch. The table of extra zeros shows that groups that camped farther from the water were more likely never to have fished."
            case .heterogeneousCMP: "Experience and training raise the number of boxes. The table of the dispersion has a negative coefficient for the night shift, so work is less steady at night."
            case .cmp: "Experience and training raise the number of boxes, and the shift hardly matters. The dispersion ν is above 1, which means that the counts vary less than a Poisson model expects."
            case .orderedLogit, .orderedProbit: "A longer wait, a higher price and neutral staff lower the satisfaction. Booking online raises it a little."
            case .multinomial, .multinomialProbit: "Compared with coffee, juice is chosen more often on warm days. Both juice and tea are chosen less often in the morning. The temperature hardly matters for tea."
            case .cox: "The hazard ratio of an ordered part is about 0.3, so these repairs end much later. Small machines have a hazard ratio above 1, so their repairs end sooner."
            case _ where family.isCount: "People with a chronic illness go to the doctor about twice as often. Older people also go more often. The insurance matters less."
            default: "Repairs take about two to two and a half times as long if the part has to be ordered. They are shorter for small machines."
            }
        }
    }
}

extension ModelFamily {
    var outcomeAdvice: LocalizedStringResource {
        switch self {
        case .linear, .mixed: "What you want to explain. A numeric variable, such as a price or a blood pressure."
        case _ where isBinary: "What you want to explain. A variable with exactly two values."
        case _ where isCount: "What you want to explain. Whole numbers from 0, such as the number of visits."
        case _ where isOrdered: "What you want to explain. Categories that have an order, three or more."
        case .multinomial, .multinomialProbit: "What you want to explain. Categories without an order, three or more."
        default: "What you want to explain. How long something lasted, always above 0."
        }
    }

    var readingAdvice: LocalizedStringResource {
        switch self {
        case .linear, .mixed: "On **Results**, a coefficient is the change in the outcome, in its own units, for one unit more of a variable or for another category than the reference."
        case .logit: "On **Results**, an odds ratio above 1 means that the event is more likely, and below 1 less likely. **Marginal effects** give the change in the probability, which is easier to report."
        case .probit: "On **Results**, the sign of a coefficient gives the direction. Its size has no direct meaning, so report the **Marginal effects**, which give the change in the probability."
        case _ where isZeroInflated: "On **Results**, the first table explains the counts: a rate ratio of 1.20 means 20% more. The second explains the extra zeros: an odds ratio above 1 there means that a zero is more likely."
        case .heterogeneousCMP: "On **Results**, the first table explains the counts: a rate ratio of 1.20 means 20% more. The second explains the dispersion: a positive coefficient there means steadier counts."
        case _ where isCount: "On **Results**, a rate ratio of 1.20 means 20% more events, and 0.80 means 20% fewer. **Marginal effects** give the change in the count itself."
        case _ where isOrdered: "On **Results**, a positive coefficient means that higher categories are more likely. **Marginal effects** show the change in the probability of each category."
        case .multinomialProbit: "On **Results**, each category has its own coefficients, compared with the base. Their size has no direct meaning, so report the **Marginal effects**, which show the change in the probability of every category."
        case .multinomial: "On **Results**, each category has its own coefficients, compared with the base. **Marginal effects** show the change in the probability of every category, and are the clearest to report."
        case .cox: "On **Results**, a hazard ratio above 1 means that the duration tends to end sooner, and below 1 later."
        default: "On **Results**, a time ratio of 1.20 means durations that are 20% longer, and 0.80 means 20% shorter. The **Predict** tab gives a median duration."
        }
    }
}

extension ExportTable.Value {
    var shown: String {
        switch self {
        case .text(let text): text
        case .number(let x): x.formatted(.number.grouping(.never))
        }
    }
}
