import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension RandomEffects {
    func title(hasSlopes: Bool) -> LocalizedStringResource {
        switch self {
        case .none: "None"
        case .mixed: hasSlopes ? "Random intercept and slopes" : "Random intercept"
        case .randomParameters: "Random parameters"
        }
    }

    func explanation(hasSlopes: Bool) -> LocalizedStringResource {
        switch self {
        case .none: "Every row is independent of the others."
        case .mixed where !hasSlopes: "For several rows from the same site, person or other group. Each group gets its own intercept."
        case .mixed: "For several rows from the same site, person or other group. Each group gets its own intercept, and the effects of variables can differ between groups too."
        case .randomParameters: "The effects of variables differ from one row, or one person or site with several rows, to the next. You choose how: normal, uniform, triangular or lognormal."
        }
    }
}
