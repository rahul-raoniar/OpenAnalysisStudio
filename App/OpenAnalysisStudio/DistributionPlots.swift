import Charts
import OASDistributions
import OASModels
import SwiftUI

/// The histogram of the values with the fitted densities.
struct DensityPlot: View {
    let data: DistributionPlotData
    let name: String

    var body: some View {
        let titles = data.curves.map { String(localized: $0.kind.title) }
        Chart {
            ForEach(data.bins.indices, id: \.self) { i in
                RectangleMark(xStart: .value("From", data.bins[i].lower), xEnd: .value("To", data.bins[i].upper), yStart: .value("Zero", 0), yEnd: .value("Density", data.heights[i]))
                    .foregroundStyle(.gray.opacity(0.3))
            }
            ForEach(data.curves) { curve in
                let title = String(localized: curve.kind.title), isShown = curve.kind == data.curves.first?.kind
                ForEach(curve.points) { p in
                    LineMark(x: .value("Value", p.x), y: .value("Density", p.y), series: .value("Distribution", title))
                        .foregroundStyle(by: .value("Distribution", title))
                        .lineStyle(StrokeStyle(lineWidth: isShown ? 2.5 : 1.5, dash: isShown ? [] : [5, 3]))
                }
            }
        }
        .chartForegroundStyleScale(domain: titles, range: Array([Color.blue, .orange, .green, .purple].prefix(titles.count)))
        .chartXScale(domain: (data.bins.first?.lower ?? 0)...(data.bins.last?.upper ?? 1))
        .plotAxes(x: "\(name)", y: "Density", height: 320)
    }
}

/// Points that should lie on the diagonal. Both axes have the same meaning, so the line goes from corner to corner.
struct AgreementPlot: View {
    let points: [ModelResult.Point]
    let x: LocalizedStringResource
    let y: LocalizedStringResource

    var body: some View {
        let low = points.map(\.y).min() ?? 0, high = points.map(\.y).max() ?? 1
        Chart {
            ForEach([low, high], id: \.self) { LineMark(x: .value("x", $0), y: .value("Reference", $0)) }
                .foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            PointPlot(points, x: .value("x", \.x), y: .value("y", \.y)).foregroundStyle(.tint.opacity(0.55)).symbolSize(18)
        }
        .chartXScale(domain: .automatic(includesZero: false))
        .chartYScale(domain: .automatic(includesZero: false))
        .plotAxes(x: x, y: y, height: 280)
    }
}

/// The share of values up to each point, observed and fitted.
struct CumulativePlot: View {
    let data: DistributionPlotData
    let name: String

    var body: some View {
        let observed = String(localized: "Observed"), fitted = String(localized: "Fitted")
        Chart {
            ForEach(data.observed) { p in
                LineMark(x: .value("Value", p.x), y: .value("Share", p.y), series: .value("Line", observed)).interpolationMethod(.stepEnd).foregroundStyle(by: .value("Line", observed))
            }
            ForEach(data.cumulative) { p in
                LineMark(x: .value("Value", p.x), y: .value("Share", p.y), series: .value("Line", fitted)).foregroundStyle(by: .value("Line", fitted))
            }
        }
        .chartForegroundStyleScale(domain: [observed, fitted], range: [Color.secondary, .blue])
        .chartYScale(domain: 0...1)
        .plotAxes(x: "\(name)", y: "Share of values up to here", height: 280)
    }
}
