import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension ColumnKind {
    var title: LocalizedStringResource {
        switch self {
        case .numeric: "Numeric"
        case .binary: "Binary"
        case .categorical: "Categorical"
        case .date: "Date"
        case .empty: "Empty"
        }
    }

    var symbol: String {
        switch self {
        case .numeric: "number"
        case .binary: "circle.lefthalf.filled"
        case .categorical: "square.grid.2x2.fill"
        case .date: "calendar"
        case .empty: "circle.dashed"
        }
    }

    var color: Color {
        switch self {
        case .numeric: .blue
        case .binary: .purple
        case .categorical: .teal
        case .date: .pink
        case .empty: .gray
        }
    }
}

extension ColumnHint {
    var symbol: String {
        switch self {
        case .possiblyOrdered: "arrow.up.arrow.down"
        case .looksLikeIdentifier: "tag"
        default: "info.circle"
        }
    }
}
