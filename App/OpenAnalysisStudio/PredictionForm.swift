import OASCore
import OASModels
import SwiftUI

struct PredictionForm: View {
    let fit: FittedModel
    /// Changes by the user; anything else stays at its starting value.
    @State private var changes: [Int: FittedModel.Value] = [:]
    /// Calculated off the main thread, because an average over many draws can take a moment.
    @State private var outcome: Result<Prediction, any Error>?

    var body: some View {
        let inputs = fit.design.terms.map { Input($0, fit.design.x) }
            + (fit.design.second.map { second in
                second.terms.filter { term in !fit.design.terms.contains { $0.id == term.id } }.map { Input($0, second.x) }
            } ?? [])
        let exposure = fit.design.exposureName.flatMap { name in fit.specification.exposure.map { (id: $0, name: name) } }
        let values = Dictionary(uniqueKeysWithValues: inputs.map { ($0.id, changes[$0.id] ?? $0.start) }
            + (exposure.map { [($0.id, changes[$0.id] ?? .number(1))] } ?? []))
        HStack(alignment: .top, spacing: 18) {
            Card(title: "Values") {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                    ForEach(inputs) { input in
                        GridRow {
                            Text(input.term.name)
                            ValueField(input: input, value: Binding(
                                get: { values[input.id]! }, set: { changes[input.id] = $0 }))
                        }
                    }
                    if let exposure {
                        GridRow {
                            Text(exposure.name)
                            NumberField(name: exposure.name, value: Binding(
                                get: { if case .number(let x) = values[exposure.id]! { x } else { 1 } },
                                set: { changes[exposure.id] = .number($0) }))
                        }
                    }
                }
                Text("Numeric variables start at their mean and categories at their reference.")
                    .font(.note).foregroundStyle(.secondary)
            }
            Card(title: "Prediction") {
                switch outcome {
                case .success(let prediction):
                    PredictionSummary(prediction: prediction, family: fit.family, effects: fit.specification.effects)
                case .failure(ModelError.noExpectedCount(let name)):
                    Text(ModelError.noExpectedCount(name).localizedDescription).foregroundStyle(.secondary)
                case .failure:
                    Text("Enter a number for every variable.").foregroundStyle(.secondary)
                case nil:
                    ProgressView().controlSize(.small)
                }
                let outside = inputs.filter { $0.isOutside(values[$0.id]!) }.map(\.term.name)
                if !outside.isEmpty {
                    Label("Outside the range of your data: \(outside.formatted(.list(type: .and))). Treat this prediction with care.",
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.primary, .orange)
                        .font(.note)
                }
            }
        }
        .task(id: values) {
            let fit = fit
            outcome = await Task.detached { Result { try fit.predict(values) } }.value
        }
    }

    typealias Input = PredictionInput
}

struct ValueField: View {
    let input: PredictionForm.Input
    @Binding var value: FittedModel.Value

    var body: some View {
        switch value {
        case .number(let x):
            NumberField(name: input.term.name, value: Binding(get: { x }, set: { value = .number($0) }))
        case .level(let level):
            Picker(input.term.name, selection: Binding(get: { level }, set: { value = .level($0) })) {
                ForEach([input.term.reference!] + input.term.levels, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }
}

struct NumberField: View {
    let name: String
    @Binding var value: Double

    var body: some View {
        TextField(name, value: $value, format: .number.grouping(.never).precision(.significantDigits(1...10)))
            .textFieldStyle(.roundedBorder)
            .frame(width: 130)
    }
}

extension PredictionSummary: View {
    var body: some View {
        let format = family.isBinary ? Format.percent : Format.number
        VStack(alignment: .leading, spacing: 8) {
            if prediction.categories.isEmpty {
                Text(format(prediction.value))
                    .font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText())
                if let meaning { Text(meaning).foregroundStyle(.secondary) }
                Text("95% confidence interval: \(format(prediction.lower)) to \(format(prediction.upper))")
            } else {
                if isAveraged { Text("Average over all groups, as for a row from a new group").foregroundStyle(.secondary) }
                if effects == .randomParameters { Text("Average over the random parameters").foregroundStyle(.secondary) }
                ForEach(prediction.categories) { c in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(c.category)
                            Spacer()
                            Text(Format.percent(c.value)).fontWeight(.semibold).monospacedDigit()
                        }
                        ProgressView(value: min(1, max(0, c.value)))
                        Text("95% confidence interval: \(Format.percent(max(0, c.lower))) to \(Format.percent(min(1, c.upper)))")
                            .font(.note).foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 4)
                }
            }
            if let one = prediction.observation {
                Text("95% range for a single new observation: \(format(one.lowerBound)) to \(format(one.upperBound))")
                    .foregroundStyle(.secondary)
            }
        }
        .textSelection(.enabled)
    }
}
