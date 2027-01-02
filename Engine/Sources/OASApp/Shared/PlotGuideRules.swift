import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension PlotKind {
    /// What the Visualize screen calls a choice of this plot.
    func name(of role: Role) -> LocalizedStringResource {
        switch role {
        case .x: hasGroupsOnAxis ? (self == .bar ? "Categories" : "Groups") : self == .timeSeries ? "Date or time" : [.scatter, .bubble, .line, .heatmap].contains(self) ? "X" : "Variable"
        case .y: hasGroupsOnAxis ? "Variable" : self == .timeSeries ? "Values" : "Y"
        case .group: "Color by"
        case .size: "Size by"
        case .facet: "One panel per"
        }
    }

    /// The columns of the example for each choice.
    private var exampleColumns: [(role: Role, column: String)] {
        switch self {
        case .histogram, .quantiles: [(.x, "price_thousands")]
        case .density, .cumulative: [(.x, "area_m2"), (.group, "home_type")]
        case .box, .violin, .strip, .means: [(.y, "price_thousands"), (.x, "district")]
        case .bar: [(.x, "district"), (.group, "home_type")]
        case .pie: [(.x, "district")]
        case .scatter: [(.x, "area_m2"), (.y, "price_thousands"), (.group, "home_type")]
        case .bubble: [(.x, "area_m2"), (.y, "price_thousands"), (.size, "age_years"), (.group, "home_type")]
        case .line: [(.x, "rooms"), (.y, "price_thousands")]
        case .heatmap: [(.x, "district"), (.y, "home_type")]
        case .timeSeries: [(.x, "sold_on")]
        case .correlation, .cramersV, .theilsU: []
        }
    }

    func exampleDesign(_ data: [DataColumn]) -> PlotDesign {
        var design = PlotDesign()
        design.kind = self
        for (role, column) in exampleColumns { design[role] = data.first { $0.name == column }?.id }
        if self == .scatter { design.trend = .line }
        if self == .timeSeries { (design.period, design.movingAverage) = (.month, 3) }
        return design
    }

    var steps: [LocalizedStringResource] {
        var steps: [LocalizedStringResource] = [
            "Choose **File > Open Data File or Saved Models** (⌘O) and open your Excel or CSV file. To practise, click **Try This Example** above, which does the next steps for you.",
            "Open **Data Types** and check that numbers are **Numeric**, groups are **Binary** or **Categorical**, and dates are **Date**.",
            "Open **Visualize** and click **\(String(localized: title))** under **\(String(localized: purpose.title))**.",
        ]
        for (role, column) in exampleColumns { steps.append("At **\(String(localized: name(of: role)))**, choose **\(column)**.") }
        if isMatrix { steps.append("Every suitable variable is ticked under **Variables**. Untick those that you do not want to see.") }
        if self == .scatter { steps.append("At **Trend**, choose **Straight line**.") }
        if self == .timeSeries { steps.append("At **Group by**, choose **Month**, and set **Moving average** to 3.") }
        steps.append("Point at any part of the plot to see its values. The plot changes at once when you change a choice.")
        steps.append("Click **Save Plot** to choose the size, the resolution (DPI) and the words on the axes.")
        return steps
    }

    var guideInputs: [TestInput] {
        var list = roles.map { role, isRequired in
            let use: LocalizedStringResource = switch role {
            case .x where self == .timeSeries: "The date or time of each row. A numeric variable, such as a year, works as well."
            case .x where hasGroupsOnAxis: self == .bar ? "The variable whose categories get a bar each." : "The variable whose categories are drawn side by side. Without it, all rows are drawn together."
            case .x where self == .pie: "The variable whose categories get a slice each."
            case .x where [.scatter, .bubble, .line].contains(self): "The variable on the horizontal axis, numeric or a date."
            case .x where self == .heatmap: "The variable on the horizontal axis. Numbers are put into ranges."
            case .x: "The numeric variable to draw."
            case .y where self == .timeSeries: "A numeric variable to add up or to average in each period. Without it, the plot counts rows."
            case .y where self == .heatmap: "The variable on the vertical axis. Numbers are put into ranges."
            case .y where self == .line: "The numeric variable whose mean is drawn."
            case .y: "The numeric variable on the vertical axis."
            case .group: "Draws each category of this variable in its own color."
            case .size: "A numeric variable that sets the size of each point."
            case .facet: "Gives each category of this variable a panel of its own."
            }
            return TestInput(name: name(of: role), isRequired: isRequired, use: use)
        }
        func add(_ name: LocalizedStringResource, _ use: LocalizedStringResource) { list.append(TestInput(name: name, isRequired: false, use: use)) }
        if isMatrix { list.append(TestInput(name: "Variables", isRequired: true, use: self == .correlation ? "Two or more numeric variables." : "Two or more variables with categories. Names and numbers of rows are left out until you tick them.")) }
        if self == .histogram || self == .heatmap { add("Bins", "How many ranges the numbers are put into. The app chooses until you change it. Every range of whole numbers covers equally many of them, so there can be fewer bars than you ask for.") }
        if self == .histogram || self == .bar { add("Show", "The number of rows, or their percentage.") }
        if self == .bar { add("Bars", "With **Color by**, puts the bars side by side or stacks them.") }
        if self == .scatter || self == .bubble { add("Trend", "Adds a straight line or a smooth curve.") }
        if self == .correlation { add("Correlation", "**Pearson** measures how close the points are to a straight line. **Spearman** uses ranks, and suits curved relationships and extreme values.") }
        if self == .timeSeries {
            add("Group by", "The length of each period. **Automatic** chooses one that suits the dates.")
            add("Moving average", "The mean of each period and those before it, which shows the trend behind the ups and downs.")
        }
        if hasBars { add("Bar labels", "The count, the proportion or both, at the position you choose.") }
        if self != .pie, !isMatrix { add("Axes", "The words, the first and last value, and a logarithmic scale where it makes sense.") }
        add("Style", "The title, colors, sizes, grid and legend.")
        return list
    }

    /// True of the example data, which are made to show it.
    var expected: LocalizedStringResource {
        switch self {
        case .histogram: "Most homes cost between 100 and 250 thousand. The bars reach further to the right, because a few homes are very expensive."
        case .density: "Two curves that overlap. The one of the houses lies further to the right, because houses are larger than flats."
        case .cumulative: "The curve of the houses lies to the right of that of the flats: for nearly every area, a smaller share of the houses than of the flats is below it."
        case .quantiles: "Points close to the dashed line in the middle and above it at both ends. The prices are not normal: a few homes are very expensive, and none is very cheap."
        case .box: "The box of Center is the highest. The other three districts are lower and close to each other."
        case .violin: "The shape of Center lies the highest. All shapes are wide where most homes are and thin at the top."
        case .strip: "One point for each home. The points of Center lie higher than those of the other districts."
        case .means: "The mean of Center is well above the others, and its interval does not overlap theirs."
        case .bar: "In Center most homes are flats. In the other districts most are houses."
        case .pie: "Four slices of about the same size."
        case .scatter: "Larger homes cost more: the points rise from left to right, and so do both lines."
        case .bubble: "Larger homes cost more. At the same area, the larger circles, which are the older homes, tend to lie lower."
        case .line: "The mean price rises with the number of rooms."
        case .heatmap: "The darkest cell joins Center and Flat. Houses in Center are rare."
        case .correlation: "Area and rooms have a correlation close to 1. Both have a moderate positive one with the price. The age of the home has a negative one with the price, and only a weak one with the area."
        case .cramersV: "The strongest link is between district and zone, because each district lies in one zone. Home type and garden also go together."
        case .theilsU: "Knowing the district tells you the zone completely, so that cell is 1. Knowing the zone tells you much less about the district. This is what Cramér’s V cannot show."
        case .timeSeries: "More homes are sold in summer than in winter, in both years. The moving average shows this more smoothly than the months."
        }
    }
}

extension ExampleSheet {
    /// One sheet with every kind of variable that a plot can use.
    static func homes() -> ExampleSheet {
        var random = ExampleNumbers(41)
        let start = Date(timeIntervalSince1970: 1_672_531_200) // 1 January 2023
        var days: [Double] = []
        while days.count < 400 {
            let day = random.uniform(0, 730)
            // Most sales are in July.
            if random.chance(0.5 - 0.42 * cos(2 * .pi * (day - 15) / 365)) { days.append(day) }
        }
        let rows: [[ExportTable.Value]] = days.sorted().map { day in
            let district = random.pick(["Center", "North", "South", "West"]), isHouse = random.chance(district == "Center" ? 0.15 : 0.65)
            let rooms = isHouse ? random.uniform(3, 7) : random.uniform(1, 4)
            let area = (20 * rooms + 12 + 9 * random.normal()).rounded(), age = random.uniform(0, 90)
            let price = exp(4.35 + 0.0085 * area - 0.005 * age + (district == "Center" ? 0.75 : 0) + 0.16 * random.normal())
            return [.text(start.addingTimeInterval(day * 86_400).formatted(.iso8601.year().month().day())), .text(district), .text(district == "Center" || district == "North" ? "Inner" : "Outer"),
                    .text(isHouse ? "House" : "Flat"), .text(random.chance(isHouse ? 0.85 : 0.1) ? "Yes" : "No"), .number(rooms), .number(max(15, area)), .number(age), .number(random.rounded(price, 1))]
        }
        return ExampleSheet(fileName: "Example Plots", story: "Each row is one home that was sold.", columns: [
            .init(name: "sold_on", meaning: "The date of the sale."),
            .init(name: "district", meaning: "One of four districts."),
            .init(name: "zone", meaning: "Inner or Outer. Every district lies in one zone."),
            .init(name: "home_type", meaning: "Flat or House."),
            .init(name: "garden", meaning: "Yes or No."),
            .init(name: "rooms", meaning: "The number of rooms."),
            .init(name: "area_m2", meaning: "The floor area in square meters."),
            .init(name: "age_years", meaning: "The age of the home."),
            .init(name: "price_thousands", meaning: "The price."),
        ], rows: rows, family: .linear, outcome: "", predictors: [], hasDates: true)
    }
}
