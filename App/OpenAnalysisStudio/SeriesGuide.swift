import OASData
import OASModels
import SwiftUI

struct SeriesGuidePage: View {
    let kind: SeriesKind
    private let sheet: ExampleSheet
    @State private var isShowingSheet = false

    init(kind: SeriesKind) { (self.kind, sheet) = (kind, kind.sheet) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(kind.title).font(.largeTitle.bold())
            Text(SeriesKind.groupTitle).foregroundStyle(.secondary)
        }
        TryExampleBox(example: .series(kind))
        section("When to use it", kind.use)
        section("How it works", kind.explanation)
        ForEach(kind.forms.indices, id: \.self) { HelpSection(entry: kind.forms[$0]) }
        section("How to read the result", kind.reading)
        VStack(alignment: .leading, spacing: 10) {
            Text("Example data sheet").font(.headline)
            Text(sheet.story)
            ExampleWarning()
            Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }.buttonStyle(.plain).help("Click to see the whole sheet").accessibilityLabel("View the whole example sheet")
            HStack {
                Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }
                ExampleSaveMenu(sheet: sheet)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 6) {
                ForEach(sheet.columns, id: \.name) { c in GridRow { Text(c.name).fontWeight(.medium); Text(c.meaning).fixedSize(horizontal: false, vertical: true) } }
            }
        }
        .sheet(isPresented: $isShowingSheet) { ExampleWindow(sheet: sheet, data: (try? sheet.data) ?? []) }
    }

    private func section(_ title: LocalizedStringKey, _ text: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(text).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
    }
}
