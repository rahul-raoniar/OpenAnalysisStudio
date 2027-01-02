import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

enum Step: String, CaseIterable, Identifiable {
    case data, types, statistics, distributions, tests, beforeAfter, visualize, model, results, fitted

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .data: "Data"
        case .types: "Data Types"
        case .statistics: "Descriptive Statistics"
        case .distributions: "Distribution Fitter"
        case .tests: "Hypothesis Tests"
        case .beforeAfter: "Before and After"
        case .visualize: "Visualize"
        case .model: "Model"
        case .results: "Results"
        case .fitted: "Fitted Models"
        }
    }

    var symbol: String {
        switch self {
        case .data: "tablecells"
        case .types: "slider.horizontal.3"
        case .statistics: "sum"
        case .distributions: "chart.bar.doc.horizontal"
        case .tests: "checkmark.seal"
        case .beforeAfter: "arrow.left.arrow.right.square"
        case .visualize: "chart.xyaxis.line"
        case .model: "function"
        case .results: "chart.bar.xaxis"
        case .fitted: "square.stack"
        }
    }

    /// The Help page that fits this screen.
    var helpTopic: HelpTopic {
        switch self {
        case .data: .start
        case .types, .statistics: .data
        case .distributions: .distributions
        case .tests: .tests
        case .beforeAfter: .beforeAfter
        case .visualize: .plots
        case .model: .models
        case .results, .fitted: .results
        }
    }
}
