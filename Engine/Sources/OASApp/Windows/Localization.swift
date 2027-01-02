#if !canImport(SwiftUI)
// Apple's Foundation looks up translations with these. There are none yet, so here they give the text itself.
import Foundation

struct LocalizedStringResource: ExpressibleByStringInterpolation, CustomStringConvertible, Hashable, Sendable {
    let key: String
    var description: String { key }
    init(stringLiteral value: String) { key = value }
    init(stringInterpolation: StringInterpolation) { key = stringInterpolation.text }

    struct StringInterpolation: StringInterpolationProtocol {
        var text = ""
        init(literalCapacity: Int, interpolationCount: Int) {}
        mutating func appendLiteral(_ literal: String) { text += literal }
        mutating func appendInterpolation(_ value: some CustomStringConvertible) { text += value.description }
        mutating func appendInterpolation(_ resource: LocalizedStringResource) { text += resource.key }
        mutating func appendInterpolation<F: FormatStyle>(_ value: F.FormatInput, format: F) where F.FormatOutput == String { text += format.format(value) }
    }
}

extension String {
    init(localized resource: LocalizedStringResource) { self = resource.key }
}
/// SwiftUI has a type of its own for text in views.
typealias LocalizedStringKey = LocalizedStringResource
#endif
