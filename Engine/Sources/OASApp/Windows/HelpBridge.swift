#if os(Windows)
import Foundation
import OASData
import OASModels

/// What the guides call differently on Windows. They are written for the Mac app; a test checks that each of these is still in use, and that nothing of the Mac is left.
enum WindowsWords {
    static let all: [(mac: String, windows: String)] = [
        ("(⌘O)", "(Ctrl+O)"), ("(⌘S)", "(Ctrl+S)"), ("press ⌘?", "press F1"),
        ("the file on your Mac", "the file on your computer"), ("stays on this Mac", "stays on this computer"), ("on any Mac", "on any computer"),
        ("open other data or quit", "open other data or close the app"),
        ("open a group with **+** and select a model", "click a group and select a model"), ("click **+** beside **", "click **"),
        ("The **Save** menu at the top right", "**Save Results** at the top right"), ("in the **Save** menu of the Results screen", "under **Save Results** on the Results screen"),
        ("Click **Save** on the plot", "Click **Save Plot** above the plot"), ("**Save** writes a report", "**Save Results** writes a report"),
        ("Click **Save** in the toolbar for", "Click **Save Results** beside the answer for"), ("Click **Clear** to use", "Click **Clear Selection** to use"),
        ("at **Compare with**", "at **Compare … with**"),
        ("**Fill gaps along a straight line**", "**Fill gaps from missing values along a straight line**"), ("**Let them change over time**", "**Let the coefficients change over time**"),
    ]

    static func of(_ text: String) -> String { all.reduce(text) { $0.replacing($1.mac, with: $1.windows) } }
    static func of(_ text: LocalizedStringResource) -> LocalizedStringResource { .init(stringLiteral: of(String(localized: text))) }
}

/// Words with ** around those in bold.
private func say(_ x: LocalizedStringResource) -> String { WindowsWords.of(String(localized: x)) }

extension HelpDestination {
    /// "topic.start", "guide.model.logit" or "test.welchT", as the screens name a page.
    var name: String {
        switch self {
        case .topic(let topic): "topic.\(topic.rawValue)"
        case .guide(.model(let family)): "guide.model.\(caseName(family))"
        case .guide(let guide): "guide.\(caseName(guide))"
        case .test(let test): "test.\(test.rawValue)"
        case .plot(let kind): "plot.\(kind.rawValue)"
        case .series(let kind): "series.\(kind.rawValue)"
        }
    }

    static let all: [HelpDestination] = HelpTopic.allCases.map(Self.topic) + Guide.all.map(Self.guide) + HypothesisTest.allCases.map(Self.test) + PlotKind.allCases.map(Self.plot) + SeriesKind.allCases.map(Self.series)
    private static let named = Dictionary(uniqueKeysWithValues: all.map { ($0.name, $0) })
    init?(name: String) { if let page = Self.named[name] { self = page } else { return nil } }

    /// The example that the page opens.
    var example: Example? {
        switch self {
        case .topic(.beforeAfter): .study
        case .topic: nil
        case .guide(let guide): .model(guide)
        case .test(let test): .test(test)
        case .plot(let kind): .plot(kind)
        case .series(let kind): .series(kind)
        }
    }
}

/// The list at the side of the Help window.
struct HelpListView: Encodable {
    struct Page: Encodable { let id: String, title: String }
    /// Pages that stand alone have no title for their group.
    struct Group: Encodable { let title: String, pages: [Page] }
    struct Section: Encodable { let title: String, groups: [Group] }
    let sections: [Section]
    /// The topics in the Help menu.
    let topics: [Page]

    init() {
        func page(_ x: HelpDestination) -> Page { Page(id: x.name, title: say(x.title)) }
        func group(_ title: LocalizedStringResource, _ pages: [HelpDestination]) -> Group { Group(title: say(title), pages: pages.map(page)) }
        func topics(_ x: HelpTopic...) -> Group { group("", x.map(HelpDestination.topic)) }
        sections = [
            Section(title: "General", groups: [topics(.start, .data, .otherSoftware)]),
            Section(title: "Distributions", groups: [topics(.distributions)]),
            Section(title: "Plots", groups: [topics(.plots)] + PlotKind.Purpose.allCases.map { purpose in group(purpose.title, PlotKind.allCases.filter { $0.purpose == purpose }.map(HelpDestination.plot)) }),
            Section(title: "Hypothesis tests", groups: [topics(.tests)] + HypothesisTest.Family.allCases.map { family in group(family.title, HypothesisTest.allCases.filter { $0.family == family }.map(HelpDestination.test)) }),
            Section(title: "Models", groups: [topics(.models, .results)] + OutcomeType.allCases.map { type in group(type.title, type.families.map { .guide(.model($0)) }) } + [
                group(SeriesKind.groupTitle, [.topic(.series)] + SeriesKind.allCases.map(HelpDestination.series)),
                group("Random effects", Guide.effects.map(HelpDestination.guide)),
                group("Before and after", [.topic(.beforeAfter), .guide(.beforeAfter)]),
            ]),
        ]
        self.topics = HelpTopic.allCases.filter { $0 != .start }.map { page(.topic($0)) }
    }
}

struct HelpPageView: Encodable {
    struct Block: Encodable {
        enum Kind: String, Encodable {
            /// The title of a part, of an entry, and of a group of models with its color.
            case section, entry, outcome
            case text, quiet, warning
            /// The button that opens the example, what it does, and the top of its data sheet.
            case example, sheet
            /// Numbered steps; names with their meaning; inputs as name, need and use; and names that open their page with what it is for.
            case steps, pairs, inputs, pages
            /// Words in front of links to other pages, and the result of an example.
            case links, result
        }
        let kind: Kind
        var text = "", color = ""
        var headers: [String] = [], rows: [[String]] = []
    }

    let id: String, title: String, subtitle: String
    var badge: String?, isParametric = false
    /// The example that "Try This Example" opens: its group and its kind.
    var exampleName = "", exampleKind: String?
    private(set) var blocks: [Block] = []

    init(_ page: HelpDestination) {
        (id, title) = (page.name, say(page.title))
        if let example = page.example { (exampleName, exampleKind) = example.request }
        switch page {
        case .topic(let topic):
            subtitle = ""
            for entry in topic.entries { add(entry) }
            switch topic {
            case .models:
                for type in OutcomeType.allCases {
                    blocks.append(.init(kind: .outcome, text: say(type.title), color: type.color.hex))
                    for family in type.families { add(.init(family.title, family.advice)) }
                }
                blocks.append(.init(kind: .outcome, text: say(SeriesKind.groupTitle), color: SeriesKind.color.hex))
                for kind in SeriesKind.allCases { add(.init(kind.title, kind.use)) }
            case .beforeAfter: tryIt("Opens made-up data in the main window: 150 junctions, of which 25 with many crashes were rebuilt. Every choice is filled in, and the result appears at once.")
            case .plots: blocks += [.init(kind: .entry, text: "The kinds of plot"), .init(kind: .pages, rows: PlotKind.allCases.map { [HelpDestination.plot($0).name, say($0.title), say($0.use)] })]
            default: break
            }
        case .guide(let guide):
            subtitle = ""
            let sheet = guide.sheet
            section("What it is for", guide.purpose)
            tryIt("Opens the made-up data below in the main window, with the model and all its choices filled in. Look at the choices, and click **Fit Model**.")
            section("How to lay out your data", guide.layout)
            add("The first row holds the names of the variables. Your own names can be anything. Leave a cell empty if its value is missing.")
            show(sheet, sheet.story)
            steps(guide.steps(sheet, (try? sheet.data) ?? []))
            section("What you should see", guide.expected)
            inputs(guide.inputs(sheet.family).map { ($0.name, $0.need == .required ? "Required" : $0.need == .optional ? "Optional" : "If shown", $0.use) })
        case .test(let test):
            let info = test.info
            subtitle = "\(say(test.family.title)): \(say(test.topic.title))"
            (badge, isParametric) = (test.kindTitle.map(say), test.isParametric == true)
            tryIt("Opens the made-up data below in the main window, with the test and all its choices filled in. The result appears at once.")
            section("When to use it", info.use)
            if !test.counterparts.isEmpty {
                blocks.append(.init(kind: .links, text: test.isParametric == true ? "Nonparametric alternative:" : "Parametric alternative:", rows: test.counterparts.map { [HelpDestination.test($0).name, say($0.info.title)] }))
            }
            section("Null hypothesis", info.null)
            section("What it assumes", info.assumes)
            let sheet = ExampleSheet(test: test), columns = (try? sheet.data) ?? []
            show(sheet, test.layout)
            steps(test.steps)
            inputs(test.guideInputs.map { ($0.name, $0.isRequired ? "Required" : "Optional", $0.use) })
            section("How to read the result", "**In plain words** gives the answer in one sentence. A p-value below 0.05 speaks against the null hypothesis. A larger one does not prove that it is true.")
            let choice = columns.isEmpty ? nil : test.exampleChoice(columns)
            if let choice, let result = try? choice.run(columns) {
                let report = TestReport(choice: choice, result: result, variables: choice.usedColumns.map { columns[$0].name })
                blocks.append(.init(kind: .result, text: "With the example sheet:", rows: [[report.conclusion, report.citation]]))
                if let method = result.method { add("The table **\(String(localized: method.title))** compares the groups two by two. Its p-values are already corrected for making many comparisons.") }
            }
        case .plot(let kind):
            subtitle = say(kind.purpose.title)
            section("What it shows", kind.use)
            tryIt("Opens the made-up data below in the main window and draws the plot. Then change the choices and see what they do.")
            let sheet = ExampleSheet.homes()
            show(sheet, sheet.story)
            steps(kind.steps)
            section("What you should see", kind.expected)
            inputs(kind.guideInputs.map { ($0.name, $0.isRequired ? "Required" : "Optional", $0.use) })
        case .series(let kind):
            subtitle = say(SeriesKind.groupTitle)
            tryIt("Opens the made-up data below in the main window, with the model and all its choices filled in. Click **Fit Model** to see the results.")
            section("When to use it", kind.use)
            section("How it works", kind.explanation)
            for entry in kind.forms { add(entry) }
            section("How to read the result", kind.reading)
            let sheet = kind.sheet
            show(sheet, sheet.story)
        }
    }

    private mutating func add(_ text: LocalizedStringResource) { blocks.append(.init(kind: .text, text: say(text))) }
    private mutating func add(_ entry: HelpEntry) { blocks += [.init(kind: .entry, text: say(entry.title)), .init(kind: .text, text: say(entry.text))] }
    private mutating func section(_ title: LocalizedStringResource, _ text: LocalizedStringResource) {
        blocks.append(.init(kind: .section, text: say(title)))
        add(text)
    }
    private mutating func tryIt(_ text: LocalizedStringResource) { blocks.append(.init(kind: .example, text: say(text))) }
    private mutating func show(_ sheet: ExampleSheet, _ text: LocalizedStringResource) {
        section("Example data sheet", text)
        blocks.append(.init(kind: .warning, text: say(HelpSheetView.warning)))
        blocks.append(.init(kind: .sheet, text: "View All \(sheet.rows.count) Rows", headers: sheet.columns.map(\.name), rows: sheet.rows.prefix(6).map { $0.map(\.shown) }))
        blocks.append(.init(kind: .pairs, rows: sheet.columns.map { [$0.name, say($0.meaning)] }))
    }
    private mutating func steps(_ all: [LocalizedStringResource]) { blocks += [.init(kind: .section, text: "Step by step"), .init(kind: .steps, rows: all.map { [say($0)] })] }
    private mutating func inputs(_ all: [(LocalizedStringResource, String, LocalizedStringResource)]) {
        blocks += [.init(kind: .section, text: "What each input does"), .init(kind: .inputs, rows: all.map { [say($0.0), $0.1, say($0.2)] })]
    }
}

extension Example {
    /// How the screens ask for it.
    var request: (name: String, kind: String?) {
        switch self {
        case .model(.model(let family)): ("model", "model.\(caseName(family))")
        case .model(let guide): ("model", caseName(guide))
        case .test(let test): ("test", test.rawValue)
        case .plot(let kind): ("plot", kind.rawValue)
        case .series(let kind): ("series", kind.rawValue)
        case .study: ("study", nil)
        }
    }
}

/// The whole data sheet of a guide.
struct HelpSheetView: Encodable {
    static let warning: LocalizedStringResource = "Example only. These data are made up to show how to lay out a file. Do not use them, or any result from them, for research or decisions. Use your own data."
    let story: String, warning: String, headers: [String], isNumber: [Bool], rows: [[String]]
    /// For the file, which says in its name that the data are made up. Only a CSV file gives dates back as dates.
    let fileName: String, hasDates: Bool

    init(_ sheet: ExampleSheet) {
        (story, warning) = (say(sheet.story), say(Self.warning))
        (headers, rows) = (sheet.columns.map(\.name), sheet.rows.map { $0.map(\.shown) })
        isNumber = (try? sheet.data)?.map { $0.kind == .numeric } ?? headers.map { _ in false }
        (fileName, hasDates) = (Example.fileName(sheet.fileName), sheet.hasDates)
    }
}

struct HelpMatchView: Encodable {
    let title: String, text: String, page: String, pageTitle: String

    static func all(_ query: String) -> [Self] {
        HelpEntry.matches(query).map { .init(title: say($0.entry.title), text: say($0.entry.text), page: $0.page.name, pageTitle: say($0.page.title)) }
    }
}

struct AboutView: Encodable {
    let purpose = say(AboutText.purpose), story = say(AboutText.story), developer = AboutText.developer, license = say(AboutText.license), copyright = say(AboutText.copyright)
    let website = AboutText.website.absoluteString, sourceCode = AboutText.sourceCode.absoluteString
    let citation: String
    init(version: String) { citation = say(AboutText.citation(version)) }
}
#endif
