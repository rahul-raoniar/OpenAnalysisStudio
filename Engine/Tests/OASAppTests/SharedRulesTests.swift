import Foundation
import OASData
import OASModels
import Testing
@testable import OASApp

/// The rules that the Mac and the Windows app share, without any screen: every example of Help, with its choices filled in.
@Suite struct SharedRulesTests {
    func variables(_ sheet: ExampleSheet) throws -> [Variable] { try sheet.data.map(Variable.init) }

    @Test func everyModelGuideCanBeFitted() throws {
        #expect(Guide.all.count == OutcomeType.allCases.flatMap(\.families).count + Guide.effects.count + 1)
        for guide in Guide.all {
            let variables = try variables(guide.sheet)
            #expect(ModelDraft(guide.sheet, variables).specification(variables) != nil, "\(guide.title)")
        }
    }

    /// One whole way from the example to the tables of a report.
    @Test func linearExampleGivesTables() throws {
        let sheet = Guide.model(.linear).sheet, variables = try variables(sheet), columns = variables.map(\.column)
        let specification = try #require(ModelDraft(sheet, variables).specification(variables))
        let result = ModelResult(try FittedModel(specification, columns: columns), columns: columns)
        let tables = ResultTables.all(result.fit, name: "Example")
        #expect(tables.count >= 3 && tables.allSatisfy { !$0.title.isEmpty && !$0.rows.isEmpty })
        #expect(!result.residuals.isEmpty)
    }

    @Test(arguments: HypothesisTest.allCases) func everyTestExampleRuns(_ test: HypothesisTest) throws {
        let columns = try ExampleSheet(test: test).data
        _ = try test.exampleChoice(columns).run(columns)
        #expect(!String(localized: test.info.title).isEmpty && !String(localized: test.info.use).isEmpty)
    }

    @Test(arguments: PlotKind.allCases) func everyPlotExampleHasContent(_ kind: PlotKind) throws {
        let variables = try variables(.homes()), columns = variables.map(\.column), design = kind.exampleDesign(columns)
        #expect(design.problem(variables) == nil)
        _ = PlotContent(design, columns)
    }

    #if os(Windows) // FixedScale stands in for the scales of Swift Charts.
    /// A selection over the whole plot holds every row, on whatever axes the plot has.
    @Test(arguments: [PlotKind.quantiles, .scatter, .histogram, .strip]) func selectingAllCountsEveryRow(_ kind: PlotKind) throws {
        let columns = try variables(.homes()).map(\.column), design = kind.exampleDesign(columns), content = PlotContent(design, columns)
        let area = CGRect(x: 0, y: 0, width: 400, height: 300)
        let finder = PlotFinder(panel: try #require(content.panels.first), content: content, design: design, proxy: FixedScale(content, design, width: 400, height: 300), area: area)
        let lines = finder.summary(area)
        #expect(lines.first?.hasPrefix("400 of 400") == true)
        #expect(!lines.contains { $0.hasPrefix(":") || $0.contains("of :") })
    }

    /// The form of a test shows every choice that its example makes, and setting what it shows changes nothing.
    @Test(arguments: HypothesisTest.allCases) func everyTestFormShowsItsChoices(_ test: HypothesisTest) throws {
        let variables = try variables(ExampleSheet(test: test)), choice = test.exampleChoice(variables.map(\.column))
        let fields = TestStateView(choice, variables, isChoosing: false).form.flatMap(\.fields)
        #expect(!fields.isEmpty && !fields.contains { $0.kind == .info || ($0.kind == .choice && $0.value.isEmpty && $0.id != "time") })
        var same = choice
        for f in fields where f.kind != .order { same.set(f.id, f.value, variables) }
        #expect(TestStateView(same, variables, isChoosing: false).form.flatMap(\.fields).map(\.value) == fields.map(\.value))
        #expect(try same.run(variables.map(\.column)).p == choice.run(variables.map(\.column)).p)
    }

    /// Choosing the group that the other side has swaps the two.
    /// The choices of each guide, as the Windows screens show them: none of the fields misses its value, and every section of the results has something in it.
    @Test(arguments: Guide.all) @ScreenActor func everyModelHasItsScreens(_ guide: Guide) async throws {
        let variables = try variables(guide.sheet), desk = ModelDesk()
        desk.draft = ModelDraft(guide.sheet, variables)
        let view = ModelStateView(desk, variables)
        #expect(view.isReady && view.form.count >= 3)
        for field in view.form.flatMap(\.fields) where field.kind == .choice { #expect(field.options.contains { $0.id == field.value }, "\(field.id)") }
        // Setting each choice to what it is changes nothing.
        let before = desk.draft.summary(variables)
        for field in view.form.flatMap(\.fields) where [.choice, .toggle, .chips, .radio, .number].contains(field.kind) && !field.isOff && field.id != "haltonCommon" { desk.set(field.id, field.value, variables) }
        #expect(desk.draft.summary(variables) == before)
        // A numbered list is set as a whole.
        let specification = try #require(desk.draft.specification(variables)), columns = variables.map(\.column)
        let result = ModelResult(try FittedModel(specification, columns: columns), columns: columns), cards = ResultCards(fit: result.fit)
        #expect(!cards.header.isEmpty && !cards.coefficients.isEmpty && !cards.testCards.isEmpty && !cards.plots(result, along: nil).isEmpty)
        if !result.fit.marginalEffects.isEmpty { #expect(cards.marginalPlot(.init()).plot != nil && !cards.marginalTables.isEmpty) }
        if result.fit.beforeAfter == nil { #expect(cards.prediction([:]).count == 2) } else { #expect(!cards.beforeAfter.isEmpty) }
    }

    @Test @ScreenActor func aStoppedFitLeavesNothing() async throws {
        let guide = Guide.parameters, variables = try variables(guide.sheet), desk = ModelDesk()
        desk.draft = ModelDraft(guide.sheet, variables)
        desk.fit(variables)
        #expect(desk.isFitting)
        desk.stop()
        try await Task.sleep(for: .seconds(1))
        #expect(!desk.isFitting && desk.result == nil && desk.fitted.isEmpty && desk.error == nil)
        // The next one is not stopped by it, and a comparison keeps every model.
        desk.draft = ModelDraft(Guide.model(.logit).sheet, try self.variables(Guide.model(.logit).sheet))
        let own = try self.variables(Guide.model(.logit).sheet)
        desk.set("all", "yesNo", own)
        desk.fit(own)
        while desk.isFitting { try await Task.sleep(for: .milliseconds(20)) }
        #expect(desk.comparison?.fits.count == 2 && desk.fitted.count == 2 && desk.presented == 1)
        let first = try #require(desk.comparison?.fits.first)
        desk.setResult("open", "\(first.id)")
        #expect(desk.result?.id == first.id)
        desk.reset()
        #expect(desk.result == nil && desk.comparison == nil && desk.fitted.isEmpty)
    }

    @Test @ScreenActor func savedModelsOpenAgain() async throws {
        let sheet = Guide.model(.poisson).sheet, variables = try variables(sheet), desk = ModelDesk()
        desk.draft = ModelDraft(sheet, variables)
        desk.set("family", "negativeBinomial", variables)
        desk.fit(variables)
        while desk.isFitting { try await Task.sleep(for: .milliseconds(20)) }
        try #require(desk.fitted.count == 2)
        desk.setFitted("name.2", "Mine")
        for entry in desk.fitted { desk.setFitted("tick.\(entry.id)", "true") }
        let view = FittedView(desk), table = try #require(view.cards.first?.parts.first)
        // The lowest AIC, below the line that parts the coefficients from the measures.
        let best = try #require(table.cells.first), row = try #require(table.table?.rows[best[0]])
        #expect(view.cards.count == 1 && table.cells.count == 1 && row[0] == "AIC" && best[0] > table.lineAbove!)
        #expect(desk.fitted.compactMap(\.result.fit).map(\.aic).min() == desk.fitted[best[1] - 1].result.fit?.aic)

        let file = LoadedFile(name: "Some data.csv", columns: variables.map(\.column), saved: [], isExample: false)
        let again = LoadedFile(try SavedModels(SavedModels(desk.entries(onlyResult: false), of: file).encoded())), other = ModelDesk()
        other.take(again.saved)
        #expect(other.fitted.map(\.name) == desk.fitted.map(\.name) && other.fitted[1].name == "Mine" && other.presented == 0)
        #expect(other.fitted.compactMap(\.result.fit).flatMap(\.coefficients).map(\.value) == desk.fitted.compactMap(\.result.fit).flatMap(\.coefficients).map(\.value))
        desk.setFitted("remove.1", "")
        #expect(desk.fitted.map(\.id) == [2] && desk.ticked == [2] && FittedView(desk).cards.isEmpty)
        // A single saved model opens its results at once.
        let single = ModelDesk()
        single.take([again.saved[0]])
        #expect(single.presented == 1 && single.result != nil)
    }

    /// The choices of each example as the Windows screens show them, the fit, its plots and reports, and the file that keeps it.
    @Test(arguments: SeriesKind.allCases) @ScreenActor func everySeriesHasItsScreens(_ kind: SeriesKind) async throws {
        let variables = try variables(kind.sheet), desk = ModelDesk()
        desk.series = kind.exampleDraft(variables.map(\.column))
        let view = ModelStateView(desk, variables)
        #expect(view.isReady && view.type == "series" && view.form.count >= 3 && view.form[0].plots.count == 1)
        // Setting each choice to what it is changes nothing that is fitted.
        let before = desk.series.specifications(try desk.preview(variables)?.get())
        for field in view.form.flatMap(\.fields) where field.id.hasPrefix("s.") {
            if field.kind == .choice { #expect(field.options.contains { $0.id == field.value }, "\(field.id)") }
            desk.set(field.id, field.value, variables)
        }
        #expect(desk.series.specifications(try desk.preview(variables)?.get()) == before)
        desk.fit(variables)
        while desk.isFitting { try await Task.sleep(for: .milliseconds(20)) }
        #expect(desk.error == nil && desk.presented == 1)
        if kind == .best {
            #expect(desk.seriesComparison?.reports.count == 2 && desk.fitted.count == 2 && ResultsView(.init(desk))?.isComparison == true)
            for entry in desk.fitted { desk.setFitted("tick.\(entry.id)", "true") }
            #expect(FittedView(desk).cards.first?.parts.first?.table?.rows.count == 2)
            desk.setResult("open", "\(try #require(desk.seriesComparison?.reports.first).id)")
            #expect(ResultsView(.init(desk))?.canGoBack == true && ResultsView(.init(desk))?.notes.count == 1)
            desk.forecastAhead()
            while desk.isFitting { try await Task.sleep(for: .milliseconds(20)) }
            #expect(desk.report?.fit.holdoutAccuracy == nil && desk.report?.fit.forecasts.isEmpty == false && desk.fitted.count == 3)
        }
        let report = try #require(desk.report), content = SeriesCards(report: report), file = LoadedFile(name: "Some data.csv", columns: variables.map(\.column), saved: [], isExample: false)
        for plot in content.cards(SeriesView()).compactMap(\.plot) + content.plots.map(\.0.plot) {
            #expect(!plot.panels.isEmpty && (plot.x + plot.y).allSatisfy(\.isFinite) && plot.x[0] < plot.x[1] && plot.y[0] < plot.y[1])
        }
        let again = ModelDesk()
        again.take(LoadedFile(try SavedModels(SavedModels(desk.entries(onlyResult: true), of: file).encoded())).saved)
        #expect(again.presented == 1 && again.report?.fit.estimates.map(\.value) == report.fit.estimates.map(\.value) && again.report?.sentences == report.sentences)
    }

    @Test @ScreenActor func beforeAndAfterHasEveryMethod() throws {
        let sheet = ExampleSheet.junctions(), variables = try variables(sheet), desk = StudyDesk(), columns = variables.map(\.column)
        desk.reset(StudyChoice(sheet, variables))
        var ratios: [Double] = []
        for (field, value) in [("source", "before"), ("source", "others"), ("method", "comparison"), ("method", "totals")] {
            desk.set(field, value, variables)
            let fields = StudyStateView(desk, variables) { BeforeAfterForm.starts($0.column) }.form.flatMap(\.fields)
            for f in fields where f.kind == .choice { #expect(f.options.contains { $0.id == f.value }, "\(f.id)") }
            // Setting each choice to what it is changes nothing.
            let before = desk.choice
            for f in fields where [.choice, .toggle, .radio, .number].contains(f.kind) { desk.set(f.id, f.value, variables) }
            #expect(desk.choice == before)
            let form = try #require(desk.choice.form(variables)), study = try CountStudy(form, columns: columns), view = StudyResultView(study, showsAllUnits: false)
            #expect(view.canSave && view.cards.count >= 4 && view.cards.contains { $0.plot != nil } && !study.tables.isEmpty)
            desk.keep(study, desk.version)
            #expect(desk.study(form) != nil)
            ratios.append(study.effect.ratio)
        }
        #expect(Set(ratios).count == 4)
        desk.kindsChanged(variables)
        #expect(desk.study(desk.choice.form(variables)!) == nil)
        desk.set("outcome", "", variables)
        #expect(desk.choice.missing != nil)
    }

    @Test func comparedGroupsSwap() throws {
        let variables = try variables(ExampleSheet(test: .welchT)), columns = variables.map(\.column)
        var choice = HypothesisTest.welchT.exampleChoice(columns)
        func shown(_ id: String) -> String { TestStateView(choice, variables, isChoosing: false).form[0].fields.first { $0.id == id }!.value }
        let before = (shown("firstGroup"), shown("secondGroup"))
        #expect(before.0 != before.1)
        choice.set("firstGroup", before.1, variables)
        #expect(shown("firstGroup") == before.1 && shown("secondGroup") == before.0)
    }

    @Test func orderedGroupsMove() throws {
        let variables = try variables(ExampleSheet(test: .jonckheere))
        var choice = HypothesisTest.jonckheere.exampleChoice(variables.map(\.column))
        func order() -> [String] { TestStateView(choice, variables, isChoosing: false).form[0].fields.first { $0.kind == .order }!.options.map(\.id) }
        let before = order()
        choice.set("order", "0,1", variables)
        #expect(Array(order().prefix(2)) == [before[1], before[0]])
        choice.set("order", "0,-1", variables)
        #expect(Array(order().prefix(2)) == [before[1], before[0]])
    }
    #endif

    #if os(Windows)
    /// Every page of Help has its parts, leads only to pages that exist, and says nothing that is only true on a Mac.
    @Test func helpFitsWindows() throws {
        #expect(HelpDestination.all.count == HelpTopic.allCases.count + Guide.all.count + HypothesisTest.allCases.count + PlotKind.allCases.count + SeriesKind.allCases.count)
        let listed = HelpListView().sections.flatMap { $0.groups.flatMap(\.pages) }.map(\.id)
        #expect(Set(listed) == Set(HelpDestination.all.map(\.name)) && listed.count == Set(listed).count)
        var words = ""
        for page in HelpDestination.all {
            let view = HelpPageView(page)
            #expect(HelpDestination(name: view.id) == page && !view.title.isEmpty && !view.blocks.isEmpty, "\(page.name)")
            #expect((page.example == nil) == (view.exampleName.isEmpty), "\(page.name)")
            for block in view.blocks {
                if block.kind == .links || block.kind == .pages { #expect(block.rows.allSatisfy { HelpDestination(name: $0[0]) != nil }) }
                words += block.text + "\n" + block.rows.joined().joined(separator: "\n") + "\n"
            }
        }
        for word in WindowsWords.all {
            #expect(!words.contains(word.mac), "\(word.mac)")
            #expect(words.contains(word.windows), "\(word.windows)")
        }
        for word in ["⌘", "Mac ", "Mac.", "toolbar", "**+**"] { #expect(!words.contains(word), "\(word)") }
        #expect(!HelpMatchView.all("holt-winters").isEmpty && HelpMatchView.all("nothing like this").isEmpty)
    }
    #endif

    @Test(arguments: SeriesKind.allCases) func everySeriesExampleIsComplete(_ kind: SeriesKind) throws {
        let columns = try kind.sheet.data, draft = kind.exampleDraft(columns), choice = try #require(draft.choice)
        #expect(draft.specifications(try SeriesData(choice, columns: columns)) != nil)
    }

    /// Text with numbers in it reads the same as on a Mac.
    @Test func textWithValues() {
        let inner: LocalizedStringResource = "inner"
        #expect(String(localized: "a \(3) b \(inner)") == "a 3 b inner")
        #expect(String(localized: "\(0.5, format: .number.precision(.fractionLength(2)))") == "0.50")
    }
}
