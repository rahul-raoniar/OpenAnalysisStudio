import OASData
import OASModels
import SwiftUI

// Random intercepts and slopes of the multinomial models, where each outcome category but the base has its own.

/// Which intercepts and effects differ between groups, for each outcome category, and whether they are correlated.
struct CategoryEffectChooser: View {
    @Binding var draft: ModelDraft
    let variables: [Variable]

    var body: some View {
        let categories = draft.comparedCategories(variables), base = draft.baseOutcome(variables) ?? ""
        let chosen = draft.randomCategoryEffects(variables), most = ModelSpecification.mostRandomEffects, count = draft.randomEffectCount(variables)
        VStack(alignment: .leading, spacing: 10) {
            Text("What differs between groups, for each outcome category compared with \(base)")
            if categories.isEmpty {
                note("Choose an outcome to see its categories here.")
            } else {
                row(nil, name: String(localized: "Intercept"), categories, chosen)
                ForEach(variables.filter { draft.predictors.contains($0.id) }) { row($0, name: $0.column.name, categories, chosen) }
            }
            if draft.predictors.isEmpty { note("Choose explanatory variables to see them here.") }
            note("Up to \(most) random effects for each group: \(count) chosen. A categorical variable uses one for each category except the reference. Each further one multiplies the calculation time.")
            if count >= most || categories.count > most {
                note("To have more, choose **Random parameters** above, with the group as the panel variable. That allows up to \(ModelSpecification.mostRandomParameters).")
            }
        }
        ForEach(categories.filter { c in chosen.contains { $0.category == c && $0.variable != nil } && !chosen.contains(.init(variable: nil, category: c)) }, id: \.self) { category in
            Label("Without a random intercept for \(category), all groups are assumed to be equal where its variables with random effects are 0. That is seldom true.",
                  systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.note)
        }
        Picker("Random effects of a group are", selection: Binding(get: { count > 1 && draft.correlatesRandomEffects }, set: { draft.correlatesRandomEffects = $0 })) {
            Text("Correlated").tag(true)
            Text("Independent").tag(false)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .disabled(count < 2)
        note(count < 2 ? "Correlation needs at least two random effects."
             : draft.correlatesRandomEffects ? "Groups in which one category is more common may also have more, or fewer, of another. This is the usual choice."
             : "Simpler, but the results then depend on the base category, and on where each variable has its zero.")
        if !chosen.isEmpty, !CategoryCoefficient.areFreeOfBase(chosen, categories: categories, areCorrelated: draft.correlatesRandomEffects) {
            Label("With these choices, the results depend on \(base) being the base. The same random effects in every category, correlated with each other, give the same model with any base.",
                  systemImage: "info.circle").foregroundStyle(.secondary).font(.note)
            if let changed = proposal(chosen, categories) {
                Button("Use the Same Random Effects in Every Category, Correlated") { draft = changed }
            }
        }
    }

    private func row(_ variable: Variable?, name: String, _ categories: [String], _ chosen: Set<CategoryCoefficient>) -> some View {
        let needed = variable.map(ModelDraft.randomEffects) ?? 1, count = draft.randomEffectCount(variables)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(name).fontWeight(.medium)
                if needed > 1 { note("each uses \(needed)") }
                if let variable, let group = draft.group, chosen.contains(where: { $0.variable == variable.id }) {
                    VariationWarning(variable: variable, group: variables[group])
                }
            }
            FlowRow(spacing: 14) {
                ForEach(categories, id: \.self) { category in
                    let key = CategoryCoefficient(variable: variable?.id, category: category), isOn = chosen.contains(key)
                    Toggle(category, isOn: Binding(get: { isOn }, set: { _ in draft.setRandomEffects(chosen.symmetricDifference([key])) }))
                        .toggleStyle(.checkbox)
                        .disabled(!isOn && count + needed > ModelSpecification.mostRandomEffects)
                        .accessibilityLabel(Text(verbatim: "\(name), \(category)"))
                }
            }
        }
    }

    /// The same random effects in a model that does not depend on the base, if the limit allows it.
    private func proposal(_ chosen: Set<CategoryCoefficient>, _ categories: [String]) -> ModelDraft? {
        var new = draft
        new.setRandomEffects(Set(chosen.flatMap { key in categories.map { CategoryCoefficient(variable: key.variable, category: $0) } }))
        new.correlatesRandomEffects = true
        return new.randomEffectCount(variables) <= ModelSpecification.mostRandomEffects ? new : nil
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text).font(.note).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
}

/// How the intercepts and effects of each outcome category spread over the groups.
struct CategoryEffectTable: View {
    let fit: FittedModel

    var body: some View {
        Card(title: "What differs between groups") {
            NumberTable(
                headers: ["Average", "Std. deviation", "95% of groups from", "to", "Above 0", "Intraclass corr."],
                rows: fit.categoryEffects.map { e in
                    .init(id: e.id, name: e.name, values: [
                        Format.number(e.mean), Format.number(e.deviation), Format.number(e.mean - 1.96 * e.deviation), Format.number(e.mean + 1.96 * e.deviation),
                        Format.percent(e.sharePositive), e.intraclass.map { Format.number($0.value) } ?? "–",
                    ])
                })
            Text("Each line belongs to one outcome category compared with \(fit.design.categories[0]). The model assumes a normal distribution over the groups. The range covers the groups' own values, and is not a confidence interval. “Above 0” is the share of groups whose value is positive.")
                .font(.note).foregroundStyle(.secondary)
            if fit.categoryEffects.contains(where: { $0.intraclass != nil }) {
                Text("The intraclass correlation is the share of the unexplained variance between that category and \(fit.design.categories[0]) that lies between groups. It is shown for categories without a random slope.")
                    .font(.note).foregroundStyle(.secondary)
            }
            Text("Rows and groups with each outcome").font(.headline).padding(.top, 8)
            NumberTable(name: "Category", headers: ["Rows", "Groups"], rows: fit.design.categoryCounts.enumerated().map { i, c in
                .init(id: i, name: c.category, values: [c.rows.formatted(), c.units.formatted()])
            })
            Text("A category that few groups have says little about how the groups differ.").font(.note).foregroundStyle(.secondary)
        }
    }
}

/// Warnings about the random effects of a multinomial model.
struct CategoryEffectNotes: View {
    let fit: FittedModel

    var body: some View {
        let categories = Array(fit.design.categories.dropFirst()), chosen = fit.specification.randomCategoryEffects
        if !fit.categoryEffects.isEmpty {
            ForEach(categories.filter { c in chosen.contains { $0.category == c && $0.variable != nil } && !chosen.contains(.init(variable: nil, category: c)) }, id: \.self) { category in
                warning("Without a random intercept for \(category), all groups are assumed to be equal where its variables with random effects are 0.")
            }
            ForEach(fit.categoryEffects.filter { $0.size < 0.01 }) { effect in
                warning("\(effect.name) hardly differs between groups. A simpler model without this random effect would do.")
            }
            if !CategoryCoefficient.areFreeOfBase(chosen, categories: categories, areCorrelated: fit.specification.correlatesRandomEffects) {
                Label("These random effects make the results depend on \(fit.design.categories[0]) being the base category.", systemImage: "info.circle").foregroundStyle(.secondary)
            }
        }
    }

    private func warning(_ text: LocalizedStringKey) -> some View {
        Label(text, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
    }
}
