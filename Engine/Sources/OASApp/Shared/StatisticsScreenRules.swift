import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension Variable {
    /// How many rows have a value, and how many do not.
    var countText: String {
        let present = column.cells.count - column.missingCount
        return column.missingCount == 0
            ? String(localized: "\(present.formatted()) values")
            : String(localized: "\(present.formatted()) values, \(column.missingCount.formatted()) missing")
    }
}
