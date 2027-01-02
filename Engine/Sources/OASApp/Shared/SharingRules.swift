import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

/// A table as it is shown, for the pasteboard.
struct TableText: Equatable {
    let headers: [String]
    let rows: [[String]]

    var tabbed: String {
        ([headers] + rows).map { $0.map { $0.replacing(/[\t\r\n]+/, with: " ") }.joined(separator: "\t") }.joined(separator: "\n")
    }

    /// Word and Excel paste this as a real table.
    var html: String {
        func escape(_ text: String) -> String {
            text.replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;")
        }
        func row(_ cells: [String], _ tag: String) -> String {
            "<tr>" + cells.enumerated().map { "<\(tag) align=\"\($0 == 0 ? "left" : "right")\">\(escape($1))</\(tag)>" }.joined() + "</tr>"
        }
        return "<html><head><meta charset=\"utf-8\"></head><body><table>" + row(headers, "th") + rows.map { row($0, "td") }.joined() + "</table></body></html>"
    }
}
