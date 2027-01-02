#if os(Windows)
import Foundation
import OASData
import OASDistributions
import OASModels

// The functions that the Windows screens call. A request and its reply are JSON in UTF-8, so that only these two functions cross between the languages.

/// Answers one request. The text belongs to the caller, who gives it back to `oas_free`.
@_cdecl("oas_call")
public func oasCall(_ request: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>? {
    _strdup(Session.shared.answer(Data(String(cString: request).utf8)))
}

@_cdecl("oas_free")
public func oasFree(_ text: UnsafeMutablePointer<CChar>?) { free(text) }

/// What the app has open. The state stays here, and the screens only show it.
final class Session: @unchecked Sendable {
    static let shared = Session()
    /// Guards everything below.
    private let lock = NSLock()
    private var file: LoadedFile?
    /// The choices on the Visualize screen, and the plot that was drawn last with the choices it came from.
    private var plot = PlotDesign()
    private var drawn: (content: PlotContent, design: PlotDesign)?

    private var test = TestChoice(.oneSampleT), isChoosingTest = true, testReport: TestReport?
    @ScreenActor private static let fitter = DistributionFitter()
    @ScreenActor private static let desk = ModelDesk()
    @ScreenActor private static let studies = StudyDesk()

    struct Request: Decodable {
        enum Action: String, Decodable { case open, selectSheet, example, remove, state, rows, setKind, statistics
            case plot, plotKind, plotSet, plotDraw, plotFind, plotSelect
            case tests, test, testUse, testSet, testChoose, testRun
            case fitter, fitterSet, fitterStart, fitterStop, fitterPlots
            case report, reportSave
            case model, modelSet, modelFit, modelStop, modelStatus, results, resultSet
            case fitted, fittedSet, modelsName, modelsSave
            case study, studySet, studyRun
            case helpList, helpPage, helpSearch, helpSheet, helpSave, helpTopic, about
        }
        let action: Action
        var path: String?
        var name: String?
        var start: Int?
        var count: Int?
        var variable: Int?
        var kind: ColumnKind?
        var field: String?
        var value: String?
        /// How a report is saved, with its plots as pictures in the order of the report.
        var format: String?, version: String?, pictures: [Data]?
        /// A place in a panel of the plot, whose own area is `width` by `height`. A selection ends at `right` and `bottom`.
        var panel: Int?
        var x: Double?, y: Double?, width: Double?, height: Double?, right: Double?, bottom: Double?
    }

    struct Problem: LocalizedError {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    private struct Reply<Value: Encodable>: Encodable {
        var value: Value?
        var error: String?
    }

    func answer(_ json: Data) -> String {
        do {
            let request = try JSONDecoder().decode(Request.self, from: json)
            switch request.action {
            case .open:
                guard let path = request.path else { throw Problem("No file was named.") }
                return try put(Self.read(URL(fileURLWithPath: path)))
            case .selectSheet:
                guard let old = current, let workbook = old.workbook, let sheet = workbook.sheets.first(where: { $0.name == request.name }) else { throw Problem("There is no such worksheet.") }
                return try put(LoadedFile(name: old.name, workbook: workbook, sheet: sheet))
            case .example:
                let plotKind = request.field.flatMap(PlotKind.init) ?? .scatter
                let example: Example = switch request.name {
                case "test": .test(request.field.flatMap(HypothesisTest.init) ?? .welchT)
                case "plot": .plot(plotKind)
                case "series": .series(request.field.flatMap(SeriesKind.init) ?? .arima)
                case "study": .study
                default: .model(request.field.flatMap { name in Guide.all.first { Self.name($0) == name } } ?? .model(.linear))
                }
                let sheet = example.sheet
                let new = LoadedFile(name: Example.fileName(sheet.fileName), example: example, table: try TextTable.read(TableExport.csv([sheet.table], hasTitles: false), name: sheet.fileName))
                let reply = try put(new)
                if request.name == "plot" { lock.withLock { plot = plotKind.exampleDesign(new.variables.map(\.column)) } }
                if case .test(let chosen) = example { lock.withLock { (test, isChoosingTest) = (chosen.exampleChoice(new.variables.map(\.column)), false) } }
                if case .study = example { try onScreen { Self.studies.reset(StudyChoice(sheet, new.variables)) } }
                if case .model(let guide) = example { try onScreen { Self.desk.draft = ModelDraft(guide.sheet, new.variables) } }
                if case .series(let kind) = example { try onScreen { Self.desk.series = kind.exampleDraft(new.variables.map(\.column)) } }
                return reply
            case .remove: return try put(nil)
            case .state: return try encode(current.map(FileView.init))
            case .rows:
                guard let file = current else { throw Problem("No data are open.") }
                let start = min(max(0, request.start ?? 0), file.rowCount), end = min(file.rowCount, start + max(0, request.count ?? 0))
                return try encode((start..<end).map { row in
                    file.variables.map { v in
                        let text = v.column.text(row: row), isMissing = v.column.isMissing(row: row)
                        return CellView(text: isMissing && text.isEmpty ? "–" : text, isMissing: isMissing)
                    }
                })
            case .setKind:
                guard let variable = request.variable, let kind = request.kind else { throw Problem("No type was chosen.") }
                let changed: LoadedFile? = lock.withLock {
                    guard let i = file?.variables.firstIndex(where: { $0.id == variable }) else { return nil }
                    file?.variables[i].setKind(kind)
                    plot.makeSuitable(file?.variables ?? [])
                    return file
                }
                if let changed { try onScreen { Self.desk.kindsChanged(changed.variables); Self.studies.kindsChanged(changed.variables) } }
                return try encode(changed.map(FileView.init))
            case .statistics: return try encode(current.map(StatisticsView.init))
            case .plot, .plotKind, .plotSet:
                let state: PlotStateView? = lock.withLock {
                    guard let variables = file?.variables else { return nil }
                    if request.action == .plotKind, let kind = request.name.flatMap(PlotKind.init) { plot.use(kind, variables) } else { plot.makeSuitable(variables) }
                    if request.action == .plotSet, let field = request.field { plot.set(field, request.value ?? "", variables) }
                    return PlotStateView(plot, variables)
                }
                return try encode(state)
            case .plotDraw:
                let (design, variables) = lock.withLock { (plot, file?.variables) }
                guard let variables, design.problem(variables) == nil else { return try encode(nil as PlotContentView?) }
                let content = PlotContent(design, variables.map(\.column))
                lock.withLock { drawn = (content, design) }
                return try encode(PlotContentView(content, design))
            case .tests: return try encode(TestListView())
            case .test, .testUse, .testSet, .testChoose:
                let state: TestStateView? = lock.withLock {
                    guard let variables = file?.variables else { return nil }
                    switch request.action {
                    case .testUse: if let new = request.name.flatMap(HypothesisTest.init) { test.use(new, variables); isChoosingTest = false }
                    case .testSet: test.set(request.field ?? "", request.value ?? "", variables)
                    case .testChoose: isChoosingTest = true
                    default: test.makeSuitable(variables)
                    }
                    return TestStateView(test, variables, isChoosing: isChoosingTest)
                }
                return try encode(state)
            case .testRun:
                let (choice, columns) = lock.withLock { testReport = nil; return (test, file?.variables.map(\.column)) }
                guard let columns else { return try encode(nil as TestReportView?) }
                let report = TestReport(choice: choice, result: try choice.run(columns), variables: choice.usedColumns.filter(columns.indices.contains).map { columns[$0].name })
                lock.withLock { if test == choice { testReport = report } }
                return try encode(TestReportView(report))
            case .fitter, .fitterSet, .fitterStart, .fitterStop:
                guard let variables = current?.variables else { return try encode(nil as FitterView?) }
                return try onScreen {
                    let fitter = Self.fitter
                    switch request.action {
                    case .fitterSet: fitter.set(request.field ?? "", request.value ?? "")
                    case .fitterStart: if let v = variables.first(where: { $0.id == fitter.choice.variable }) { fitter.fit(v.column) }
                    case .fitterStop: fitter.stop()
                    default: fitter.makeSuitable(variables)
                    }
                    return try self.encode(FitterView(fitter, variables))
                }
            case .fitterPlots:
                let drawn = try onScreen { Self.fitter.drawn }
                return try encode(drawn.map { FitPlotView.all($0.name, $0.values, $0.fits) })
            case .model, .modelSet, .modelFit, .modelStop:
                guard let variables = current?.variables else { return try encode(nil as ModelStateView?) }
                return try onScreen {
                    let desk = Self.desk
                    switch request.action {
                    case .modelSet: desk.set(request.field ?? "", request.value ?? "", variables)
                    case .modelFit: desk.fit(variables)
                    case .modelStop: desk.stop()
                    default: break
                    }
                    return try self.encode(ModelStateView(desk, variables))
                }
            case .modelStatus: return try onScreen { try self.encode(FitStatusView(Self.desk)) }
            case .results, .resultSet:
                let source = try onScreen {
                    if request.action == .resultSet { Self.desk.setResult(request.field ?? "", request.value ?? "") }
                    return ResultsView.Source(Self.desk)
                }
                return try encode(ResultsView(source))
            case .fitted, .fittedSet:
                return try onScreen {
                    if request.action == .fittedSet { Self.desk.setFitted(request.field ?? "", request.value ?? "") }
                    return try self.encode(FittedView(Self.desk))
                }
            // The name "result" stands for the model on the Results screen, and otherwise it is the list of fitted models.
            case .modelsName, .modelsSave:
                let onlyResult = request.name == "result"
                guard let file = current else { throw Problem("No data are open.") }
                let (saved, name) = try onScreen {
                    let entries = Self.desk.entries(onlyResult: onlyResult)
                    guard !entries.isEmpty else { throw Problem("There is no model to save.") }
                    return (SavedModels(entries, of: file), SavedModels.fileName(entries, of: file))
                }
                guard request.action == .modelsSave else { return try encode(name) }
                guard let path = request.path else { throw Problem("No file was named.") }
                try saved.encoded().write(to: URL(fileURLWithPath: path), options: .atomic)
                return try encode(true)
            case .helpList: return try encode(HelpListView())
            case .helpPage: return try encode(HelpPageView(try Self.page(request.name)))
            case .helpSearch: return try encode(HelpMatchView.all(request.value ?? ""))
            case .helpSheet: return try encode(HelpSheetView(try Self.sheet(request.name)))
            case .helpSave:
                guard let path = request.path else { throw Problem("No file was named.") }
                let table = try Self.sheet(request.name).table
                try (request.format == "xlsx" ? TableExport.excel([table]) : TableExport.csv([table], hasTitles: false)).write(to: URL(fileURLWithPath: path), options: .atomic)
                return try encode(true)
            // The page for a screen. With a time series on it, that is the one about these.
            case .helpTopic:
                let step = request.name.flatMap(Step.init) ?? .data
                let isSeries = try onScreen { step == .model ? Self.desk.series.kind != nil : step == .results && (Self.desk.report != nil || Self.desk.seriesComparison != nil) }
                return try encode(HelpDestination.topic(isSeries ? .series : step.helpTopic).name)
            case .about: return try encode(AboutView(version: request.version ?? ""))
            case .study, .studySet:
                guard let variables = current?.variables else { return try encode(nil as StudyStateView?) }
                return try onScreen {
                    if request.action == .studySet { Self.studies.set(request.field ?? "", request.value ?? "", variables) }
                    return try self.encode(StudyStateView(Self.studies, variables) { Self.desk.startTimes($0) })
                }
            case .studyRun: return try encode(try study())
            case .report, .reportSave:
                let report = try report(request.name ?? ""), version = request.version ?? ""
                guard request.action == .reportSave else { return try encode(report.view(version: version)) }
                guard let path = request.path else { throw Problem("No file was named.") }
                try report.file(request.format ?? "", version: version, pictures: request.pictures ?? []).write(to: URL(fileURLWithPath: path), options: .atomic)
                return try encode(true)
            case .plotFind, .plotSelect:
                guard let (content, design) = lock.withLock({ drawn }), let panel = content.panels.first(where: { $0.id == request.panel }) else { return try encode(nil as FoundView?) }
                let area = CGRect(x: 0, y: 0, width: request.width ?? 0, height: request.height ?? 0), at = CGPoint(x: request.x ?? 0, y: request.y ?? 0)
                let finder = PlotFinder(panel: panel, content: content, design: design, proxy: FixedScale(content, design, width: area.width, height: area.height), area: area)
                if request.action == .plotFind { return try encode((design.kind == .pie ? panel.sector(at: at, in: area.size) : finder.find(at)).map(FoundView.init)) }
                let part = CGRect(x: at.x, y: at.y, width: (request.right ?? 0) - at.x, height: (request.bottom ?? 0) - at.y)
                return try encode(finder.canSelect ? FoundView(PlotFound(lines: finder.summary(part))) : nil)
            }
        } catch {
            return (try? encode(nil as Bool?, error: error.localizedDescription)) ?? #"{"error":"Unknown problem"}"#
        }
    }

    private var current: LoadedFile? { lock.withLock { file } }

    /// Only a file that could be read takes the place of the one that is open.
    private func put(_ new: LoadedFile?) throws -> String {
        lock.withLock {
            (file, plot, drawn) = (new, PlotDesign(), nil)
            (test, isChoosingTest, testReport) = (TestChoice(.oneSampleT), true, nil)
        }
        let saved = new?.saved ?? []
        try onScreen { Self.fitter.reset(); Self.studies.reset(); Self.desk.reset(); Self.desk.take(saved) }
        return try encode(new.map(FileView.init))
    }

    private final class Box<T>: @unchecked Sendable { var result: Result<T, any Error>? }

    /// Waits for work where the Distribution Fitter lives. That has a queue of its own, so this takes no longer than the work.
    private func onScreen<T: Sendable>(_ work: @escaping @ScreenActor @Sendable () throws -> T) throws -> T {
        let box = Box<T>(), done = DispatchSemaphore(value: 0)
        Task { @ScreenActor in
            box.result = Result { try work() }
            done.signal()
        }
        done.wait()
        return try box.result!.get()
    }

    /// Calculates away from the screens, and only if the choices or the data are new.
    private func study() throws -> StudyResultView? {
        guard let variables = current?.variables else { return nil }
        let (choice, known, version, showsAll) = try onScreen {
            let desk = Self.studies
            return (desk.choice, desk.choice.form(variables).flatMap(desk.study), desk.version, desk.showsAllUnits)
        }
        if let missing = choice.missing { return StudyResultView(hint: String(localized: missing)) }
        if let known { return StudyResultView(known, showsAllUnits: showsAll) }
        guard let form = choice.form(variables) else { return nil }
        do {
            let new = try CountStudy(form, columns: variables.map(\.column))
            try onScreen { Self.studies.keep(new, version) }
            return StudyResultView(new, showsAllUnits: showsAll)
        } catch { return StudyResultView(hint: error.localizedDescription) }
    }

    private func report(_ name: String) throws -> Report {
        let isExample = current?.isExample == true
        if name == "test" {
            guard let report = lock.withLock({ testReport }) else { throw Problem("There is no result to save.") }
            return Report(title: report.title, isExample: isExample, ReportContent.parts(report), tables: report.tables)
        }
        if name == "study" {
            let variables = current?.variables ?? []
            guard let study = try onScreen({ Self.studies.choice.form(variables).flatMap(Self.studies.study) }) else { throw Problem("There is no result to save.") }
            var report = Report(title: study.title, isExample: isExample, study.lines.map(ReportContent.Part.paragraph) + ReportContent.parts(study.tables), tables: study.tables)
            if study.periods.count > 1 { report.parts += [.text(.heading("Plots")), .plot(title: "Over time", ResultPlot.study(study).plot)] }
            return report
        }
        if name == "model" {
            let source = try onScreen { ResultsView.Source(Self.desk) }
            if let series = source.report {
                // The plots come after the words and the tables without the long lists, which are in the files with tables.
                var report = Report(title: "\(series.fit.data.name): \(source.name)", isExample: isExample, [.heading("In plain words")] + (series.sentences + series.warnings).map(ReportContent.Part.paragraph)
                    + ReportContent.parts(series.shownTables + (series.fit.forecasts.isEmpty ? [] : [series.forecasts])), tables: series.tables)
                report.parts += [.text(.heading("Plots"))] + SeriesCards(report: series).plots.map { .plot(title: $0.0.title, $0.0.plot, height: $0.height) }
                return report
            }
            guard let result = source.result else { throw Problem("There is no result to save.") }
            let fit = result.fit, tables = ResultTables.all(fit, name: source.name), words = PlainSummary(fit: fit).lines
            var parts: [ReportContent.Part] = PoissonFit(fit).map { [.paragraph($0.text)] } ?? []
            if let b = fit.beforeAfter { parts += [.heading("Before and after")] + b.lines(fit).map(ReportContent.Part.paragraph) }
            if !words.isEmpty { parts += [.heading("In plain words")] + words.map(ReportContent.Part.paragraph) }
            var report = Report(title: source.name, isExample: isExample, parts + ReportContent.parts(tables), tables: tables)
            let plots = ResultPlot.report(result)
            if !plots.isEmpty { report.parts.append(.text(.heading("Plots"))) }
            report.parts += plots.map { .plot(title: $0.0.title, $0.0.plot, height: $0.height) }
            return report
        }
        let (sentences, tables, drawn) = try onScreen { (Self.fitter.sentences, Self.fitter.tables, Self.fitter.drawn) }
        guard let drawn else { throw Problem("There is no result to save.") }
        var report = Report(title: "Distributions of \(drawn.name)", isExample: isExample, sentences.map(ReportContent.Part.paragraph) + ReportContent.parts(tables), tables: tables)
        report.parts.append(.text(.heading("Plots of the \(String(localized: drawn.fits[0].kind.title)) distribution")))
        report.parts += FitPlotView.all(drawn.name, drawn.values, drawn.fits).map { .plot(title: $0.title, $0.plot) }
        return report
    }

    private static func page(_ name: String?) throws -> HelpDestination {
        guard let page = name.flatMap(HelpDestination.init(name:)) else { throw Problem("There is no such page in Help.") }
        return page
    }
    private static func sheet(_ name: String?) throws -> ExampleSheet {
        guard let example = try page(name).example else { throw Problem("This page has no example.") }
        return example.sheet
    }

    /// "model.logit" or "groups", for the examples of the guides.
    private static func name(_ guide: Guide) -> String { if case .model(let family) = guide { "model.\(caseName(family))" } else { caseName(guide) } }

    private func encode(_ value: (some Encodable)?, error: String? = nil) throws -> String {
        String(decoding: try JSONEncoder().encode(Reply(value: value, error: error)), as: UTF8.self)
    }

    private static func read(_ url: URL) throws -> LoadedFile {
        if url.pathExtension.lowercased() == SavedModels.fileExtension { return LoadedFile(try SavedModels(Data(contentsOf: url))) }
        if ["csv", "tsv", "txt"].contains(url.pathExtension.lowercased()) {
            return LoadedFile(name: url.lastPathComponent, table: try TextTable.read(contentsOf: url))
        }
        let workbook = try ExcelWorkbook(contentsOf: url)
        return try LoadedFile(name: url.lastPathComponent, workbook: workbook, sheet: workbook.sheets.first { !$0.isHidden } ?? workbook.sheets[0])
    }
}

struct CellView: Encodable { let text: String, isMissing: Bool }

/// Everything about the open data except the rows, which are asked for as they come into view.
struct FileView: Encodable {
    struct Kind: Encodable { let id: ColumnKind, title: String }
    struct Hint: Encodable { let text: String, symbol: String }
    struct VariableView: Encodable {
        let id: Int, name: String, kind: Kind, detected: Kind, allowed: [Kind], summary: String, missing: String?, bars: [Int], hints: [Hint]
    }

    let name: String, isExample: Bool, guide: String?, rowCount: Int, missingCount: Int, warnings: [String], sheet: String?, sheets: [String], variables: [VariableView]

    init(_ file: LoadedFile) {
        func kind(_ k: ColumnKind) -> Kind { Kind(id: k, title: String(localized: k.title)) }
        guide = file.example?.page.name
        (name, isExample, rowCount, missingCount, warnings) = (file.name, file.isExample, file.rowCount, file.missingCount, file.warnings)
        (sheet, sheets) = (file.sheet?.name, file.workbook?.sheets.map(\.name) ?? [])
        variables = file.variables.map { v in
            let c = v.column
            return VariableView(id: v.id, name: c.name, kind: kind(c.kind), detected: kind(c.detectedKind), allowed: c.allowedKinds.map(kind), summary: v.summary,
                                missing: c.missingCount > 0 ? "\(c.missingCount.formatted()) missing" : nil, bars: v.bars.map(\.count), hints: c.hints.map { Hint(text: $0.message, symbol: $0.symbol) })
        }
    }
}

/// The Descriptive Statistics screen.
struct StatisticsView: Encodable {
    struct Row: Encodable { let name: String, detail: String, values: [String] }
    struct Level: Encodable { let name: String, share: Double, rows: String, percent: String }
    struct Frequency: Encodable { let name: String, detail: String, kind: ColumnKind, levels: [Level], note: String? }

    let numericHeaders = ["Mean", "Std. dev.", "Min", "25%", "Median", "75%", "Max", "Skewness"]
    let numeric: [Row], frequencies: [Frequency], dates: [Row]

    init(_ file: LoadedFile) {
        numeric = file.variables.filter { $0.column.kind == .numeric }.compactMap { v in
            v.statistics.map { s in
                Row(name: v.column.name, detail: v.countText,
                    values: [Format.number(s.mean), s.standardDeviation.map(Format.number) ?? "–", Format.value(s.minimum), Format.value(s.lowerQuartile), Format.value(s.median),
                             Format.value(s.upperQuartile), Format.value(s.maximum), s.skewness.map(Format.statistic) ?? "–"])
            }
        }
        frequencies = file.variables.filter { [.binary, .categorical].contains($0.column.kind) }.map { v in
            let levels = v.column.levels, counts = v.levelCounts, total = Double(max(1, counts.reduce(0, +))), limit = 20
            // With very many categories, only the most common are worth a row.
            let shown = levels.count <= limit ? Array(levels.indices) : Array(levels.indices.sorted { (counts[$0], $1) > (counts[$1], $0) }.prefix(limit))
            return Frequency(name: v.column.name, detail: v.countText, kind: v.column.kind,
                             levels: shown.map { Level(name: levels[$0], share: Double(counts[$0]) / total, rows: counts[$0].formatted(), percent: Format.percent(Double(counts[$0]) / total)) },
                             note: shown.count < levels.count ? "The \(shown.count) most common of \(levels.count.formatted()) categories." : nil)
        }
        dates = file.variables.filter { $0.column.kind == .date }.map { Row(name: $0.column.name, detail: $0.countText, values: [$0.summary]) }
    }
}
#endif
