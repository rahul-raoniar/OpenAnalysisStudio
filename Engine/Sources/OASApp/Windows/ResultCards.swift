#if os(Windows)
import Foundation
import OASCore
import OASData
import OASModels

// The cards of the Results screen, in the order of the Mac app's ResultsScreen.swift.

private func list(_ names: [String]) -> String { names.formatted(.list(type: .and)) }
private typealias P = PartView

struct ResultCards {
    let fit: FittedModel
    private var tests: TestTable { TestTable(fit: fit) }

    // MARK: Header

    /// What was fitted, and what to keep in mind about it.
    var header: [PartView] {
        var parts: [PartView] = [fit.family.isBinary ? fit.specification.event.map { P.large("Probability that \(fit.outcomeName) = \($0)") } ?? P.large("Outcome: \(fit.outcomeName)") : P.large("Outcome: \(fit.outcomeName)")]
        parts += randomEffects + randomParameters
        if let exposure = fit.design.exposureName { parts.append(.info("Counts per unit of \(exposure).")) }
        if let events = fit.design.events { parts.append(.info("\(events.count { $0 == 1 }) durations ended and \(events.count { $0 == 0 }) were censored.")) }
        if fit.design.droppedRows > 0 { parts.append(.info("\(fit.design.droppedRows.formatted()) rows with missing values were left out.")) }
        return parts + fit.design.notes.map { P.info("\($0)") }
    }

    /// How the rows are grouped, with warnings when there are few groups.
    var randomEffects: [PartView] {
        let words = RandomEffectsNote(fit: fit), design = fit.design, specification = fit.specification
        guard specification.effects == .mixed || !fit.randomSlopes.isEmpty, let name = design.groupVariable else { return [] }
        let sizes = design.groupSizes, least = sizes.min() ?? 0, most = sizes.max() ?? 0
        var parts: [PartView] = [least == most ? .info("\(words.effects) for each of the \(sizes.count.formatted()) groups of \(name), which have \(most) rows each.")
                                 : .info("\(words.effects) for each of the \(sizes.count.formatted()) groups of \(name), which have \(least) to \(most) rows.")]
        for term in design.terms + (design.second?.terms ?? []).filter({ term in !design.terms.contains { $0.id == term.id } }) {
            guard let varying = design.groupsWithVariation[term.id], varying < 20 else { continue }
            parts.append(varying == 0 ? .warning("\(term.name) never varies within a group, so its random slope is poorly identified: it rests only on the assumed normal distribution.")
                         : .warning("\(term.name) varies within only \(varying) groups, so its random slope is uncertain."))
        }
        if !fit.randomSlopes.isEmpty || !fit.zeroRandomSlopes.isEmpty || !fit.categoryEffects.isEmpty, most <= words.randomCount {
            parts.append(.warning("No group has more rows than random effects, so the random effects are hard to tell apart."))
        }
        if !fit.randomSlopes.isEmpty && !specification.hasRandomIntercept || !fit.zeroRandomSlopes.isEmpty && !specification.hasRandomZeroIntercept {
            parts.append(.warning("Without a random intercept, all groups are assumed to be equal where the variables with random slopes are 0."))
        }
        parts += fit.randomSlopes.filter { $0.size < 0.01 }.map { .warning("The effect of \($0.name) hardly differs between groups. A simpler model without its random slope would do.") }
        parts += fit.zeroRandomSlopes.filter { $0.size < 0.01 }.map { .warning("The effect of \($0.name) on the extra zeros hardly differs between groups. A simpler model without its random slope would do.") }
        // The simulation study in Docs/Maths.md, section 15.
        if !fit.zeroRandomSlopes.isEmpty, sizes.count < 50 { parts.append(.warning("Random slopes of the extra zeros need 50 or more groups to be reliable, because the data do not say which zeros are extra ones.")) }
        parts += categoryNotes
        if fit.warnings.contains(.severalMaxima) {
            parts.append(fit.family.isCMP ? .warning("The search found more than one solution, and this is the one that fits best. Compare the results with a simpler model.")
                         : .warning("The search found more than one solution, and this is the one that fits best. Data often say little about whether a zero is an extra zero or just a low count. Compare the results with a simpler model."))
        }
        // The simulation study in Validation covers 8 groups.
        if sizes.count < 20 { parts.append(.warning("With this few groups, the difference between them tends to be underestimated, and the standard errors of variables that are constant within a group are too small.")) }
        return parts
    }

    private var categoryNotes: [PartView] {
        guard !fit.categoryEffects.isEmpty else { return [] }
        let categories = Array(fit.design.categories.dropFirst()), chosen = fit.specification.randomCategoryEffects
        var parts: [PartView] = categories.filter { c in chosen.contains { $0.category == c && $0.variable != nil } && !chosen.contains(.init(variable: nil, category: c)) }
            .map { .warning("Without a random intercept for \($0), all groups are assumed to be equal where its variables with random effects are 0.") }
        parts += fit.categoryEffects.filter { $0.size < 0.01 }.map { .warning("\($0.name) hardly differs between groups. A simpler model without this random effect would do.") }
        if !CategoryCoefficient.areFreeOfBase(chosen, categories: categories, areCorrelated: fit.specification.correlatesRandomEffects) {
            parts.append(.info("These random effects make the results depend on \(fit.design.categories[0]) being the base category."))
        }
        return parts
    }

    private var randomParameters: [PartView] {
        guard fit.specification.effects == .randomParameters else { return [] }
        let names = list(fit.randomCoefficients.map(\.name)), draws = fit.specification.draws.formatted(), unit = fit.design.panelVariable == nil ? "row" : "unit"
        var parts: [PartView] = [fit.design.panelVariable.map { .info("Random parameters for \(names), shared by the rows of each of the \(fit.design.unitCount.formatted()) values of \($0).") }
                                 ?? .info("Random parameters for \(names), different in every row.")]
        if fit.specification.correlatesRandomParameters, fit.correlationTest != nil {
            parts.append(.info("The random parameters are correlated with each other\(fit.randomCoefficients.allSatisfy(\.distribution.canBeCorrelated) ? "" : ", except the uniform and triangular ones")."))
        }
        parts.append(fit.specification.drawKind == .placed
                     ? .info("Simulated with \(draws) placed draws for each \(unit): scrambled Sobol numbers, most of them moved to where they fit its data.")
                     : .info("Simulated with \(draws) Halton draws for each \(unit), leaving out the first 100 of each sequence."))
        return parts + fit.warnings.map { .warning($0.text(fit)) }
    }

    var statistics: PartView {
        .init(kind: .statistics, items: FitStatistics(fit: fit).items.map { .init(name: $0.id, value: $0.value, help: $0.help) })
    }

    // MARK: Coefficients

    private func full(_ e: Estimate) -> [String] {
        [Format.number(e.value), Format.number(e.standardError), Format.statistic(e.statistic), Format.p(e.pValue), Format.number(e.lower), Format.number(e.upper)]
    }

    var plainWords: CardView? {
        let words = PlainSummary(fit: fit), tested = words.tested, clear = words.clear, unclear = tested.filter { $0.pValue >= 0.05 }
        guard !tested.isEmpty else { return nil }
        var parts: [PartView] = clear.prefix(PlainSummary.most).map { .init(kind: $0.value > 0 ? .up : .down, text: words.sentence($0)) }
        if clear.count > PlainSummary.most { parts.append(.text("\(clear.count - PlainSummary.most) more are in the table below.")) }
        parts += words.interactions.map { .text("\($0)") }
        if !unclear.isEmpty { parts.append(.text("\(words.unclearText(unclear))")) }
        return CardView("In plain words", parts + [.note("\(words.note)")])
    }

    private var clusterNotes: [PartView] { fit.clusterLine.map { [.note("\($0)")] + fit.clusterWarningTexts.map { .warning("\($0)") } } ?? [] }

    var coefficients: [CardView] {
        let family = fit.family, ratio = family.ratioName, hasIntercepts = fit.specification.effects == .mixed
        // Counts and durations have the same ratio within a group and over all groups.
        let isOnlyWithin = hasIntercepts && (family.isBinary || family.isOrdered || family.isMultinomial)
        var cards: [CardView] = EstimateGroup.split(fit.shownCoefficients).map { group in
            let slopes = fit.randomSlopes.map(\.name) + fit.categoryEffects.filter { $0.category == group.category }.compactMap(\.variable)
            let random = fit.randomCoefficients.filter { c in group.estimates.contains { $0.id == (family.isOrdered ? c.id - 1 : c.id) } }
            let ratios: [LocalizedStringResource] = ratio.map { [!isOnlyWithin ? $0 : family.isMultinomial ? "Relative risk ratio within group" : "Odds ratio within group"] } ?? []
            var parts: [PartView?] = [
                .table(["Coefficient", "Std. error", fit.inferenceDF != nil ? "t" : "z", "p-value", "95% low", "95% high"] + ratios,
                       group.estimates.map { e in .init(e, full(e) + (ratio == nil ? [] : [e.isConstant ? "" : Format.ratio(exp(e.value))])) }),
                .note("Rows with p below 0.05 are in heavier type."),
            ] + clusterNotes
            if let note = fit.unitLevelNote { parts.append(.note("\(note)")) }
            if !fit.design.products.isEmpty {
                parts.append(.note("A row with × says how much the coefficient of one variable changes with the other. The coefficient of a variable in an interaction holds only where the other variable is 0 or at its reference category. For its effect over all rows, see the average marginal effects."))
                if ratio != nil { parts.append(.note("The ratio in a row with × is a ratio of two ratios.")) }
            }
            if let note = family.coefficientNote, family.isNoteForReading { parts.append(.note(note)) }
            var more: [PartView?] = []
            if !slopes.isEmpty { more.append(.note("The coefficient of \(list(slopes)) is the average over the groups; each group has its own.")) }
            if hasIntercepts {
                more.append(isOnlyWithin
                    ? slopes.isEmpty && !family.isMultinomial ? .note("These compare rows of the same group. Over all groups together the effects are smaller; the marginal effects show those.")
                        : .note("These compare rows of the same group. Over all groups together the effects are usually smaller; the marginal effects show those.")
                    : slopes.isEmpty ? .note("The ratios hold for rows of the same group and for all groups together.")
                    : .note("The ratios of the other variables hold for rows of the same group and for all groups together."))
            }
            if !random.isEmpty {
                more.append(.note("For \(list(random.map(\.name))), the table shows the mean of the distribution.\(ratio == nil ? "" : " A ratio there belongs to a row with the mean coefficient; it is not the average ratio.")"))
                if random.contains(where: \.distribution.isLognormal) { more.append(.note("A lognormal coefficient cannot be 0, so it has no z or p-value.")) }
            }
            if !family.isNoteForReading, let hidden = family.coefficientNote { more.append(.note(hidden)) }
            return CardView(group.category.map { "\($0), compared with \(fit.design.categories[0])" } ?? "Coefficients", parts + [.more(more)])
        }
        if !fit.secondCoefficients.isEmpty { cards.append(secondPart) }
        if !fit.randomCoefficients.isEmpty { cards += spread }
        if !fit.extraParameters.isEmpty { cards.append(extraParameters) }
        if !fit.randomSlopes.isEmpty { cards.append(slopes(fit.randomSlopes, fit.family.isZeroInflated ? "Effects on the expected count that differ between groups" : "Effects that differ between groups")) }
        if !fit.zeroRandomSlopes.isEmpty { cards.append(slopes(fit.zeroRandomSlopes, "Effects on the extra zeros that differ between groups")) }
        if !fit.categoryEffects.isEmpty { cards.append(categoryEffects) }
        return cards
    }

    private var secondPart: CardView {
        let isZeros = fit.family.isZeroInflated, hasGroups = fit.specification.hasRandomZeroIntercept || !fit.zeroRandomSlopes.isEmpty
        return CardView(isZeros ? "Chance of an extra zero" : "Dispersion (log ν)", [
            .table(["Coefficient", "Std. error", "z", "p-value", "95% low", "95% high", hasGroups ? "Odds ratio within group" : isZeros ? "Odds ratio" : "Ratio of ν"],
                   fit.secondCoefficients.map { e in .init(e, full(e) + [e.isConstant ? "" : Format.ratio(exp(e.value))]) }),
            .note(isZeros ? "A positive coefficient makes an extra zero more likely, which lowers the expected count."
                  : "A positive coefficient means counts vary less around their expected value. Software that reports 1/ν, such as R's glmmTMB, shows the opposite signs."),
            fit.zeroRandomSlopes.isEmpty ? nil : .note("The coefficient of \(list(fit.zeroRandomSlopes.map(\.name))) is the average over the groups; each group has its own."),
            hasGroups ? .note("These compare rows of the same group. Over all groups together the odds ratios are closer to 1.") : nil,
        ])
    }

    /// How the coefficients spread over the rows or the units of the panel.
    private var spread: [CardView] {
        let isPanel = fit.design.panelVariable != nil
        var cards = [CardView(isPanel ? "Coefficients that differ between units" : "Coefficients that differ between rows", [
            .table(["Mean", "Std. deviation", "Above 0", "Below 0"], fit.randomCoefficients.map { c in
                .init(name: c.name, detail: String(localized: c.distribution.title), values: [Format.number(c.mean), Format.number(c.deviation), Format.percent(c.sharePositive), Format.percent(1 - c.sharePositive)])
            }),
            .note("“Above 0” is the share of \(isPanel ? "units" : "rows") whose coefficient is positive, according to the chosen distribution. The standard deviations have their intervals under Other parameters."),
            fit.family.isMultinomial ? .note("A positive coefficient makes that category more likely compared with \(fit.design.categories[0]). It can still become less likely overall, if another category gains more; the marginal effects show this.") : nil,
            fit.family.isOrdered && fit.randomCoefficients.contains { $0.id == 0 } ? .note("An ordered model has cut-points instead of a constant, so the random constant varies around 0.") : nil,
        ])]
        if fit.family.isMultinomial {
            cards.append(CardView("Rows in each outcome category", [
                .table("Category", isPanel ? ["Rows", "Units"] : ["Rows"], fit.design.categoryCounts.map { .init(name: $0.category, values: [$0.rows.formatted()] + (isPanel ? [$0.units.formatted()] : [])) }),
                .note(isPanel ? "Units counts those that have the category at least once. The coefficients of a category are learned mostly from its own rows, so be careful with a rare one."
                      : "The coefficients of a category are learned mostly from its own rows, so be careful with a rare one."),
            ]))
        }
        return cards
    }

    private var extraParameters: CardView {
        let words = ExtraParameterTable(fit: fit), hasGroups = fit.specification.effects == .mixed || !fit.randomSlopes.isEmpty
        let isPerfect = fit.extraParameters.contains { switch $0.kind { case .correlation, .extraZeroCorrelation: abs($0.value) > 0.95; default: false } }
        return CardView(fit.family.isOrdered && fit.specification.effects == .none ? "Cut-points" : "Other parameters", [
            .table(["Estimate", "Std. error", "95% low", "95% high"], fit.extraParameters.map { e in
                .init(name: fit.randomSlopes.isEmpty || fit.family.isZeroInflated || e.kind != .groupDeviation ? fit.title(e) : "Std. deviation of the intercept", values: [e.value, e.standardError, e.lower, e.upper].map(Format.number))
            }),
            words.note.map(P.note),
            isPerfect ? .warning("A correlation this close to 1 or −1 means the data can hardly tell the random effects apart. Try independent random effects, or leave one out.") : nil,
            .more([
                fit.randomCoefficients.isEmpty ? nil : .note("The standard deviations show how much the coefficients differ, on the scale of the coefficients. Their intervals never include 0. The Tests section shows whether each is needed."),
                fit.correlationTest == nil || !fit.categoryEffects.isEmpty ? nil : .note(fit.randomCoefficients.contains(where: \.distribution.isLognormal)
                    ? "A positive correlation means that a high coefficient of one tends to go with a high coefficient of the other. For lognormal coefficients there is also the correlation of the logarithms, which is the one the model estimates; a normal coefficient enters it unchanged."
                    : "A positive correlation means that a high coefficient of one tends to go with a high coefficient of the other."),
                hasGroups ? .note(words.groupNote) : nil,
            ]),
        ])
    }

    private func slopes(_ slopes: [RandomSlope], _ title: LocalizedStringResource) -> CardView {
        CardView(title, [
            .table(["Average", "Std. deviation", "95% of groups from", "to", "Above 0"], slopes.map { s in
                .init(name: s.name, values: [Format.number(s.mean), Format.number(s.deviation), Format.number(s.mean - 1.96 * s.deviation), Format.number(s.mean + 1.96 * s.deviation), Format.percent(s.sharePositive)])
            }),
            .more([.note("The model assumes that the effect has a normal distribution over the groups. The range covers the groups' own effects, and is not a confidence interval. “Above 0” is the share of groups in which the effect is positive.")]),
        ])
    }

    private var categoryEffects: CardView {
        CardView("What differs between groups", [
            .table(["Average", "Std. deviation", "95% of groups from", "to", "Above 0", "Intraclass corr."], fit.categoryEffects.map { e in
                .init(name: e.name, values: [Format.number(e.mean), Format.number(e.deviation), Format.number(e.mean - 1.96 * e.deviation), Format.number(e.mean + 1.96 * e.deviation), Format.percent(e.sharePositive), e.intraclass.map { Format.number($0.value) } ?? "–"])
            }),
            .note("Each line belongs to one outcome category compared with \(fit.design.categories[0]). The model assumes a normal distribution over the groups. The range covers the groups' own values, and is not a confidence interval. “Above 0” is the share of groups whose value is positive."),
            fit.categoryEffects.contains { $0.intraclass != nil } ? .note("The intraclass correlation is the share of the unexplained variance between that category and \(fit.design.categories[0]) that lies between groups. It is shown for categories without a random slope.") : nil,
            .heading("Rows and groups with each outcome"),
            .table("Category", ["Rows", "Groups"], fit.design.categoryCounts.map { .init(name: $0.category, values: [$0.rows.formatted(), $0.units.formatted()]) }),
            .note("A category that few groups have says little about how the groups differ."),
        ])
    }

    /// What a difference-in-differences says, above the ordinary results.
    var beforeAfter: [CardView] {
        guard let result = fit.beforeAfter else { return [] }
        var cards = [CardView("Effect of the intervention", [.large("\(result.effectLine(fit))"),
            .table("Effect", ["Estimate", "Std. error", fit.inferenceDF != nil ? "t" : "z", "p-value", "95% low", "95% high"], result.effects(fit).map { row in
                let e = row.effect
                return .init(name: row.name, values: [Format.number(e.value), Format.number(e.standardError), Format.statistic(e.statistic), Format.p(e.pValue), Format.number(e.lower), Format.number(e.upper)], isStrong: e.pValue < 0.05)
            }),
            result.ratio == nil ? nil : .note("An effect ratio of 0.80 means 20% fewer than expected. For crashes it is known as the crash modification factor (CMF)."),
            .note("\(result.assumption)")] + result.checks(fit).map { .note("\($0)") } + result.warnings.map { .warning("\($0)") })]
        if result.periods.count > 1 { cards.append(CardView(ResultPlot.beforeAfter(result, fit))) }
        cards.append(CardView("Averages before and after", [
            .table("Group", ["Before", "After", "Change"], [true, false].compactMap { treated in
                let own = result.cells.filter { $0.isTreated == treated }
                guard let before = own.first(where: { !$0.isAfter }), let after = own.first(where: \.isAfter) else { return nil }
                let units = treated ? result.treatedUnits : result.otherUnits, rows = before.rows + after.rows
                return .init(name: treated ? result.treatedName : result.untreatedName, detail: units.map { "\($0) units, \(rows) rows" } ?? "\(rows) rows", values: [Format.number(before.mean), Format.number(after.mean), Format.number(after.mean - before.mean)])
            }),
            .note("\(result.outcomeTitle(fit)), straight from the data. \(result.expectedLine(fit))"),
        ]))
        return cards
    }

    // MARK: Tests

    private func bounded(_ t: SignificanceTest) -> String { t.reference == .upperBound && t.pValue >= 0.001 ? "at most \(Format.p(t.pValue))" : Format.p(t.pValue) }
    private func reference(_ t: SignificanceTest) -> PartView? {
        switch t.reference {
        case .upperBound: .note(tests.boundNote)
        case .unknown: .note("The model has a lognormal coefficient, which is never 0, so the distribution of this statistic is not known.")
        default: nil
        }
    }
    private func row(_ name: String, _ t: SignificanceTest) -> PartView.Row { .init(name: name, values: [Format.statistic(t.statistic), bounded(t)], isStrong: t.pValue < 0.05) }

    var testCards: [CardView] {
        let isF = fit.inferenceDF != nil, isClustered = fit.design.clusterCount != nil, isRandom = tests.isRandomParameters, multinomial = fit.family.isMultinomial
        var cards: [CardView] = []
        if let t = fit.overallTest {
            cards.append(CardView("Whole model", [
                isF ? .text("F(\(t.df), \(t.residualDF ?? 0)) = \(Format.statistic(t.statistic)), p \(tests.pText(t.pValue))")
                    : t.reference == .unknown ? .text("Likelihood ratio χ² = \(Format.statistic(t.statistic)), no p-value") : .text("Likelihood ratio χ²(\(t.df)) = \(Format.statistic(t.statistic)), p \(tests.pText(t.pValue))"),
                isClustered ? .note("Tests whether all coefficients but the constant are 0.") : .note("Compared with the same model without explanatory variables."), reference(t),
            ]))
        } else if let count = fit.design.clusterCount, !fit.diagnostics.isEmpty {
            cards.append(CardView("Whole model", [.text("There is no test of the whole model, because there are too few groups of related rows for it (\(count)).")]))
        }
        if let t = fit.extraTest {
            let words = tests.extraWords
            cards.append(CardView(words.title, [
                t.reference == .upperBound && t.pValue >= 0.001 ? .text("Likelihood ratio χ² = \(Format.statistic(t.statistic)), p at most \(Format.p(t.pValue))") : .text("Likelihood ratio χ² = \(Format.statistic(t.statistic)), p \(tests.pText(t.pValue))"),
                .note(words.note), reference(t),
            ]))
        }
        if let t = fit.correlationTest {
            let hasGroups = !fit.categoryEffects.isEmpty
            cards.append(CardView(hasGroups ? "Are the random effects correlated?" : "Are the random parameters correlated?", [
                .text("Likelihood ratio χ²(\(t.df)) = \(Format.statistic(t.statistic)), p \(tests.pText(t.pValue))"),
                hasGroups ? .note("Compared with the same model with independent random effects. A small p-value favours correlated ones.") : .note("Compared with the same model with independent random parameters. A small p-value favours correlated ones."),
            ]))
        }
        if !fit.slopeTests.isEmpty || !fit.zeroSlopeTests.isEmpty || fit.randomConstantTest != nil {
            var rows = fit.randomConstantTest.map { [row("Constant", $0)] } ?? []
            rows += fit.diagnostics.compactMap { d in fit.slopeTests[d.id].map { row(fit.family.isZeroInflated && !isRandom ? "\(d.name), expected count" : d.name, $0) } }
            rows += fit.secondDiagnostics.compactMap { d in fit.zeroSlopeTests[d.id].map { row("\(d.name), extra zeros", $0) } }
            let all = Array(fit.slopeTests.values) + Array(fit.zeroSlopeTests.values) + [fit.randomConstantTest].compactMap { $0 }
            cards.append(CardView(isRandom ? "Does the coefficient differ?" : "Does the effect differ between groups?", [
                .table(["LR χ²", "p-value"], rows),
                isRandom ? .note("Each test compares the model with one where that coefficient\(multinomial ? ", in every outcome category," : "") is the same for everyone. A small p-value favours the random parameter.")
                    : .note("Each test compares the model with one where that variable has the same effect in every group. A small p-value favours the random slope."),
                all.contains { $0.reference == .upperBound } ? .note(tests.boundNote) : nil,
            ]))
        }
        if let t = fit.interceptTests[.cmpDispersion] {
            let kind = isRandom ? "parameters" : "effects"
            cards.append(CardView(fit.family == .cmp ? isRandom ? "Does the variation differ from Poisson?" : "Does the variation within groups differ from Poisson?" : "Does the dispersion vary?", [
                .table(["LR χ²", "p-value"], [.init(name: "Dispersion", values: [Format.statistic(t.statistic), Format.p(t.pValue)], isStrong: t.pValue < 0.05)]),
                fit.family == .cmp ? .note("Compared with a Poisson model with the same random \(kind). A small p-value favours CMP.")
                    : .note("Compared with a CMP model with the same random \(kind) and one dispersion for every row. A small p-value favours the heterogeneous model."),
            ]))
        } else if !fit.interceptTests.isEmpty {
            cards.append(CardView("Does each part differ between groups?", [
                .table(["LR χ²", "p-value"], fit.extraParameters.compactMap { p in
                    fit.interceptTests[p.kind].map { .init(name: p.kind == .groupDeviation ? "Expected count" : "Chance of an extra zero", values: [Format.statistic($0.statistic), Format.p($0.pValue)], isStrong: $0.pValue < 0.05) }
                }),
                .note("Each test compares the model with one where only the other part differs between groups. A small p-value favours that random intercept."),
            ]))
        }
        if !fit.categoryEffects.isEmpty {
            cards.append(CardView("Does each differ between groups?", [
                .table(["LR χ²", "p-value"], fit.categoryEffects.compactMap { e in e.test.map { row(e.name, $0) } }),
                .note("Each test compares the model with one where that intercept or effect is the same in every group. A small p-value favours the random effect."),
            ]))
        }
        if let check = fit.assumption { cards.append(assumption(AssumptionCard(check: check, categories: fit.design.categories))) }
        cards.append(eachVariable(isF: isF, isClustered: isClustered, isRandom: isRandom))
        return cards
    }

    private func assumption(_ a: AssumptionCard) -> CardView {
        func row(_ name: String, _ t: SignificanceTest) -> PartView.Row { .init(name: name, values: a.values(t), isStrong: t.pValue < 0.05) }
        return CardView(a.isCox ? "Do the hazard ratios stay the same over time?" : "Is each effect the same at every step of the scale?", [
            .table(["χ²", "df", "p-value"], [row("All together", a.check.overall)] + a.check.variables.map { row($0.name, $0.test) }),
            .text(a.verdict),
            a.check.steps.isEmpty ? nil : .heading("Coefficients at each step"),
            a.check.steps.isEmpty ? nil : .table(a.categories.dropFirst().map { "≥ \($0)" }, a.check.steps.map { .init(name: $0.name, values: $0.values.map(Format.number)) }),
            .more([a.isCox ? .note("This is the proportional hazards test of Grambsch and Therneau. It asks whether the effect of a variable grows or shrinks as more durations have ended. With many rows even a small change gives a small p-value.")
                   : .note("This is the test of parallel lines of Brant. It compares separate models, one for each step: \(a.categories.count > 1 ? a.categories[1] : "") or higher against lower, and so on. If the assumption holds, the coefficients of a row are about equal. With many rows even a small difference gives a small p-value.")]),
        ])
    }

    private func eachVariable(isF: Bool, isClustered: Bool, isRandom: Bool) -> CardView {
        CardView("Each variable", [
            .table([isF ? "F" : "LR χ²", "df", "p-value", "VIF"], fit.diagnostics.map { d in
                .init(name: d.testName, values: [Format.statistic(d.test.statistic), "\(d.test.df)", Format.p(d.test.pValue), d.vif.map(Format.number) ?? "–"], isStrong: d.test.pValue < 0.05)
            }),
            fit.secondDiagnostics.isEmpty ? nil : .heading(fit.family.isZeroInflated ? "For the extra zeros" : "For the dispersion"),
            fit.secondDiagnostics.isEmpty ? nil : .table(["LR χ²", "df", "p-value"], fit.secondDiagnostics.map { d in
                .init(name: d.name, values: [Format.statistic(d.test.statistic), "\(d.test.df)", Format.p(d.test.pValue)], isStrong: d.test.pValue < 0.05)
            }),
            fit.diagnostics.contains { !$0.isAvailable && $0.test.kind == .f } ? .note("A dash means that there are too few groups of related rows for that test.") : nil,
            .note("A small p-value means the variable improves the model. A VIF above 5 to 10 means it overlaps a lot with the others."),
            .more([
                isClustered ? .note("With related rows, each test asks whether the coefficients of the variable are all 0 (a Wald test), because models can no longer be compared by their likelihood.") : nil,
                .note("Each test compares the model with and without that variable, all its categories together. VIF shows overlap with the other variables: 1 means none. For variables with several categories it is GVIF^(1/df)."),
                fit.design.products.isEmpty ? nil : .note("A variable in an interaction is tested together with it, because a test of its coefficient alone would depend on where the other variable is 0. These have no VIF, because a product always overlaps with its variables."),
                fit.diagnostics.contains { $0.test.reference == .unknown && $0.isAvailable } ? .note("A lognormal coefficient is never 0, so its test has no known distribution and no p-value.") : nil,
                fit.categoryEffects.contains { $0.variable != nil } ? .note("For a variable with a random effect, the test removes its coefficients, its random effects and their correlations.") : nil,
                fit.slopeTests.isEmpty && fit.zeroSlopeTests.isEmpty ? nil : .note(isRandom ? "For a variable with a random coefficient, the test removes its mean and its standard deviation. Both are counted in df."
                    : "For a variable with a random slope, the test removes its coefficient, its random slope and their correlations. Both variances and correlations are counted in df."),
            ]),
        ])
    }

    // MARK: Marginal effects

    func marginalPlot(_ design: MarginalEffectDesign) -> CardView {
        let categories = MarginalEffectLayout.categories(fit), rows = MarginalEffectLayout.rows(fit)
        func shown(_ id: String, _ title: String, _ names: [String], _ hidden: Set<String>) -> FormField {
            .init(id: id, kind: .chips, title: title, value: names.indices.filter { !hidden.contains(names[$0]) }.map { "\($0)" }.joined(separator: ","),
                  options: names.enumerated().map { .init(id: "\($0)", title: $1.replacing("\n", with: " ")) })
        }
        var fields: [FormField] = [.choice("effect.marks", "Show as", caseName(design.marks), [("points", "Points"), ("bars", "Bars")])]
        if rows.count > 1 { fields.append(shown("effect.rows", "Variables", rows, design.hiddenRows)) }
        if categories.count > 1 {
            fields.append(shown("effect.categories", "Outcomes", categories, design.hiddenCategories))
            fields.append(.choice("effect.palette", "Colors", design.palette.rawValue, PlotPalette.allCases.map { ($0.rawValue, String(localized: $0.title)) }))
        } else { fields.append(.init(id: "effect.color", kind: .color, title: "Color", value: (design.color ?? design.palette.color(0)).hex)) }
        if rows.count > 1 { fields.append(.toggle("effect.isSorted", "Largest effect first", design.isSorted)) }
        fields.append(.toggle("effect.showsValues", "Show values", design.showsValues))
        return CardView(ResultPlot.marginal(fit, design), above: [.form(fields)])
    }

    var marginalTables: [CardView] {
        var cards = EstimateGroup.split(fit.marginalEffects).map { group in
            CardView(group.category.map { "Average marginal effects on the probability of \($0)" } ?? "Average marginal effects",
                     [.table(["Effect", "Std. error", fit.inferenceDF != nil ? "t" : "z", "p-value", "95% low", "95% high"], group.estimates.map { .init($0, full($0)) })])
        }
        cards[cards.count - 1].parts += [
            fit.specification.effects == .mixed ? .note("Averaged over the random effects, so they describe all groups together.") : nil,
            fit.specification.effects == .randomParameters ? .note("Averaged over the draws of the random parameters, so they describe the whole population.") : nil,
            fit.design.products.isEmpty ? nil : .note("A row with × is the interaction on this scale: how much the average effect of one variable changes with the other, per unit or compared with the reference category. In a model that is not linear this is not the coefficient of the product, and it can even have the other sign."),
            fit.family == .linear ? .note("The average change in the outcome: per one-unit increase for a numeric variable, or from the reference category to the one shown.")
                : fit.family.isCount ? .note("The average change in the expected count, at each row's own exposure: per one-unit increase for a numeric variable, or from the reference category to the one shown.")
                : .note("The average change in probability: per one-unit increase for a numeric variable, or from the reference category to the one shown. 0.05 means 5 percentage points."),
        ].compactMap { $0 }
        return cards
    }

    // MARK: Plots

    func plots(_ result: ModelResult, along chosen: Int?) -> [CardView] {
        var cards = ResultPlot.fit(result).map { CardView($0) }
        if fit.family.isCategorical {
            let inputs = fit.design.terms.map { PredictionInput($0, fit.design.x) }, numeric = inputs.filter(\.term.isNumeric)
            if let input = numeric.first(where: { $0.id == chosen }) ?? numeric.first {
                cards.append(CardView(ResultPlot.probabilities(fit, along: input, inputs), above: numeric.count < 2 ? [] : [.form([.choice("along", "Along", "\(input.id)", numeric.map { ("\($0.id)", $0.term.name) })])]))
            } else { cards.append(CardView("Predicted probabilities", [.text("This plot needs a numeric explanatory variable.")])) }
        }
        cards += fit.randomCoefficients.map { CardView(ResultPlot.coefficient($0, fit)) } + ResultPlot.groups(fit).map { CardView($0) }
        if result.isThinned, !cards.isEmpty { cards[cards.count - 1].below.append(.note("Showing \(result.residuals.count.formatted()) of \(fit.observations.formatted()) points.")) }
        return cards
    }

    // MARK: Predict

    func prediction(_ changes: [Int: FittedModel.Value]) -> [CardView] {
        let inputs = fit.design.terms.map { PredictionInput($0, fit.design.x) }
            + (fit.design.second.map { second in second.terms.filter { term in !fit.design.terms.contains { $0.id == term.id } }.map { PredictionInput($0, second.x) } } ?? [])
        var values = Dictionary(uniqueKeysWithValues: inputs.map { ($0.id, changes[$0.id] ?? $0.start) })
        var fields: [FormField] = inputs.map { input in
            switch values[input.id]! {
            case .number(let x): .number("p.\(input.id)", input.term.name, x, prompt: "")
            case .level(let level): .choice("l.\(input.id)", input.term.name, level, ([input.term.reference!] + input.term.levels).map { ($0, $0) })
            }
        }
        if let id = fit.specification.exposure, let name = fit.design.exposureName {
            values[id] = changes[id] ?? .number(1)
            if case .number(let x) = values[id]! { fields.append(.number("p.\(id)", name, x, prompt: "")) }
        }
        let outside = inputs.filter { $0.isOutside(values[$0.id]!) }.map(\.term.name)
        var parts: [PartView]
        do { parts = predicted(try fit.predict(values)) }
        catch ModelError.noExpectedCount(let name) { parts = [.text("\(ModelError.noExpectedCount(name).localizedDescription)")] }
        catch { parts = [.text("Enter a number for every variable.")] }
        if !outside.isEmpty { parts.append(.warning("Outside the range of your data: \(list(outside)). Treat this prediction with care.")) }
        return [CardView("Values", [.form(fields), .note("Numeric variables start at their mean and categories at their reference.")]), CardView("Prediction", parts)]
    }

    private func predicted(_ p: Prediction) -> [PartView] {
        let format = fit.family.isBinary ? Format.percent : Format.number, words = PredictionSummary(prediction: p, family: fit.family, effects: fit.specification.effects)
        var parts: [PartView] = []
        if p.categories.isEmpty {
            parts = [.huge("\(format(p.value))")]
            if let meaning = words.meaning { parts.append(.text(meaning)) }
            parts.append(.text("95% confidence interval: \(format(p.lower)) to \(format(p.upper))"))
        } else {
            if words.isAveraged { parts.append(.text("Average over all groups, as for a row from a new group")) }
            if words.effects == .randomParameters { parts.append(.text("Average over the random parameters")) }
            parts += p.categories.map { c in
                .init(kind: .share, text: c.category, items: [.init(name: Format.percent(c.value), value: "95% confidence interval: \(Format.percent(max(0, c.lower))) to \(Format.percent(min(1, c.upper)))", help: "")], share: min(1, max(0, c.value)))
            }
        }
        if let one = p.observation { parts.append(.text("95% range for a single new observation: \(format(one.lowerBound)) to \(format(one.upperBound))")) }
        return parts
    }
}
#endif
