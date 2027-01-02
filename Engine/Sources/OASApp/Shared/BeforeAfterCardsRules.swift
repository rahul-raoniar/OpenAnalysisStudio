import Foundation
import OASCore
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension FittedModel {
    /// Without the levels of single units, of which there can be hundreds.
    var shownCoefficients: [Estimate] { coefficients.filter { !isUnitLevel($0) } }

    var unitLevelNote: String? {
        let count = coefficients.count - shownCoefficients.count
        return count == 0 ? nil : String(localized: "The levels of \(count + 1) units are in the model but not in this table.")
    }
}

extension BeforeAfterResult {
    var treatedName: String { "\(groupName) = \(form.treated)" }
    var untreatedName: String { "\(groupName) = \(untreated)" }

    func outcomeTitle(_ fit: FittedModel) -> String {
        if fit.family.isBinary { return String(localized: "Share with \(fit.outcomeName) = \(fit.specification.event ?? "")") }
        return fit.design.exposureName.map { String(localized: "\(fit.outcomeName) per unit of \($0)") } ?? String(localized: "Average \(fit.outcomeName)")
    }

    /// With an exposure the averages are rates, but the expected value and the effect are counts per row.
    func expectedLine(_ fit: FittedModel) -> String {
        let value = Format.number(expected)
        return fit.design.exposureName == nil ? String(localized: "The model expects \(value) for \(treatedName) after the start without the intervention.")
            : String(localized: "For \(treatedName) after the start, the model expects \(value) \(fit.outcomeName) in each row on average without the intervention.")
    }

    func effects(_ fit: FittedModel) -> [(name: String, effect: Effect)] {
        var rows = [(name: fit.family.isBinary ? String(localized: "Average effect on the probability") : fit.design.exposureName == nil ? String(localized: "Average effect on \(fit.outcomeName)") : String(localized: "Average effect on \(fit.outcomeName) per row"), effect: effect)]
        if let ratio { rows.append((name: String(localized: "Effect ratio"), effect: ratio)) }
        return rows
    }

    private func p(_ value: Double) -> String { value < 0.001 ? "p < 0.001" : "p = \(Format.p(value))" }

    /// The result in words: the effect, what it rests on, and what the time before the start says about that.
    func lines(_ fit: FittedModel) -> [String] { [effectLine(fit), assumption] + checks(fit) + warnings }

    func effectLine(_ fit: FittedModel) -> String {
        let isClear = effect.pValue < 0.05, e = effect, tail = "\(p(ratio?.pValue ?? e.pValue))"
        if let r = ratio {
            let share = Format.percent(abs(r.value - 1)), limits = "\(Format.ratio(r.lower)) to \(Format.ratio(r.upper))"
            let isSure = r.pValue < 0.05
            if !isSure { return String(localized: "It is not clear from these data whether the intervention changed \(fit.outcomeName): the effect ratio is \(Format.ratio(r.value)), with 95% limits of \(limits) (\(tail)).") }
            return r.value < 1 ? String(localized: "Where \(treatedName), \(fit.outcomeName) was \(share) lower after the start than expected without the intervention: an effect ratio of \(Format.ratio(r.value)), with 95% limits of \(limits) (\(tail)).")
                : String(localized: "Where \(treatedName), \(fit.outcomeName) was \(share) higher after the start than expected without the intervention: an effect ratio of \(Format.ratio(r.value)), with 95% limits of \(limits) (\(tail)).")
        }
        if fit.family.isBinary {
            let event = "\(fit.outcomeName) = \(fit.specification.event ?? "")", size = Format.number(100 * abs(e.value)), limits = "\(Format.number(100 * e.lower)) to \(Format.number(100 * e.upper))"
            if !isClear { return String(localized: "It is not clear from these data whether the intervention changed the probability of \(event): the estimate is \(Format.number(100 * e.value)) percentage points, with 95% limits of \(limits) (\(tail)).") }
            return e.value < 0 ? String(localized: "Where \(treatedName), the probability of \(event) was \(size) percentage points lower after the start than expected without the intervention (95% limits of the change: \(limits); \(tail)).")
                : String(localized: "Where \(treatedName), the probability of \(event) was \(size) percentage points higher after the start than expected without the intervention (95% limits of the change: \(limits); \(tail)).")
        }
        let limits = "\(Format.number(e.lower)) to \(Format.number(e.upper))", size = Format.number(abs(e.value))
        if !isClear { return String(localized: "It is not clear from these data whether the intervention changed \(fit.outcomeName): the estimate is \(Format.number(e.value)), with 95% limits of \(limits) (\(tail)).") }
        return e.value < 0 ? String(localized: "Where \(treatedName), \(fit.outcomeName) was \(size) lower after the start than expected without the intervention (95% limits of the change: \(limits); \(tail)).")
            : String(localized: "Where \(treatedName), \(fit.outcomeName) was \(size) higher after the start than expected without the intervention (95% limits of the change: \(limits); \(tail)).")
    }

    var assumption: String {
        ratio == nil && coefficient.value == effect.value
            ? String(localized: "This is the effect of the intervention only if both groups would have changed by the same amount without it, and if nothing else happened to only one of them.")
            : String(localized: "This is the effect of the intervention only if both groups would have changed alike without it, on the scale of the model, and if nothing else happened to only one of them.")
    }

    func checks(_ fit: FittedModel) -> [String] {
        var lines: [String] = []
        if let t = gapTrend {
            lines.append(t.pValue < 0.05
                ? String(localized: "The groups were already moving apart or together before the start (\(p(t.pValue))). The effect may then be wrong, because this could have gone on without the intervention.")
                : String(localized: "Before the start, the gap between the groups shows no clear trend (\(p(t.pValue))). That does not prove that they would have changed alike afterwards: with few units, a real difference is often missed."))
        }
        if let g = gapTest, canTrustGapTest {
            lines.append(g.pValue < 0.05 ? String(localized: "The gap between the groups was not the same in all periods before the start (\(p(g.pValue))).")
                : String(localized: "No clear difference in the gap between the periods before the start (\(p(g.pValue)))."))
        } else if gapTrend != nil { lines.append(String(localized: "There are too few units for a sound test of every single period before the start.")) }
        if gapTrend == nil { lines.append(String(localized: "There are fewer than three periods before the start, so the data cannot show whether the groups changed alike before it.")) }
        return lines
    }

    var warnings: [String] {
        var lines: [String] = []
        if let n = fewestClusters, n < Design.enoughWithCategory { lines.append(String(localized: "The smaller group has only \(n) groups of related rows. With fewer than about \(Design.enoughWithCategory), the limits are often much too narrow and the p-values too small.")) }
        if oneSidedUnits > 0 { lines.append(String(localized: "\(oneSidedUnits) units have rows only before or only after the start. If units left or joined because of the intervention, the effect is wrong.")) }
        if unitsWithoutEvents > 0 { lines.append(String(localized: "\(unitsWithoutEvents) units without any event were left out, because a level of their own explains them fully.")) }
        return lines
    }
}
