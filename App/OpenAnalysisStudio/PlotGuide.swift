import OASData
import OASModels
import SwiftUI

/// The guide of one kind of plot.
struct PlotGuidePage: View {
    let kind: PlotKind
    private let sheet = ExampleSheet.homes()
    private let data: [DataColumn]
    @State private var isShowingSheet = false

    init(kind: PlotKind) {
        self.kind = kind
        data = (try? sheet.data) ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(kind.title).font(.largeTitle.bold())
            Text(kind.purpose.title).foregroundStyle(.secondary)
        }
        section("What it shows") { paragraph(kind.use) }
        TryExampleBox(example: .plot(kind))
        section("Example data sheet") {
            Text(sheet.story)
            ExampleWarning()
            Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }.buttonStyle(.plain).help("Click to see the whole sheet").accessibilityLabel("View the whole example sheet")
            HStack {
                Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }
                ExampleSaveMenu(sheet: sheet)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 6) {
                ForEach(sheet.columns, id: \.name) { column in
                    GridRow { Text(column.name).fontWeight(.medium); Text(column.meaning).fixedSize(horizontal: false, vertical: true) }
                }
            }
        }
        section("Step by step") {
            let steps = kind.steps
            Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 10) {
                ForEach(steps.indices, id: \.self) { i in
                    GridRow { Text("\(i + 1).").monospacedDigit().fontWeight(.semibold).foregroundStyle(.tint); paragraph(steps[i]) }
                }
            }
        }
        section("What you should see") { paragraph(kind.expected) }
        section("What each input does") {
            let inputs = kind.guideInputs
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 10) {
                ForEach(inputs.indices, id: \.self) { i in
                    GridRow {
                        Text(inputs[i].name).fontWeight(.medium).frame(width: 150, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        Text(inputs[i].isRequired ? "Required" : "Optional").font(.subheadline.weight(.medium)).foregroundStyle(inputs[i].isRequired ? .orange : .green).fixedSize()
                        paragraph(inputs[i].use)
                    }
                }
            }
        }
        .sheet(isPresented: $isShowingSheet) { ExampleWindow(sheet: sheet, data: data) }
    }

    private func section(_ title: LocalizedStringKey, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
            content()
        }
    }
    private func paragraph(_ text: LocalizedStringResource) -> some View {
        Text(text).lineSpacing(3).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}
