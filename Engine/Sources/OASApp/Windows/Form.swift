#if os(Windows)
import Foundation

/// A form as the screens draw it: what can be chosen now, in order. Values are text, with "" for none and a point as the decimal sign.
struct FormSection: Encodable {
    let title: String
    var fields: [FormField]
    /// Plots of the data under the fields, and more of them behind a line.
    var plots: [PlotContentView] = [], moreTitle = "", more: [PlotContentView] = []
}

struct FormField: Encodable {
    struct Option: Encodable { let id: String, title: String; var help = "", isOff = false }
    enum Kind: String, Encodable { case choice, toggle, text, number, stepper, slider, color, button
        /// Words in place of a control; chips that are on or off, as ids with commas; the same with their order; and names that can be moved.
        case info, chips, numberedChips, order
        /// One choice with its explanation under each; a line of explanation; and a warning.
        case radio, note, warning
    }

    let id: String, kind: Kind, title: String
    var value = ""
    var options: [Option] = []
    var low = 0.0, high = 0.0
    var prompt = ""
    var help = ""
    /// Shown under the control.
    var note = ""
    /// Beside the title of a toggle, and the same as a warning.
    var detail = "", alert = ""
    var isOff = false

    static func choice(_ id: String, _ title: String, _ value: String, _ options: [(String, String)]) -> Self { .init(id: id, kind: .choice, title: title, value: value, options: options.map { Option(id: $0.0, title: $0.1) }) }
    static func toggle(_ id: String, _ title: String, _ value: Bool, help: String = "") -> Self { .init(id: id, kind: .toggle, title: title, value: value ? "true" : "false", help: help) }
    static func text(_ id: String, _ title: String, _ value: String, prompt: String) -> Self { .init(id: id, kind: .text, title: title, value: value, prompt: prompt) }
    static func number(_ id: String, _ title: String, _ value: Double?, prompt: String = "Auto") -> Self { .init(id: id, kind: .number, title: title, value: value.map { "\($0)" } ?? "", prompt: prompt) }
    static func info(_ id: String, _ title: String, _ text: String) -> Self { .init(id: id, kind: .info, title: title, value: text) }
    static func stepper(_ id: String, _ title: String, _ value: Int, _ range: ClosedRange<Int>, help: String = "") -> Self {
        .init(id: id, kind: .stepper, title: title, value: "\(value)", low: Double(range.lowerBound), high: Double(range.upperBound), help: help)
    }
    static func slider(_ id: String, _ title: String, _ value: Double, _ range: ClosedRange<Double>) -> Self { .init(id: id, kind: .slider, title: title, value: "\(value)", low: range.lowerBound, high: range.upperBound) }
}

/// Kinds of fields that several screens have.
extension FormField {
    private static func words(_ x: LocalizedStringResource) -> String { String(localized: x).replacing("**", with: "") }
    static func note(_ x: LocalizedStringResource) -> Self { .init(id: "", kind: .note, title: "", value: words(x)) }
    static func warning(_ x: LocalizedStringResource) -> Self { .init(id: "", kind: .warning, title: "", value: words(x)) }
    static func button(_ id: String, _ title: String) -> Self { .init(id: id, kind: .button, title: title) }
    /// Words beside a name.
    static func info(_ title: LocalizedStringResource, _ x: LocalizedStringResource) -> Self { .init(id: "info." + words(title), kind: .info, title: words(title), value: words(x)) }

    static func variable(_ id: String, _ title: String, none: String, _ options: [Variable], _ value: Int?) -> Self {
        .choice(id, title, value.map { "\($0)" } ?? "", [("", none)] + options.map { ("\($0.id)", $0.column.name) })
    }
    static func level(_ id: String, _ title: String, of variable: Variable, _ value: String?) -> Self {
        .choice(id, title, value ?? "", (value == nil ? [("", "Choose…")] : []) + variable.column.levels.map { ($0, $0) })
    }
    static func start(_ id: String, _ value: Double?, _ starts: [(label: String, place: Double)]) -> Self {
        .choice(id, "First time with it", value.map { "\($0)" } ?? "", [("", "Choose…")] + starts.map { ("\($0.place)", $0.label) })
    }

    /// An explanatory variable to tick, and its reference category once it is.
    static func predictor(_ v: Variable, isOn: Bool, reference: String?, _ prefix: String) -> [Self] {
        let c = v.column
        var toggle = toggle("\(prefix).\(v.id)", c.name, isOn)
        toggle.detail = words(c.kind.title) + (c.missingCount > 0 ? ", \(c.missingCount.formatted()) missing" : "")
        if c.hints.contains(.looksLikeIdentifier) { toggle.alert = "Looks like an ID" }
        guard isOn, let reference else { return [toggle] }
        var compare = choice("\(prefix)ref.\(v.id)", "Compare \(c.name) with", reference, c.levels.map { ($0, $0) })
        compare.help = "The reference category. Every other category's effect is measured against it."
        return [toggle, compare]
    }
}

/// The name of a case of an enumeration without values, and back.
func caseName(_ value: some Any) -> String { String(describing: value) }
func named<T: CaseIterable>(_ name: String, _ type: T.Type = T.self) -> T? { T.allCases.first { caseName($0) == name } }

extension Color {
    var hex: String {
        guard case .rgb(let r, let g, let b) = self else { return caseName(self) }
        return "#" + [r, g, b].map { let s = String(Int(($0 * 255).rounded()), radix: 16); return s.count == 1 ? "0" + s : s }.joined()
    }

    init?(hex: String) {
        guard hex.count == 7, hex.first == "#", let code = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        self.init(red: Double(code >> 16 & 255) / 255, green: Double(code >> 8 & 255) / 255, blue: Double(code & 255) / 255)
    }
}

/// SwiftUI's directions.
enum Axis { case horizontal, vertical }
#endif
