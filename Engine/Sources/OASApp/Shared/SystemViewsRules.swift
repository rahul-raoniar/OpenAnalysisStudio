import Foundation
import OASData
import OASModels
#if canImport(SwiftUI)
import SwiftUI
#endif

extension SeriesReport {
    private typealias V = ExportTable.Value

    /// What the series have to do with each other.
    func sentences(_ system: SeriesSystem) -> [String] {
        var s: [String] = []
        func p(_ p: Double) -> String { p < 0.001 ? "< 0.001" : "= \(Format.p(p))" }
        if let rank = system.rank {
            let found = system.rankTests.first { $0.trace < $0.traceLimits[1] }?.rank ?? system.names.count
            s.append(found == 0 ? String(localized: "The trace test finds no long-run relation between the series at the 5% level.")
                     : found == 1 ? String(localized: "The trace test finds 1 long-run relation between the series at the 5% level.") : String(localized: "The trace test finds \(found) long-run relations between the series at the 5% level."))
            if rank == 0 { s.append(String(localized: "The model therefore describes the changes of the series, without a pull back to a common path.")) }
            for e in fit.estimates where e.part == .longRun { if let q = e.pValue, q < 0.05 {
                s.append(e.value > 0 ? String(localized: "In the long run \(e.group ?? "") rises by \(Format.number(e.value)) if \(e.name) rises by 1.") : String(localized: "In the long run \(e.group ?? "") falls by \(Format.number(-e.value)) if \(e.name) rises by 1."))
            } }
        }
        let clear = system.influences.filter { $0.pValue < 0.05 }
        for g in clear.prefix(6) { s.append(String(localized: "Earlier values of \(system.names[g.cause]) help to predict \(system.names[g.effect]) (Granger test p \(p(g.pValue))).")) }
        if system.rank == nil, clear.isEmpty { s.append(String(localized: "No series clearly helps to predict another (Granger tests, all p above 0.05).")) }
        if let last = system.shares[0].last, let most = last.indices.dropFirst().max(by: { last[$0] < last[$1] }) {
            s.append(String(localized: "Of the uncertainty about \(system.names[0]) \(system.shares[0].count) steps ahead, \(Format.percent(last[0])) comes from its own shocks and \(Format.percent(last[most])) from those of \(system.names[most])."))
        }
        return s
    }

    /// Without the forecasts of the other series.
    func tables(_ system: SeriesSystem) -> [ExportTable] {
        var all: [ExportTable] = []
        let names = system.names
        if !system.rankTests.isEmpty {
            all.append(ExportTable(title: String(localized: "Johansen tests for long-run relations"), headers: [String(localized: "At most"), String(localized: "Eigenvalue"), String(localized: "Trace"), "10%", "5%", "1%", String(localized: "Largest eigenvalue"), "10%", "5%", "1%"],
                                   rows: system.rankTests.map { t -> [V] in
                                       let first: [V] = [.text("\(t.rank)"), .number(t.eigenvalue), .number(t.trace)], limits = t.traceLimits.map(V.number), largest = t.largestLimits.map(V.number)
                                       return first + limits + [V.number(t.largest)] + largest
                                   },
                                   notes: [String(localized: "Read from the top. The first row whose trace is below its 5% limit gives the number of long-run relations.")]))
        }
        if !system.influences.isEmpty {
            all.append(ExportTable(title: String(localized: "Granger tests"), headers: [String(localized: "Earlier values of"), String(localized: "help to predict"), "F", "df", String(localized: "p-value")],
                                   rows: system.influences.map { [.text(names[$0.cause]), .text(names[$0.effect]), .number($0.statistic), .text("\($0.df), \($0.errorDF)"), .text(Format.p($0.pValue))] },
                                   notes: [String(localized: "To help predict is not the same as to cause. Both series can follow a third one.")]))
        }
        for (i, steps) in system.shares.enumerated() {
            all.append(ExportTable(title: String(localized: "Variance of the forecasts of \(names[i])"), headers: [String(localized: "Steps ahead")] + names, rows: [1, 2, 4, 8, 12, 18, 24].filter { $0 <= steps.count }.map { h -> [V] in [V.text("\(h)")] + steps[h - 1].map { V.text(Format.percent($0)) } },
                                   notes: [String(localized: "The share that comes from shocks to each series.")]))
        }
        all.append(ExportTable(title: String(localized: "Correlations of the errors"), headers: [String(localized: "Series")] + names, rows: names.indices.map { i -> [V] in [V.text(names[i])] + system.correlations[i].map(V.number) }, notes: []))
        return all
    }

    /// For files, where the plots cannot be asked for one by one.
    func longTables(_ system: SeriesSystem) -> [ExportTable] {
        let limits = [String(localized: "95% low"), String(localized: "95% high")]
        var all: [ExportTable] = []
        for (i, list) in system.forecasts.enumerated() where !list.isEmpty {
            let rows = list.map { f -> [V] in [.text(f.label), .number(f.mean), .number(f.lower80), .number(f.upper80), .number(f.lower95), .number(f.upper95)] }
            all.append(ExportTable(title: String(localized: "Forecasts of \(system.names[i + 1])"), headers: [fit.data.timeName ?? String(localized: "Time"), String(localized: "Forecast"), String(localized: "80% low"), String(localized: "80% high")] + limits, rows: rows, notes: []))
        }
        var rows: [[V]] = []
        for r in system.responses { for h in r.values.indices { rows.append([.text(system.names[r.shock]), .text(system.names[r.effect]), .number(Double(h)), .number(r.values[h]), .number(r.lower[h]), .number(r.upper[h])]) } }
        all.append(ExportTable(title: String(localized: "Responses to shocks"), headers: [String(localized: "Shock to"), String(localized: "Series"), String(localized: "Steps"), String(localized: "Response")] + limits, rows: rows, notes: []))
        return all
    }
}
