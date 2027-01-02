import OASData
import OASModels
import SwiftUI

/// Every kind of plot with what it shows, in the order of the Visualize screen.
struct PlotAdvice: View {
    let open: (PlotKind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("The kinds of plot").font(.headline)
            Grid(alignment: .topLeading, horizontalSpacing: 14, verticalSpacing: 9) {
                ForEach(PlotKind.allCases) { kind in
                    GridRow {
                        Button { open(kind) } label: { Label { Text(kind.title) } icon: { Image(systemName: kind.symbol) }.fontWeight(.medium) }.buttonStyle(.link).fixedSize()
                        Text(kind.use).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}

/// The guide of one test: when to use it, how to lay out the data, each step and input, and how to read the result.
struct TestGuidePage: View {
    let test: HypothesisTest
    let open: (HypothesisTest) -> Void
    private let sheet: ExampleSheet
    private let data: [DataColumn]
    private let report: TestReport?
    @State private var isShowingSheet = false

    init(test: HypothesisTest, open: @escaping (HypothesisTest) -> Void) {
        (self.test, self.open) = (test, open)
        sheet = ExampleSheet(test: test)
        data = (try? sheet.data) ?? []
        let choice = data.isEmpty ? nil : test.exampleChoice(data)
        let columns = data
        report = choice.flatMap { c in (try? c.run(columns)).map { TestReport(choice: c, result: $0, variables: c.usedColumns.map { columns[$0].name }) } }
    }

    var body: some View {
        let info = test.info
        VStack(alignment: .leading, spacing: 8) {
            Text(info.title).font(.largeTitle.bold())
            HStack(spacing: 10) {
                KindBadge(test: test)
                Text("\(Text(test.family.title)): \(Text(test.topic.title))").foregroundStyle(.secondary)
            }
        }
        TryExampleBox(example: .test(test))
        section("When to use it") {
            paragraph(info.use)
            if !test.counterparts.isEmpty {
                HStack(spacing: 10) {
                    Text(test.isParametric == true ? "Nonparametric alternative:" : "Parametric alternative:").foregroundStyle(.secondary)
                    ForEach(test.counterparts) { other in Button { open(other) } label: { Text(other.info.title) }.buttonStyle(.link) }
                }
            }
        }
        section("Null hypothesis") { paragraph(info.null) }
        section("What it assumes") { paragraph(info.assumes) }
        section("Example data sheet") {
            paragraph(test.layout)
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
            let steps = test.steps
            Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 10) {
                ForEach(steps.indices, id: \.self) { i in
                    GridRow { Text("\(i + 1).").monospacedDigit().fontWeight(.semibold).foregroundStyle(.tint); paragraph(steps[i]) }
                }
            }
        }
        section("What each input does") {
            let inputs = test.guideInputs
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
        section("How to read the result") {
            paragraph("**In plain words** gives the answer in one sentence. A p-value below 0.05 speaks against the null hypothesis. A larger one does not prove that it is true.")
            if let report {
                VStack(alignment: .leading, spacing: 6) {
                    Text("With the example sheet:").foregroundStyle(.secondary)
                    Text(verbatim: report.conclusion).fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: report.citation).monospacedDigit().foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 8))
            }
            if let method = report?.result.method { paragraph("The table **\(String(localized: method.title))** compares the groups two by two. Its p-values are already corrected for making many comparisons.") }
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
