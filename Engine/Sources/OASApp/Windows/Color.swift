#if !canImport(SwiftUI)
/// The colors that the rules name, in place of SwiftUI's. The screens decide what the system colors look like.
enum Color: Hashable, Sendable {
    case blue, purple, green, orange, teal, pink, indigo, brown, gray, cyan, red, yellow, mint
    case rgb(red: Double, green: Double, blue: Double)

    init(red: Double, green: Double, blue: Double) { self = .rgb(red: red, green: green, blue: blue) }
}
#endif
