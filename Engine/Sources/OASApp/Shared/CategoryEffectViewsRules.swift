import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension FittedModel {
    /// The random effects of a multinomial model carry the names of their categories already.
    func title(_ parameter: ExtraParameter) -> String {
        if family.isZeroInflated, parameter.kind == .groupDeviation { return String(localized: "Std. deviation between groups, expected count") }
        guard !categoryEffects.isEmpty else { return parameter.kind.title }
        return switch parameter.kind {
        case .slopeDeviation(let name): String(localized: "Std. deviation of \(name)")
        case .correlation(let a, let b): String(localized: "Correlation of \(a) and \(b)")
        default: parameter.kind.title
        }
    }
}
