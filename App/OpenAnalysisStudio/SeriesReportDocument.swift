import Foundation
import OASData
import OASModels
import SwiftUI

extension ReportDocument {
    init(_ report: SeriesReport, name: String) {
        var options = PlotOptions()
        (options.width, options.height, options.dotsPerInch) = (440, 260, 200)
        var plots: [(String, AnyView)] = [(report.fit.forecasts.isEmpty ? String(localized: "Observed and fitted") : String(localized: "Forecast"), AnyView(ForecastPlot(data: report.fit.data, fit: report.fit))), (String(localized: "Residuals over time"), AnyView(SeriesResidualPlot(fit: report.fit))),
                                          (String(localized: "Autocorrelations of the residuals"), AnyView(CorrelationPlot(values: report.residualCorrelations, count: report.fit.observations, y: "Autocorrelation")))]
        if let system = report.fit.system {
            plots += system.names.indices.map { (String(localized: "Responses to a shock to \(system.names[$0])"), AnyView(ResponsePlot(system: system, shock: $0))) }
            plots += system.names.indices.dropFirst().filter { !system.forecasts[$0 - 1].isEmpty }.map { (String(localized: "Forecast of \(system.names[$0])"), AnyView(OtherForecastPlot(fit: report.fit, series: $0))) }
        }
        let paths = report.shownPaths.map { (SeriesReport.title($0), AnyView(SeriesPathPlot(fit: report.fit, path: $0))) }
        var parts = [ReportContent.Part.heading(String(localized: "In plain words"))] + (report.sentences + report.warnings).map(ReportContent.Part.paragraph) + Self.parts(report.shownTables + (report.fit.forecasts.isEmpty ? [] : [report.forecasts]))
        parts.append(.heading(String(localized: "Plots")))
        for (title, plot) in plots.prefix(1) + paths + plots.dropFirst() {
            if let data = PlotImage.png(plot, options) { parts += [.paragraph(title), .image(data, width: options.width, height: options.height, description: title)] }
        }
        self.init(title: String(localized: "\(report.fit.data.name): \(name)"), parts: parts)
    }
}
