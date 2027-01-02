import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The plots of the data that the Visualize screen can draw.
enum PlotKind: String, CaseIterable, Identifiable {
    case histogram, density, cumulative, quantiles, box, violin, strip, means, bar, pie, scatter, bubble, line, heatmap, correlation, cramersV, theilsU, timeSeries

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .histogram: "Histogram"
        case .density: "Density"
        case .cumulative: "Cumulative share"
        case .quantiles: "Normal Q–Q"
        case .box: "Box plot"
        case .violin: "Violin plot"
        case .strip: "Strip plot"
        case .means: "Means"
        case .bar: "Bar chart"
        case .pie: "Pie chart"
        case .scatter: "Scatter plot"
        case .bubble: "Bubble chart"
        case .line: "Line chart"
        case .heatmap: "Heat map"
        case .correlation: "Correlations"
        case .cramersV: "Cramér’s V"
        case .theilsU: "Theil’s U"
        case .timeSeries: "Time series"
        }
    }

    var symbol: String {
        switch self {
        case .histogram: "chart.bar.fill"
        case .density: "waveform.path.ecg"
        case .cumulative: "chart.line.uptrend.xyaxis"
        case .quantiles: "line.diagonal"
        case .box: "align.vertical.center"
        case .violin: "diamond"
        case .strip: "circle.grid.3x3"
        case .means: "plusminus"
        case .bar: "chart.bar"
        case .pie: "chart.pie"
        case .scatter: "chart.dots.scatter"
        case .bubble: "circle.hexagongrid"
        case .line: "chart.xyaxis.line"
        case .heatmap: "square.grid.3x3.fill"
        case .correlation: "tablecells"
        case .cramersV: "square.grid.3x3.topleft.filled"
        case .theilsU: "square.grid.3x3.square"
        case .timeSeries: "calendar"
        }
    }

    var use: LocalizedStringResource {
        switch self {
        case .histogram: "How often each range of a numeric variable occurs."
        case .density: "The shape of a numeric variable as a smooth curve. Good for comparing groups."
        case .cumulative: "The share of rows at or below each value."
        case .quantiles: "Whether a variable follows a normal distribution. Points near the dashed line mean that it does."
        case .box: "The median, the middle half and the extremes, for each group."
        case .violin: "The full shape of a variable in each group, with its quartiles."
        case .strip: "Every value as a point, for each group. Best for small data."
        case .means: "The mean of each group with its 95% confidence interval."
        case .bar: "The number or percentage of rows in each category."
        case .pie: "The share of each category. A bar chart is easier to read with more than a few."
        case .scatter: "How two numeric variables go together."
        case .bubble: "A scatter plot in which the size of the points shows a third variable."
        case .line: "The mean of a variable along another one, such as time."
        case .heatmap: "How many rows have each combination of two variables."
        case .correlation: "The correlation of every pair of numeric variables."
        case .cramersV: "How strongly every pair of categorical variables goes together, from 0 to 1."
        case .timeSeries: "How the number of rows, or the sum or mean of a variable, changes by hour, day, week, month, quarter or year, with a moving average."
        case .theilsU: "How much knowing one categorical variable tells about another, from 0 to 1, for every pair and in both directions."
        }
    }

    /// What the plot is for.
    enum Purpose: CaseIterable {
        case distribution, groups, categories, time, relationships

        var title: LocalizedStringResource {
            switch self {
            case .distribution: "Distribution of one variable"
            case .groups: "Compare groups"
            case .categories: "Categories"
            case .time: "Over time"
            case .relationships: "Relationships"
            }
        }
        var color: Color {
            switch self {
            case .distribution: .blue
            case .groups: .purple
            case .categories: .green
            case .time: .pink
            case .relationships: .orange
            }
        }
    }
    var purpose: Purpose {
        switch self {
        case .histogram, .density, .cumulative, .quantiles: .distribution
        case .box, .violin, .strip, .means: .groups
        case .bar, .pie: .categories
        case .timeSeries, .line: .time
        case .scatter, .bubble, .heatmap, .correlation, .cramersV, .theilsU: .relationships
        }
    }

    enum Role { case x, y, group, size, facet }

    /// What the plot asks for, and whether it can do without.
    var roles: [(role: Role, isRequired: Bool)] {
        switch self {
        case .histogram, .density, .cumulative, .quantiles: [(.x, true), (.group, false), (.facet, false)]
        case .box, .violin, .strip, .means: [(.y, true), (.x, false), (.group, false), (.facet, false)]
        case .bar: [(.x, true), (.group, false), (.facet, false)]
        case .pie: [(.x, true)]
        case .scatter, .line: [(.x, true), (.y, true), (.group, false), (.facet, false)]
        case .timeSeries: [(.x, true), (.y, false), (.group, false), (.facet, false)]
        case .bubble: [(.x, true), (.y, true), (.size, true), (.group, false), (.facet, false)]
        case .heatmap: [(.x, true), (.y, true), (.facet, false)]
        case .correlation, .cramersV, .theilsU: []
        }
    }

    func accepts(_ kind: ColumnKind, as role: Role) -> Bool {
        let isGroup = kind == .categorical || kind == .binary
        return switch (role, self) {
        case (.group, _), (.facet, _): isGroup
        case (.x, .box), (.x, .violin), (.x, .strip), (.x, .means), (.x, .bar), (.x, .pie): isGroup
        case (.x, .heatmap), (.y, .heatmap): isGroup || kind == .numeric
        case (.x, .scatter), (.x, .line), (.x, .bubble), (.x, .timeSeries): kind == .numeric || kind == .date
        default: kind == .numeric
        }
    }

    /// Compares every pair of the chosen variables.
    var isMatrix: Bool { [.correlation, .cramersV, .theilsU].contains(self) }
    var hasPoints: Bool { [.strip, .scatter, .bubble, .quantiles, .means].contains(self) }
    var hasLines: Bool { [.density, .cumulative, .line, .timeSeries, .scatter, .box, .violin, .means].contains(self) }
    var hasBars: Bool { self == .bar || self == .histogram }
    var hasGroupsOnAxis: Bool { [.box, .violin, .strip, .means, .bar].contains(self) }
    var allowsLogarithm: Bool { [.scatter, .bubble, .line, .strip, .box].contains(self) }
}

enum PlotPalette: String, CaseIterable {
    case standard, colorBlind, muted, gray

    var title: LocalizedStringResource {
        switch self {
        case .standard: "Standard"
        case .colorBlind: "Color-blind safe"
        case .muted: "Muted"
        case .gray: "Grays, for print"
        }
    }

    /// The second is that of Okabe & Ito (2008).
    private var codes: [UInt32] {
        switch self {
        case .standard: [0x0A84FF, 0xFF9F0A, 0x30B050, 0xAF52DE, 0xFF375F, 0x30B0C7, 0x8E6E53, 0x5E5CE6]
        case .colorBlind: [0x0072B2, 0xE69F00, 0x009E73, 0xCC79A7, 0x56B4E9, 0xD55E00, 0xF0E442, 0x000000]
        case .muted: [0x5B7C99, 0xC58B5C, 0x7A9E7E, 0x9B7BA6, 0xB56576, 0x6B9AA8, 0xA69F88, 0x6D6875]
        case .gray: [0x252525, 0x969696, 0x636363, 0xBDBDBD, 0x454545, 0xACACAC, 0x7C7C7C, 0xD0D0D0]
        }
    }

    func color(_ i: Int) -> Color {
        let code = codes[i % codes.count]
        return Color(red: Double(code >> 16 & 255) / 255, green: Double(code >> 8 & 255) / 255, blue: Double(code & 255) / 255)
    }
}

/// Everything chosen on the Visualize screen.
struct PlotDesign: Equatable, Sendable {
    enum Measure: CaseIterable { case rows, percent, percentWithin }
    enum Arrangement: CaseIterable { case sideBySide, stacked }
    enum Trend: CaseIterable { case none, line, smooth }
    enum BarLabel: CaseIterable {
        case none, count, percent, both

        var title: LocalizedStringResource {
            switch self {
            case .none: "None"
            case .count: "Count"
            case .percent: "Proportion"
            case .both: "Count and proportion"
            }
        }
    }
    enum BarLabelPlace: CaseIterable {
        case above, top, middle, base

        var title: LocalizedStringResource {
            switch self {
            case .above: "Above the bar"
            case .top: "Inside, at the top"
            case .middle: "In the middle"
            case .base: "At the base"
            }
        }
    }

    var kind = PlotKind.histogram
    var x: Int?, y: Int?, group: Int?, size: Int?, facet: Int?
    /// For the correlations. Nil means all numeric variables.
    var chosen: Set<Int>?
    /// For Cramér's V and Theil's U. Nil means all categorical variables that do not look like names.
    var chosenCategories: Set<Int>?

    var bins: Int?
    var measure = Measure.rows
    var arrangement = Arrangement.sideBySide
    var trend = Trend.none
    var usesRanks = false
    /// Nil lets the plot choose.
    var period: TimePeriod?
    var timeMeasure = TimeSeries.Measure.count
    /// How many periods a moving average spans; 1 means none.
    var movingAverage = 1
    var isHorizontal = false
    var isSorted = false
    var showsPoints = false
    var showsValues = true
    /// Nil follows the plot: bar charts have labels and histograms do not.
    var chosenBarLabel: BarLabel?
    var barLabelPlace = BarLabelPlace.middle
    var barLabel: BarLabel {
        get { chosenBarLabel ?? (kind != .bar ? .none : measure == .rows ? .count : .percent) }
        set { chosenBarLabel = newValue }
    }
    /// Shows values at the pointer. Never part of saved images.
    var showsHover = true

    var title = ""
    var xLabel = "", yLabel = ""
    var xLow: Double?, xHigh: Double?, yLow: Double?, yHigh: Double?
    var xIsLogarithmic = false, yIsLogarithmic = false
    var palette = PlotPalette.standard
    /// For plots without groups. Nil takes the first of the palette.
    var color: Color?
    var opacity = 0.8
    var pointSize = 30.0
    var lineWidth = 2.0
    var showsGrid = true
    var showsLegend = true
    var height = 420.0

    subscript(role: PlotKind.Role) -> Int? {
        get {
            switch role {
            case .x: x
            case .y: y
            case .group: group
            case .size: size
            case .facet: facet
            }
        }
        set {
            switch role {
            case .x: x = newValue
            case .y: y = newValue
            case .group: group = newValue
            case .size: size = newValue
            case .facet: facet = newValue
            }
        }
    }

    /// Changes the plot, keeps the variables that suit it, and fills in those it needs.
    mutating func use(_ kind: PlotKind, _ variables: [Variable]) {
        self.kind = kind
        // These belong to the axes of the plot before.
        (xLabel, yLabel, xLow, xHigh, yLow, yHigh) = ("", "", nil, nil, nil, nil)
        if !kind.allowsLogarithm { (xIsLogarithmic, yIsLogarithmic) = (false, false) }
        makeSuitable(variables)
    }

    mutating func makeSuitable(_ variables: [Variable]) {
        var taken: Set<Int> = []
        for (role, isRequired) in kind.roles {
            if let id = self[role], !variables.indices.contains(id) || !kind.accepts(variables[id].column.kind, as: role) || taken.contains(id) && isRequired { self[role] = nil }
            if self[role] == nil, isRequired {
                var suitable = variables.filter { kind.accepts($0.column.kind, as: role) && !taken.contains($0.id) }
                // Dates come before other numbers.
                if kind == .timeSeries, role == .x, case let dates = suitable.filter({ $0.column.kind == .date }), !dates.isEmpty { suitable = dates }
                // Names and numbers of rows are seldom worth a plot.
                self[role] = (suitable.first { !$0.column.hints.contains(.looksLikeIdentifier) } ?? suitable.first)?.id
            }
            if let id = self[role] { taken.insert(id) }
        }
        chosen?.formIntersection(variables.filter { $0.column.kind == .numeric }.map(\.id))
        chosenCategories?.formIntersection(variables.filter { $0.column.kind == .categorical || $0.column.kind == .binary }.map(\.id))
    }

    /// What is still missing, or nil if the plot can be drawn.
    func problem(_ variables: [Variable]) -> LocalizedStringResource? {
        if kind.isMatrix, matrix(variables.map(\.column)).count < 2 { return kind == .correlation ? "Choose at least two numeric variables." : "Choose at least two categorical variables." }
        if kind.isMatrix { return nil }
        if kind.roles.contains(where: { $0.isRequired && self[$0.role] == nil }) { return "This sheet has no suitable variables for this plot. Check the types on the Data Types screen." }
        return nil
    }

    /// The variables that a matrix can show.
    func suitable(_ column: DataColumn) -> Bool {
        kind == .correlation ? column.kind == .numeric : column.kind == .categorical || column.kind == .binary
    }
    func isInMatrix(_ column: DataColumn) -> Bool {
        guard suitable(column) else { return false }
        return kind == .correlation ? chosen?.contains(column.id) ?? true : chosenCategories?.contains(column.id) ?? !column.hints.contains(.looksLikeIdentifier)
    }
    func matrix(_ columns: [DataColumn]) -> [DataColumn] { columns.filter(isInMatrix) }
}
