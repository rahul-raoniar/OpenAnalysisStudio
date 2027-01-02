import Charts
import OASModels
import SwiftUI

extension DistributionPlot: View {
    var body: some View {
        let above = String(localized: "Above 0: \(Format.percent(coefficient.sharePositive))"), below = String(localized: "Below 0: \(Format.percent(1 - coefficient.sharePositive))")
        let points = points
        let parts = [(name: below, points: points.filter { $0.x <= 0 }), (name: above, points: points.filter { $0.x >= 0 })].filter { $0.points.count > 1 }
        Chart {
            ForEach(parts, id: \.name) { part in
                ForEach(part.points) { p in
                    AreaMark(x: .value("Coefficient", p.x), y: .value("Density", p.density), series: .value("Part", part.name))
                        .foregroundStyle(by: .value("Part", part.name))
                }
            }
            RuleMark(x: .value("Mean", coefficient.mean)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        .chartForegroundStyleScale([below: Color.orange.opacity(0.65), above: Color.blue.opacity(0.65)])
        .chartXScale(domain: (points.first?.x ?? 0)...(points.last?.x ?? 1))
        .chartYAxis(.hidden)
        .plotAxes(x: "Coefficient", y: nil, height: 200)
    }
}
