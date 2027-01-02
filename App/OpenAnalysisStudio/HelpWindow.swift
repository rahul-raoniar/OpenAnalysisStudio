import OASModels
import SwiftUI

struct HelpWindow: View {
    static let id = "help"
    @Binding var state: HelpState
    /// Kept here because a redraw of the whole app at each letter would lose fast typing.
    @State private var query = ""
    /// The groups in the sidebar that were opened by hand.
    @State private var opened: Set<[HelpDestination]> = []

    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(
                get: { isSearching ? nil : state.page },
                set: { if let page = $0 { state.show(page) } })) {
                Section("General") { ForEach([HelpTopic.start, .data, .otherSoftware]) { row(.topic($0)) } }
                Section("Distributions") { row(.topic(.distributions)) }
                Section("Plots") {
                    row(.topic(.plots))
                    ForEach(PlotKind.Purpose.allCases, id: \.self) { purpose in
                        group("\(Text(purpose.title))", "chart.xyaxis.line", PlotKind.allCases.filter { $0.purpose == purpose }.map(HelpDestination.plot))
                    }
                }
                Section("Hypothesis tests") {
                    row(.topic(.tests))
                    ForEach(HypothesisTest.Family.allCases, id: \.self) { family in
                        group("\(Text(family.title))", family.symbol, HypothesisTest.allCases.filter { $0.family == family }.map(HelpDestination.test))
                    }
                }
                Section("Models") {
                    ForEach([HelpTopic.models, .results]) { row(.topic($0)) }
                    ForEach(OutcomeType.allCases, id: \.self) { type in group("\(Text(type.title))", "function", type.families.map { .guide(.model($0)) }) }
                    group("\(Text(SeriesKind.groupTitle))", "clock", [.topic(.series)] + SeriesKind.allCases.map(HelpDestination.series))
                    group("Random effects", "square.stack.3d.up", Guide.effects.map(HelpDestination.guide))
                    group("Before and after", "arrow.left.arrow.right.square", [.topic(.beforeAfter), .guide(.beforeAfter)])
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 250, max: 320)
        } detail: {
            if isSearching {
                HelpResults(matches: HelpEntry.matches(query), query: query) { state.show($0) }
            } else {
                HelpScroll {
                    switch state.page {
                    case .topic(let topic):
                        Text(topic.title).font(.largeTitle.bold())
                        HelpPage(topic: topic) { state.show($0) }
                    case .guide(let guide): GuidePage(guide: guide)
                    case .test(let test): TestGuidePage(test: test) { state.show(.test($0)) }
                    case .plot(let kind): PlotGuidePage(kind: kind)
                    case .series(let kind): SeriesGuidePage(kind: kind)
                    }
                }
                .id(state.page)
            }
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Search Help")
        .onChange(of: state.requests) { query = "" }
    }

    /// The pages of one group, open while one of them is shown.
    private func group(_ title: LocalizedStringKey, _ symbol: String, _ pages: [HelpDestination]) -> some View {
        DisclosureGroup(isExpanded: Binding { opened.contains(pages) || pages.contains(state.page) } set: { if $0 { opened.insert(pages) } else { opened.remove(pages) } }) {
            ForEach(pages, id: \.self) { row($0) }
        } label: { Label(title, systemImage: symbol) }
    }

    private func row(_ page: HelpDestination) -> some View {
        Label { Text(page.title) } icon: { Image(systemName: page.symbol) }.tag(page)
    }
}

private struct HelpScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) { content }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
    }
}

private struct HelpResults: View {
    let matches: [HelpEntry.Match]
    let query: String
    let show: (HelpDestination) -> Void

    var body: some View {
        if matches.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            HelpScroll {
                Text(matches.count == 1 ? "1 result" : "\(matches.count) results").font(.largeTitle.bold())
                ForEach(matches) { match in
                    VStack(alignment: .leading, spacing: 6) {
                        HelpSection(entry: match.entry)
                        Button { show(match.page) } label: {
                            Label { Text(match.page.title) } icon: { Image(systemName: match.page.symbol) }
                        }
                        .buttonStyle(.link)
                        .font(.callout)
                    }
                }
            }
        }
    }
}

/// One Help command per topic. They open the same window.
struct HelpCommands: View {
    @Binding var state: HelpState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Open Analysis Studio Help") { show(.start) }.keyboardShortcut("?")
        Divider()
        ForEach(HelpTopic.allCases.filter { $0 != .start }) { item in
            Button { show(item) } label: { Text(item.title) }
        }
    }

    private func show(_ topic: HelpTopic) {
        state.show(topic)
        openWindow(id: HelpWindow.id)
    }
}

private struct HelpPage: View {
    let topic: HelpTopic
    let open: (HelpDestination) -> Void

    var body: some View {
        ForEach(topic.entries.indices, id: \.self) { HelpSection(entry: topic.entries[$0]) }
        if topic == .models { ModelAdvice() }
        if topic == .beforeAfter { TryExampleBox(example: .study) }
        if topic == .plots { PlotAdvice { open(.plot($0)) } }
    }
}

struct HelpSection: View {
    let entry: HelpEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.title).font(.headline)
            Text(entry.text).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ModelAdvice: View {
    var body: some View {
        ForEach(OutcomeType.allCases, id: \.self) { type in
            VStack(alignment: .leading, spacing: 8) {
                OutcomeTypeLabel(type: type).font(.headline)
                ForEach(type.families, id: \.self) { family in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(family.title).fontWeight(.medium)
                        Text(family.advice).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(SeriesKind.color).frame(width: 9, height: 9).accessibilityHidden(true)
                Text(SeriesKind.groupTitle)
            }
            .font(.headline)
            ForEach(SeriesKind.allCases) { kind in
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title).fontWeight(.medium)
                    Text(kind.use).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
