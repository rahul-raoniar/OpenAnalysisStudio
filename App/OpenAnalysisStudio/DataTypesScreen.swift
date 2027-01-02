import Charts
import OASData
import SwiftUI

struct DataTypesScreen: View {
    let model: AppModel

    var body: some View {
        if let file = model.file {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Check how each variable was read. Change any type that is wrong.")
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300, maximum: 460), spacing: 14, alignment: .top)],
                              alignment: .leading, spacing: 14) {
                        ForEach(file.variables) { variable in
                            VariableCard(variable: variable) { model.setKind($0, of: variable.id) }
                        }
                    }
                }
                .padding(24)
            }
            .navigationTitle("Data Types")
        } else {
            NoData(model: model).navigationTitle("Data Types")
        }
    }
}

/// Shown on every screen that needs data until a file is loaded.
struct NoData: View {
    let model: AppModel

    var body: some View {
        ContentUnavailableView {
            Label("No data yet", systemImage: "tablecells")
        } description: {
            Text("Load an Excel or CSV file first.")
        } actions: {
            Button("Go to Data") { model.step = .data }
        }
    }
}

struct VariableCard: View {
    let variable: Variable
    let setKind: @MainActor (ColumnKind) -> Void

    private var column: DataColumn { variable.column }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: column.kind.symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(column.kind.color)
                    .frame(width: 28, height: 28)
                    .background(column.kind.color.opacity(0.15), in: .rect(cornerRadius: 8))
                    .accessibilityHidden(true)
                Text(column.name).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                    .help(column.name)
                Spacer(minLength: 4)
                KindPicker(kind: column.kind, allowed: column.allowedKinds, name: column.name, setKind: setKind)
            }
            if variable.bars.count > 1 {
                Distribution(bars: variable.bars, color: column.kind.color)
            }
            HStack {
                Text(variable.summary).lineLimit(1)
                Spacer()
                if column.missingCount > 0 { Text("\(column.missingCount.formatted()) missing").foregroundStyle(.orange) }
            }
            .font(.note)
            .foregroundStyle(.secondary)
            ForEach(column.hints, id: \.self) { hint in
                Label(hint.message, systemImage: hint.symbol)
                    .font(.note)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if column.kind != column.detectedKind {
                Button("Changed by you. Reset to \(Text(column.detectedKind.title))") { setKind(column.detectedKind) }
                    .buttonStyle(.link)
                    .font(.note)
            }
        }
        .padding(12)
        .background(.background, in: .rect(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.separator.opacity(0.5)) }
    }
}

struct KindPicker: View {
    let kind: ColumnKind
    let allowed: [ColumnKind]
    let name: String
    let setKind: @MainActor (ColumnKind) -> Void

    var body: some View {
        Picker("Type of \(name)", selection: Binding(get: { kind }, set: setKind)) {
            ForEach(allowed, id: \.self) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .controlSize(.small)
        .fixedSize()
        .disabled(allowed.count < 2)
    }
}

struct Distribution: View {
    let bars: [Variable.Bar]
    let color: Color

    var body: some View {
        Chart(bars) { bar in
            BarMark(x: .value("Value", String(bar.id)), y: .value("Rows", bar.count), width: .ratio(0.82))
                .foregroundStyle(color.gradient)
                .cornerRadius(2)
                .accessibilityLabel(bar.label.isEmpty ? "Bin \(bar.id + 1)" : bar.label)
                .accessibilityValue("\(bar.count.formatted()) rows")
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 34)
    }
}
