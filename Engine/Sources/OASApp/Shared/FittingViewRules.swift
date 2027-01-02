import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension FitProgress.Stage {
    var title: LocalizedStringKey {
        switch self {
        case .model: "Your model"
        case .tests: "Variable tests"
        case .effects: "Average effects"
        }
    }
    var activity: LocalizedStringKey {
        switch self {
        case .model: "Finding the best fit"
        case .tests: "Testing each variable"
        case .effects: "Averaging the effects"
        }
    }
    var color: Color {
        switch self {
        case .model: .blue
        case .tests: .teal
        case .effects: .purple
        }
    }
}
