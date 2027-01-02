import OASData
import OASModels
import SwiftUI
import UniformTypeIdentifiers

// The step-by-step guides in Help: one for each model, and one for each kind of random effects.

struct GuidePage: View {
    let guide: Guide
    private let sheet: ExampleSheet
    private let data: [DataColumn]
    @State private var isShowingSheet = false

    init(guide: Guide) {
        self.guide = guide
        sheet = guide.sheet
        data = (try? sheet.data) ?? []
    }

    var body: some View {
        Text(guide.title).font(.largeTitle.bold())
        section("What it is for") { paragraph(guide.purpose) }
        TryExampleBox(example: .model(guide))
        section("How to lay out your data") {
            paragraph(guide.layout)
            paragraph("The first row holds the names of the variables. Your own names can be anything. Leave a cell empty if its value is missing.")
        }
        section("Example data sheet") {
            Text(sheet.story)
            ExampleWarning()
            Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }
                .buttonStyle(.plain)
                .help("Click to see the whole sheet")
                .accessibilityLabel("View the whole example sheet")
            HStack {
                Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }
                ExampleSaveMenu(sheet: sheet)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 6) {
                ForEach(sheet.columns, id: \.name) { column in
                    GridRow {
                        Text(column.name).fontWeight(.medium)
                        Text(column.meaning).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        section("Step by step") {
            let steps = guide.steps(sheet, data)
            Grid(alignment: .topLeading, horizontalSpacing: 10, verticalSpacing: 10) {
                ForEach(steps.indices, id: \.self) { i in
                    GridRow {
                        Text("\(i + 1).").monospacedDigit().fontWeight(.semibold).foregroundStyle(.tint)
                        paragraph(steps[i])
                    }
                }
            }
        }
        section("What you should see") { paragraph(guide.expected) }
        section("What each input does") {
            Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 10) {
                ForEach(guide.inputs(sheet.family)) { input in
                    GridRow {
                        Text(input.name).fontWeight(.medium).frame(width: 150, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                        NeedLabel(need: input.need)
                        paragraph(input.use)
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

private struct NeedLabel: View {
    let need: GuideInput.Need

    var body: some View {
        let (text, color): (LocalizedStringKey, Color) = switch need {
        case .required: ("Required", .orange)
        case .optional: ("Optional", .green)
        case .ifNeeded: ("If shown", .secondary)
        }
        Text(text).font(.subheadline.weight(.medium)).foregroundStyle(color).fixedSize()
    }
}

struct ExampleWarning: View {
    var body: some View {
        Label("Example only. These data are made up to show how to lay out a file. Do not use them, or any result from them, for research or decisions. Use your own data.",
              systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.orange.opacity(0.1), in: .rect(cornerRadius: 8))
    }
}

/// The top of the sheet, as it looks in Excel.
struct ExamplePreview: View {
    let sheet: ExampleSheet

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow { ForEach(sheet.columns, id: \.name) { cell(Text($0.name).fontWeight(.semibold)).background(.quaternary) } }
            ForEach(0..<min(6, sheet.rows.count), id: \.self) { i in
                GridRow { ForEach(sheet.columns.indices, id: \.self) { cell(Text(sheet.rows[i][$0].shown)) } }
            }
        }
        .font(sheet.columns.count > 7 ? .caption : .callout).monospacedDigit()
        .border(.separator)
        .contentShape(.rect)
    }

    private func cell(_ text: Text) -> some View {
        text.lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, sheet.columns.count > 7 ? 4 : 8).padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .border(.separator.opacity(0.5), width: 0.5)
    }
}

struct ExampleWindow: View {
    let sheet: ExampleSheet
    let data: [DataColumn]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Example data sheet").font(.title2.bold())
            Text(sheet.story)
            ExampleWarning()
            DataGrid(rows: sheet.rows.indices.map(DataRow.init), variables: data.map(Variable.init))
            HStack {
                ExampleSaveMenu(sheet: sheet)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 720, height: 560)
    }
}

struct ExampleSaveMenu: View {
    let sheet: ExampleSheet

    var body: some View {
        Menu("Save Example", systemImage: "square.and.arrow.down") {
            if !sheet.hasDates { Button("As Excel…") { SavePanel.save(TableExport.excel([sheet.table]), name: name, type: .xlsx) } }
            Button("As CSV…") { SavePanel.save(TableExport.csv([sheet.table], hasTitles: false), name: name, type: .commaSeparatedText) }
        }
        .fixedSize()
    }

    /// The warning goes with the file in its name, so that the sheet itself stays a clean template.
    private var name: String { Example.fileName(sheet.fileName) }
}
