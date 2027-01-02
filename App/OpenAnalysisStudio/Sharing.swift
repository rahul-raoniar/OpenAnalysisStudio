import AppKit
import OASData
import SwiftUI
import UniformTypeIdentifiers

/// The tables inside a card, which its Copy button puts on the pasteboard.
struct CopyableTables: PreferenceKey {
    static let defaultValue: [TableText] = []
    static func reduce(value: inout [TableText], nextValue: () -> [TableText]) { value += nextValue() }
}

struct CopyTableButton: View {
    let tables: [TableText]
    @State private var copies = 0
    @State private var isDone = false

    var body: some View {
        Button {
            let board = NSPasteboard.general
            board.clearContents()
            board.setString(tables.map(\.html).joined(separator: "<br>"), forType: .html)
            board.setString(tables.map(\.tabbed).joined(separator: "\n\n"), forType: .string)
            isDone = true
            copies += 1
        } label: {
            Label(isDone ? "Copied" : "Copy Table", systemImage: isDone ? "checkmark" : "doc.on.doc")
        }
        .buttonStyle(.borderless)
        .help("Copy this table to paste into Word, Excel or another program")
        .task(id: copies) {
            guard isDone else { return }
            try? await Task.sleep(for: .seconds(1.5))
            isDone = false
        }
    }
}

/// A card with one plot, which can be saved or copied.
struct PlotCard<Plot: View, Above: View, Below: View>: View {
    let title: LocalizedStringKey
    /// Suggested when the plot is saved.
    let fileName: String
    let plot: Plot
    var symbol: String?
    var tint: Color?
    @ViewBuilder var above: Above
    @ViewBuilder var below: Below
    @State private var labels = PlotLabels()
    @State private var isSaving = false
    @Environment(\.isExampleData) private var isExample

    var body: some View {
        Card(title: title, symbol: symbol, tint: tint, headingMargin: 110) {
            above
            plot
            below
        }
        .onPreferenceChange(PlotLabels.self) { labels = $0 }
        .overlay(alignment: .topTrailing) {
            Button("Save Plot…", systemImage: "square.and.arrow.down") { isSaving = true }
                .buttonStyle(.borderless)
                .help("Choose the size, resolution and axis labels, and save or copy this plot")
                .padding(16)
        }
        // Captured, because a value that only the sheet reads does not update it: the axis labels would be missing.
        .sheet(isPresented: $isSaving) { [labels] in PlotSaveSheet(plot: plot, fileName: isExample ? Example.fileName(fileName) : fileName, labels: labels, isExample: isExample) }
    }
}

extension PlotCard where Above == EmptyView {
    init(title: LocalizedStringKey, fileName: String, plot: Plot, symbol: String? = nil, tint: Color? = nil, @ViewBuilder below: () -> Below) {
        self.init(title: title, fileName: fileName, plot: plot, symbol: symbol, tint: tint, above: { EmptyView() }, below: below)
    }
}

@MainActor
enum SavePanel {
    static func choose(name: String, type: UTType, message: String? = nil) -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = name.replacing(/[\/:]/, with: "-")
        if let message { panel.message = message }
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func save(_ data: Data?, name: String, type: UTType) {
        guard let url = choose(name: name, type: type) else { return }
        do {
            guard let data else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}

/// Saves a model to open again, or every table of it with all digits.
struct ExportMenu: View {
    let name: String
    let isExample: Bool
    let tables: () -> [ExportTable]
    let document: () -> ReportDocument
    let saveModel: () -> Void

    var body: some View {
        Menu("Save", systemImage: "square.and.arrow.down") {
            Button("Save Model to Open Later…", action: saveModel)
            Divider()
            ReportButtons(name: name, isExample: isExample, document: document, tables: tables)
        }
        .help("Save this model to open it again later, or its results for Word, PDF, Excel or other programs")
    }
}
