# Windows parity checklist

Generated from the source of the Mac app, version 0.11.1. One box for each control, tooltip, shortcut, card, plot, dialog and Help entry, and for each choice that the engine offers. A box is ticked only when the Windows app does the same and it was checked. The plan is in [PLAN.md](PLAN.md).

**896 boxes, 892 ticked.** The last ones were ticked after each of the 1,488 labels, tooltips and messages in the Mac screens of version 0.11.1 was searched for in the Windows app and the shared code, and the few differences were looked at one by one.

## What can be chosen

### Screens (10)

- [x] `data`
- [x] `types`
- [x] `statistics`
- [x] `distributions`
- [x] `tests`
- [x] `beforeAfter`
- [x] `visualize`
- [x] `model`
- [x] `results`
- [x] `fitted`

### Outcome types (6)

- [x] `continuous`
- [x] `yesNo`
- [x] `count`
- [x] `ordered`
- [x] `unordered`
- [x] `duration`

### Model families (21)

- [x] `linear`
- [x] `mixed`
- [x] `logit`
- [x] `probit`
- [x] `poisson`
- [x] `negativeBinomial`
- [x] `poissonLindley`
- [x] `negativeBinomialLindley`
- [x] `zeroInflatedPoisson`
- [x] `zeroInflatedNegativeBinomial`
- [x] `cmp`
- [x] `heterogeneousCMP`
- [x] `orderedLogit`
- [x] `orderedProbit`
- [x] `multinomial`
- [x] `multinomialProbit`
- [x] `exponential`
- [x] `weibull`
- [x] `logNormal`
- [x] `logLogistic`
- [x] `cox`

### Time series models (15)

- [x] `arima`
- [x] `smoothing`
- [x] `best`
- [x] `structural`
- [x] `interrupted`
- [x] `relatedErrors`
- [x] `neweyWest`
- [x] `ardl`
- [x] `errorCorrection`
- [x] `vector`
- [x] `vectorCorrection`
- [x] `volatility`
- [x] `regimes`
- [x] `threshold`
- [x] `counts`

### Hypothesis tests (77)

- [x] `oneSampleZ`
- [x] `oneSampleT`
- [x] `oneSampleEquivalence`
- [x] `signedRank`
- [x] `signTest`
- [x] `oneProportion`
- [x] `binomial`
- [x] `goodnessOfFit`
- [x] `oneVariance`
- [x] `oneRate`
- [x] `twoSampleZ`
- [x] `pooledT`
- [x] `welchT`
- [x] `twoSampleEquivalence`
- [x] `mannWhitney`
- [x] `brunnerMunzel`
- [x] `twoSampleKS`
- [x] `pairedT`
- [x] `pairedEquivalence`
- [x] `pairedSignedRank`
- [x] `pairedSign`
- [x] `twoProportions`
- [x] `mcNemar`
- [x] `twoVariances`
- [x] `ansariBradley`
- [x] `moodScale`
- [x] `twoRates`
- [x] `anova`
- [x] `welchAnova`
- [x] `twoWayAnova`
- [x] `kruskalWallis`
- [x] `medianTest`
- [x] `jonckheere`
- [x] `repeatedAnova`
- [x] `friedman`
- [x] `quade`
- [x] `page`
- [x] `severalProportions`
- [x] `proportionTrend`
- [x] `cochranQ`
- [x] `levene`
- [x] `brownForsythe`
- [x] `bartlett`
- [x] `fligner`
- [x] `pearson`
- [x] `partialCorrelation`
- [x] `spearman`
- [x] `kendall`
- [x] `chiSquared`
- [x] `gTest`
- [x] `fisherExact`
- [x] `cramersV`
- [x] `theilsU`
- [x] `mantelHaenszel`
- [x] `kappa`
- [x] `shapiroWilk`
- [x] `andersonDarling`
- [x] `lilliefors`
- [x] `dagostino`
- [x] `jarqueBera`
- [x] `dickeyFuller`
- [x] `phillipsPerron`
- [x] `kpss`
- [x] `mannKendall`
- [x] `pettitt`
- [x] `runs`
- [x] `ljungBox`
- [x] `durbinWatson`
- [x] `archEffect`
- [x] `granger`
- [x] `cointegration`
- [x] `hotellingOne`
- [x] `hotellingTwo`
- [x] `manova`
- [x] `boxM`
- [x] `bartlettSphericity`
- [x] `logRank`

### Distributions (55)

- [x] `normal`
- [x] `studentT`
- [x] `logistic`
- [x] `laplace`
- [x] `cauchy`
- [x] `gumbelMaximum`
- [x] `gumbelMinimum`
- [x] `generalizedExtremeValue`
- [x] `skewNormal`
- [x] `uniform`
- [x] `johnsonSU`
- [x] `hyperbolicSecant`
- [x] `asymmetricLaplace`
- [x] `exponentiallyModifiedNormal`
- [x] `generalizedLogistic`
- [x] `exponential`
- [x] `gamma`
- [x] `weibull`
- [x] `lognormal`
- [x] `logLogistic`
- [x] `inverseGaussian`
- [x] `rayleigh`
- [x] `pareto`
- [x] `burr`
- [x] `halfNormal`
- [x] `maxwell`
- [x] `dagum`
- [x] `generalizedGamma`
- [x] `inverseGamma`
- [x] `frechet`
- [x] `nakagami`
- [x] `birnbaumSaunders`
- [x] `gompertz`
- [x] `exponentiatedWeibull`
- [x] `levy`
- [x] `chiSquared`
- [x] `generalizedPareto`
- [x] `foldedNormal`
- [x] `halfCauchy`
- [x] `halfLogistic`
- [x] `pearsonVI`
- [x] `beta`
- [x] `kumaraswamy`
- [x] `logitNormal`
- [x] `poisson`
- [x] `negativeBinomial`
- [x] `geometric`
- [x] `binomial`
- [x] `zeroInflatedPoisson`
- [x] `zeroInflatedNegativeBinomial`
- [x] `logarithmic`
- [x] `zeta`
- [x] `yuleSimon`
- [x] `zeroTruncatedPoisson`
- [x] `discreteUniform`

### Plots (18)

- [x] `histogram`
- [x] `density`
- [x] `cumulative`
- [x] `quantiles`
- [x] `box`
- [x] `violin`
- [x] `strip`
- [x] `means`
- [x] `bar`
- [x] `pie`
- [x] `scatter`
- [x] `bubble`
- [x] `line`
- [x] `heatmap`
- [x] `correlation`
- [x] `cramersV`
- [x] `theilsU`
- [x] `timeSeries`

### Color palettes (4)

- [x] `standard`
- [x] `colorBlind`
- [x] `muted`
- [x] `gray`

### Help topics (10)

- [x] `start`
- [x] `data`
- [x] `distributions`
- [x] `plots`
- [x] `tests`
- [x] `beforeAfter`
- [x] `series`
- [x] `models`
- [x] `results`
- [x] `otherSoftware`

### Distributions of random parameters (5)

- [x] `normal`
- [x] `uniform`
- [x] `triangular`
- [x] `lognormal`
- [x] `negativeLognormal`

### Result sections (5)

- [x] `coefficients`
- [x] `tests`
- [x] `effects`
- [x] `plots`
- [x] `prediction`

## Window, menus and app state

### [OpenAnalysisStudioApp.swift](../App/OpenAnalysisStudio/OpenAnalysisStudioApp.swift) (39 lines, 5 items)

- [x] 17: `Button("Open Data File or Saved Models…") { model.isChoosingFile = true }`
- [x] 18: `.keyboardShortcut("o")`
- [x] 19: `Button("Save Fitted Models…") { model.save(model.fitted) }`
- [x] 20: `.keyboardShortcut("s")`
- [x] 22: `Button("Remove Data", action: model.askToRemoveData)`

### [ContentView.swift](../App/OpenAnalysisStudio/ContentView.swift) (174 lines, 14 items)

- [x] 74: `Button { openWindow(id: AboutWindow.id) } label: {`
- [x] 79: `.help("Version, developer, license and citation")`
- [x] 95: `.badge(step == .fitted ? model.fitted.count : 0)`
- [x] 125: `Button("Help", systemImage: "questionmark.circle") {`
- [x] 130: `.help("Open Help for this screen")`
- [x] 133: `.fileImporter(isPresented: $model.isChoosingFile, allowedContentTypes: [.xlsx, .commaSeparatedText, .tabSeparatedText, .plainText, .savedModels]) { result in`
- [x] 139: `.confirmationDialog("Remove the data?", isPresented: $model.isConfirmingRemoval) {`
- [x] 140: `Button("Remove Data", role: .destructive, action: model.removeData)`
- [x] 144: `.confirmationDialog("Open the example in place of your data?", isPresented: Binding($model.pendingExample), presenting: model.pendingExample) { example in`
- [x] 145: `if !model.fitted.isEmpty { Button("Save Fitted Models First…") { model.saveModels(thenOpen: example) } }`
- [x] 146: `Button("Open Example") { model.openExample(example) }`
- [x] 147: `Button("Cancel", role: .cancel) {}`
- [x] 152: `.alert("The file could not be opened", isPresented: Binding($model.errorMessage)) {`
- [x] 156: `.alert("The models could not be saved", isPresented: Binding($model.saveError)) {`

### [AppModel.swift](../App/OpenAnalysisStudio/AppModel.swift) (520 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [AboutWindow.swift](../App/OpenAnalysisStudio/AboutWindow.swift) (72 lines, 3 items)

- [x] 32: `Link("Website", destination: URL(string: "https://www.rahulraoniar.com/software/open-analysis-studio/")!)`
- [x] 33: `Link("Source code", destination: Self.sourceCode)`
- [x] 70: `Button("About Open Analysis Studio") { openWindow(id: AboutWindow.id) }`

## Data, Data Types, Descriptive Statistics

### [DataScreen.swift](../App/OpenAnalysisStudio/DataScreen.swift) (184 lines, 13 items)

- [x] 19: `ProgressView("Reading the file…")`
- [ ] 33: `.dropDestination(for: URL.self) { urls, _ in` *Built, not tried by hand yet.*
- [x] 42: `Picker("Worksheet", selection: Binding(get: { sheet }, set: model.select)) {`
- [x] 68: `Button("Choose File…", action: choose)`
- [x] 77: `Button("Fit a Model", systemImage: "function") { tryExample(.model(.model(.linear))) }`
- [x] 78: `Button("Run a Test", systemImage: "checkmark.seal") { tryExample(.test(.welchT)) }`
- [x] 79: `Button("Draw a Plot", systemImage: "chart.xyaxis.line") { tryExample(.plot(.scatter)) }`
- [x] 80: `Button("Forecast a Series", systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90") { tryExample(.series(.arima)) }`
- [x] 113: `Button("Change File…", systemImage: "folder", action: change)`
- [x] 114: `.help("Open another data file in place of this one")`
- [x] 115: `Button("Remove", systemImage: "trash", action: remove)`
- [x] 116: `.help("Clear the data from the app. The file on your Mac is not changed.")`
- [x] 182: `.accessibilityLabel(isMissing ? Text("Missing") : Text(text))`

### [DataTypesScreen.swift](../App/OpenAnalysisStudio/DataTypesScreen.swift) (168 lines, 8 items)

- [x] 35: `ContentUnavailableView {`
- [x] 40: `Button("Go to Data") { model.step = .data }`
- [x] 61: `.help(column.name)`
- [x] 63: `KindPicker(kind: column.kind, allowed: column.allowedKinds, name: column.name, setKind: setKind)`
- [x] 82: `Button("Changed by you. Reset to \(Text(column.detectedKind.title))") { setKind(column.detectedKind) }`
- [x] 100: `Picker("Type of \(name)", selection: Binding(get: { kind }, set: setKind)) {`
- [x] 119: `.accessibilityLabel(bar.label.isEmpty ? "Bin \(bar.id + 1)" : bar.label)`
- [x] 120: `.accessibilityValue("\(bar.count.formatted()) rows")`

### [StatisticsScreen.swift](../App/OpenAnalysisStudio/StatisticsScreen.swift) (132 lines, 3 items)

- [x] 44: `Card(title: "Numeric variables") {`
- [x] 71: `Card(title: "\(variable.column.name)") {`
- [x] 126: `Card(title: "Dates") {`

## Distribution Fitter

### [DistributionScreen.swift](../App/OpenAnalysisStudio/DistributionScreen.swift) (332 lines, 28 items)

- [x] 22: `Card(title: "Result", symbol: "info", tint: .gray) { Label { Text(problem) } icon: { Image(systemName: "info.circle") }.foregroundStyle(.secondary) }`
- [x] 35: `ReportMenu(name: String(localized: "Distributions of \(report.name)"), isExample: file.isExample) { ReportDocument(fitter, plots) } tables: { fitter.tables }`
- [x] 47: `Card(title: "In plain words", symbol: "text.quote", tint: .blue) {`
- [x] 57: `if let plots { DistributionPlotCards(plots: plots, name: report.name, title: fit.kind.title) } else { ProgressView().frame(maxWidth: .infinity) }`
- [x] 66: `Card(title: "Not fitted", symbol: "minus.circle", tint: .gray) {`
- [x] 89: `Card(title: "Choose the values and the distributions", symbol: "slider.horizontal.3", tint: .indigo) {`
- [x] 96: `Picker("Variable", selection: Binding { fitter.choice.variable } set: { (fitter.choice.variable, fitter.choice.areCounts) = ($0, nil) }) {`
- [x] 107: `Picker("The values are", selection: Binding { areCounts } set: { fitter.choice.areCounts = $0 }) {`
- [x] 119: `Picker("Compare", selection: $fitter.choice.scope) { ForEach(DistributionFitter.Scope.allCases, id: \.self) { Text($0.title) } }`
- [x] 129: `Button("Fit Distributions") { if let column { fitter.fit(column) } }`
- [x] 133: `ProgressView().controlSize(.small)`
- [x] 134: `Button("Stop", action: fitter.stop)`
- [x] 145: `Button(isComplete ? "None" : "All") { if isComplete { fitter.choice.custom.subtract(kinds) } else { fitter.choice.custom.formUnion(kinds) } }.buttonStyle(.link)`
- [x] 150: `Button { if isChosen { fitter.choice.custom.remove(kind) } else { fitter.choice.custom.insert(kind) } } label: {`
- [x] 160: `.help(Text(kind.use))`
- [x] 177: `Card(title: "Ranking", symbol: "list.number", tint: .green, headingMargin: 110) {`
- [x] 180: `Picker("Rank by", selection: $fitter.criterion) {`
- [x] 216: `Button { fitter.shown = fit.kind } label: {`
- [x] 219: `if top.contains(fit.kind) { Text("★").foregroundStyle(.orange).accessibilityLabel("Within 2 units of the best") }`
- [x] 248: `case .running: ProgressView().controlSize(.mini)`
- [x] 250: `case .failed: Text("–").help("Too few of the simulated samples could be used.")`
- [x] 251: `case nil: Button("Calculate") { fitter.simulate([fit.kind]) }.buttonStyle(.link)`
- [x] 262: `Card(title: "\(Text(fit.kind.title))", symbol: "function", tint: .cyan) {`
- [x] 291: `PlotCard(title: "Observed and fitted counts", fileName: String(localized: "\(title), counts of \(name)"), plot: CountPlot(shares: plots.counts)) { hidden }`
- [x] 293: `PlotCard(title: "Histogram and fitted densities", fileName: String(localized: "\(title), density of \(name)"), plot: DensityPlot(data: plots, name: name)) {`
- [x] 297: `PlotCard(title: "Q–Q plot", fileName: String(localized: "\(title), Q–Q plot of \(name)"), plot: AgreementPlot(points: plots.quantiles, x: "Quantile of the distribution", …`
- [x] 301: `PlotCard(title: "P–P plot", fileName: String(localized: "\(title), P–P plot of \(name)"), plot: AgreementPlot(points: plots.probabilities, x: "Fitted probability", y: "Ob…`
- [x] 304: `PlotCard(title: "Cumulative distribution", fileName: String(localized: "\(title), cumulative distribution of \(name)"), plot: CumulativePlot(data: plots, name: name)) { E…`

### [DistributionFitter.swift](../App/OpenAnalysisStudio/DistributionFitter.swift) (203 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [DistributionInfo.swift](../App/OpenAnalysisStudio/DistributionInfo.swift) (195 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [DistributionPlot.swift](../App/OpenAnalysisStudio/DistributionPlot.swift) (66 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [DistributionPlots.swift](../App/OpenAnalysisStudio/DistributionPlots.swift) (131 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

## Hypothesis Tests

### [TestScreen.swift](../App/OpenAnalysisStudio/TestScreen.swift) (609 lines, 32 items)

- [x] 36: `Card(title: "Result", symbol: "info", tint: .gray) { Label(problem.message, systemImage: "info.circle").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical:…`
- [x] 37: `case nil: ProgressView().frame(maxWidth: .infinity)`
- [x] 48: `ToolbarItem { ReportMenu(name: report.title, isExample: file.isExample) { ReportDocument(report) } tables: { report.tables } }`
- [x] 94: `Card(title: "Test", symbol: "checkmark.seal", tint: test.family.color) {`
- [x] 99: `Button("Change") {`
- [x] 109: `Card(title: "Choose a test", symbol: "checkmark.seal", tint: family.color) {`
- [x] 130: `return Button { family = f } label: {`
- [x] 144: `return Button {`
- [x] 161: `.help(Text(t.info.use))`
- [x] 178: `Card(title: "\(Text(info.title))", symbol: "slider.horizontal.3", tint: .indigo) {`
- [x] 186: `ForEach(test.counterparts) { other in Button { open(other) } label: { Text(other.info.title) }.buttonStyle(.link) }`
- [x] 189: `Button("Guide", systemImage: "questionmark.circle", action: showHelp).buttonStyle(.borderless)`
- [x] 211: `Picker("Data are in", selection: $choice.isInTwoColumns) {`
- [x] 290: `Picker("Order by", selection: $choice.time) {`
- [x] 302: `Picker(title, selection: selection) {`
- [x] 317: `Button {`
- [x] 343: `Picker(title, selection: Binding { choice.level.flatMap { names.contains($0) ? $0 : nil } ?? names.last! } set: { choice.level = $0 }) { ForEach(names, id: \.self) { Text…`
- [x] 357: `Picker("First group", selection: Binding { first } set: { (choice.firstGroup, choice.secondGroup) = ($0, $0 == second ? first : second) }) { ForEach(names, id: \.self) { …`
- [x] 359: `Picker("Second group", selection: Binding { second } set: { (choice.firstGroup, choice.secondGroup) = ($0 == first ? second : first, $0) }) { ForEach(names, id: \.self) {…`
- [x] 375: `Button("Move Up", systemImage: "chevron.up") { move(all, i, -1) }.disabled(i == 0)`
- [x] 376: `Button("Move Down", systemImage: "chevron.down") { move(all, i, 1) }.disabled(i == all.count - 1)`
- [x] 395: `Toggle("Equal", isOn: Binding { choice.shares.isEmpty } set: { choice.shares = $0 ? [:] : Dictionary(uniqueKeysWithValues: names.map { ($0, 1) }) })`
- [x] 424: `Picker("Steady around", selection: $choice.hasTrend) {`
- [x] 432: `GridRow { Text("Lags"); Stepper("\(choice.lags ?? usual)", value: Binding { choice.lags ?? usual } set: { choice.lags = $0 }, in: 1...100).fixedSize() }`
- [x] 437: `Toggle("Automatic", isOn: Binding { choice.lags == nil } set: { choice.lags = $0 ? nil : 1 })`
- [x] 438: `if let lags = choice.lags { Stepper("\(lags)", value: Binding { lags } set: { choice.lags = $0 }, in: 0...100).fixedSize() }`
- [x] 445: `Picker("Alternative", selection: $choice.alternative) { ForEach(Alternative.allCases, id: \.self) { Text($0.title) } }.labelsHidden().fixedSize()`
- [x] 451: `Picker("Confidence level", selection: $choice.confidence) { ForEach([0.9, 0.95, 0.99], id: \.self) { Text($0, format: .percent) } }.labelsHidden().fixedSize()`
- [x] 462: `TextField("Value", value: $value, format: .number.grouping(.never), prompt: Text(prompt)).labelsHidden().textFieldStyle(.roundedBorder).frame(width: 150)`
- [x] 473: `Card(title: "In plain words", symbol: "text.quote", tint: isClear ? .orange : .gray) {`
- [x] 479: `Button(isCopied ? "Copied" : "Copy Summary", systemImage: isCopied ? "checkmark" : "doc.on.doc") {`
- [x] 492: `Card(title: "\(shown.table.title)", symbol: "tablecells", tint: .cyan) {`

### [TestInfo.swift](../App/OpenAnalysisStudio/TestInfo.swift) (241 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [TestReport.swift](../App/OpenAnalysisStudio/TestReport.swift) (139 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [TestGuide.swift](../App/OpenAnalysisStudio/TestGuide.swift) (258 lines, 5 items)

- [x] 15: `Button { open(kind) } label: { Label { Text(kind.title) } icon: { Image(systemName: kind.symbol) }.fontWeight(.medium) }.buttonStyle(.link).fixedSize()`
- [x] 57: `ForEach(test.counterparts) { other in Button { open(other) } label: { Text(other.info.title) }.buttonStyle(.link) }`
- [x] 66: `Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }.buttonStyle(.plain).help("Click to see the whole sheet").accessibilityLabel("View the whole examp…`
- [x] 68: `Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }`
- [x] 69: `ExampleSaveMenu(sheet: sheet)`

## Before and After

### [CountStudyScreen.swift](../App/OpenAnalysisStudio/CountStudyScreen.swift) (518 lines, 35 items)

- [x] 129: `case nil: ProgressView().frame(maxWidth: .infinity)`
- [x] 141: `ToolbarItem { ReportMenu(name: study.title, isExample: file.isExample) { ReportDocument(study) } tables: { study.tables } }`
- [x] 161: `Card(title: "Result", symbol: "info", tint: .gray) { Label(text, systemImage: "info.circle").foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }`
- [x] 187: `Card(title: "Choose a method", symbol: "arrow.left.arrow.right.square", tint: .indigo) {`
- [x] 191: `Button { model.study.method = method } label: {`
- [x] 202: `Button("a Measurement") { model.openDifferences(.linear) }`
- [x] 203: `Button("Yes or No") { model.openDifferences(.logit) }`
- [x] 204: `Button("a Count") { model.openDifferences(.poisson) }`
- [x] 210: `Button("Open in Model", action: model.openInterruptedSeries).fixedSize()`
- [x] 240: `Card(title: "\(Text(choice.method.title))", symbol: "slider.horizontal.3", tint: .indigo) {`
- [x] 241: `RolePicker(title: "Counts", none: "Choose…", variables: variables.filter(StudyChoice.isNumber), selection: choice.outcome) { choice.set(\.outcome, $0) }`
- [x] 244: `RolePicker(title: "Unit", none: choice.method == .empiricalBayes ? "Choose…" : "None: take all rows of a group together", variables: variables.filter(ModelDraft.canBeClus…`
- [x] 247: `RolePicker(title: "Exposure (optional)", none: "None: every row covers the same", variables: variables.filter(StudyChoice.isNumber), selection: choice.exposure) { choice.…`
- [x] 252: `Card(title: "Limits", symbol: "slider.horizontal.3", tint: .gray) {`
- [x] 253: `Picker("Confidence", selection: $choice.confidence) { ForEach([0.9, 0.95, 0.99], id: \.self) { Text($0.formatted(.percent)).tag($0) } }.pickerStyle(.segmented).fixedSize(…`
- [x] 254: `Picker("Limits of the ratio", selection: $choice.limits) {`
- [x] 259: `Picker("Variance formula", selection: $choice.variance) {`
- [x] 269: `RolePicker(title: "Which units get the intervention", none: canBeAll ? "None: all of them" : "Choose…", variables: variables.filter(StudyChoice.isTwoValued), selection: c…`
- [x] 271: `Picker("They have the value", selection: $choice.treated) { ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) } }.pickerStyle(.segmented).fixe…`
- [x] 277: `RolePicker(title: "Time", none: "Choose…", variables: variables.filter(BeforeAfterChoice.canBeTime), selection: choice.time) { choice.set(\.time, $0) }`
- [x] 280: `Picker("After the start when the value is", selection: $choice.after) { ForEach(variables[id].column.levels, id: \.self) { Text($0).tag(Optional($0)) } }.pickerStyle(.seg…`
- [x] 281: `} else { StartPicker(column: variables[id].column, start: $choice.start) }`
- [x] 286: `Card(title: "What is usual for such units", symbol: "function", tint: .teal) {`
- [x] 287: `Picker("Expected numbers", selection: $choice.source) {`
- [x] 294: `RolePicker(title: "Expected number in each row", none: "Choose…", variables: variables.filter(StudyChoice.isNumber), selection: choice.expected) { choice.set(\.expected, …`
- [x] 296: `TextField("Overdispersion α", value: $choice.alpha, format: .number.precision(.fractionLength(0...8))).textFieldStyle(.roundedBorder).frame(width: 220)`
- [x] 297: `RolePicker(title: "α is for one unit of (optional)", none: "None: the same for every unit", variables: variables.filter(StudyChoice.isNumber), selection: choice.length) {…`
- [x] 311: `if choice.source == .others { Toggle("A level for every period, instead of one before and one after", isOn: $choice.hasPeriodLevels) }`
- [x] 312: `Toggle("Include the error of this model in the limits (recommended)", isOn: $choice.hasModelError)`
- [x] 442: `Card(title: "Effect of the intervention") {`
- [x] 456: `PlotCard(title: "Over time", fileName: String(localized: "Before and after"), plot: CountStudyPlot(study: study)) {`
- [x] 460: `Card(title: "Numbers behind it") {`
- [x] 465: `Card(title: "\(study.modelTitle)") {`
- [x] 476: `return Card(title: "Units with the intervention") {`
- [x] 481: `if study.units.count > Self.most { Button(showsAll ? "Show Fewer" : "Show All \(study.units.count) Units") { showsAll.toggle() } }`

### [BeforeAfterCards.swift](../App/OpenAnalysisStudio/BeforeAfterCards.swift) (265 lines, 14 items)

- [x] 16: `Card(title: "Before and after with a comparison group (optional)") {`
- [x] 21: `Toggle("Estimate the effect of an intervention", isOn: Binding { draft.chosenComparison != nil } set: { draft.setComparison($0 ? BeforeAfterChoice() : nil) })`
- [x] 29: `RolePicker(title: "Which units get it", none: "Choose…", variables: free { $0.column.kind == .binary }, selection: choice.group) { v in`
- [x] 34: `Picker("Gets it when the value is", selection: Binding { choice.treated } set: { value in change { $0.treated = value } }) {`
- [x] 41: `RolePicker(title: "Time", none: "Choose…", variables: free(BeforeAfterChoice.canBeTime), selection: choice.time) { v in`
- [x] 46: `Picker("After the start when the value is", selection: Binding { choice.after } set: { value in change { $0.after = value } }) {`
- [x] 52: `StartPicker(column: variables[id].column, start: Binding { choice.start } set: { value in change { $0.start = value } })`
- [x] 55: `RolePicker(title: "Unit", none: "None: every row is another unit", variables: free(ModelDraft.canBeCluster), selection: choice.unit) { v in change { $0.unit = v?.id } }`
- [x] 57: `Toggle("A level for every period, instead of one before and one after", isOn: Binding { choice.hasPeriodLevels } set: { value in change { $0.hasPeriodLevels = value } })`
- [x] 59: `Toggle("A level for every unit, instead of one for each group", isOn: Binding { choice.hasUnitLevels } set: { value in change { $0.hasUnitLevels = value } })`
- [x] 97: `Picker("First time with it", selection: $start) {`
- [x] 200: `Card(title: "Effect of the intervention") {`
- [x] 215: `PlotCard(title: "Both groups over time", fileName: String(localized: "Before and after"), plot: BeforeAfterPlot(result: result, outcome: result.outcomeTitle(fit))) {`
- [x] 219: `Card(title: "Averages before and after") {`

## Visualize and all plots

### [VisualizeScreen.swift](../App/OpenAnalysisStudio/VisualizeScreen.swift) (297 lines, 42 items)

- [x] 24: `Card(title: "Plot", symbol: "chart.bar", tint: .gray) { Text(problem).foregroundStyle(.secondary) }`
- [x] 26: `PlotCard(title: "Plot", fileName: name(file.variables), plot: DataPlot(content: content, design: model.plot), symbol: model.plot.kind.symbol, tint: .indigo) {`
- [x] 31: `ProgressView().frame(maxWidth: .infinity, minHeight: 300)`
- [x] 70: `Card(title: "Kind of plot", symbol: "chart.xyaxis.line", tint: design.kind.purpose.color) {`
- [x] 109: `return Button { design.use(kind, variables) } label: {`
- [x] 120: `.help(Text(kind.use))`
- [x] 159: `Picker(selection: $design[role]) {`
- [x] 169: `Section { Button("Reset Style and Axes") { reset() } }`
- [x] 181: `Toggle(isOn: Binding {`
- [x] 194: `Toggle("Choose bins automatically", isOn: Binding { design.bins == nil } set: { design.bins = $0 ? nil : 20 })`
- [x] 195: `if let bins = design.bins { Stepper("Bins: \(bins)", value: Binding { bins } set: { design.bins = $0 }, in: 1...PlotContent.mostBins) }`
- [x] 198: `Picker("Show", selection: $design.measure) {`
- [x] 205: `Picker("Bars", selection: $design.arrangement) {`
- [x] 211: `Picker("Trend", selection: $design.trend) {`
- [x] 219: `Picker("Group by", selection: $design.period) {`
- [x] 230: `Picker("Show", selection: $design.timeMeasure) {`
- [x] 236: `Stepper(design.movingAverage > 1 ? "Moving average: \(design.movingAverage)" : "Moving average: none", value: $design.movingAverage, in: 1...60)`
- [x] 237: `.help("The mean of each point and the ones before it, to show the trend behind the ups and downs")`
- [x] 240: `Picker("Correlation", selection: $design.usesRanks) {`
- [x] 245: `if [.box, .violin, .line, .timeSeries].contains(kind) { Toggle("Show points", isOn: $design.showsPoints) }`
- [x] 247: `Picker("Bar labels", selection: $design.barLabel) { ForEach(PlotDesign.BarLabel.allCases, id: \.self) { Text($0.title).tag($0) } }`
- [x] 249: `Picker("Label position", selection: $design.barLabelPlace) { ForEach(PlotDesign.BarLabelPlace.allCases, id: \.self) { Text($0.title).tag($0) } }`
- [x] 252: `if [.pie, .heatmap].contains(kind) || kind.isMatrix { Toggle("Show numbers", isOn: $design.showsValues) }`
- [x] 253: `if kind.hasGroupsOnAxis { Toggle("Most frequent first", isOn: $design.isSorted) }`
- [x] 254: `if kind.hasGroupsOnAxis || kind == .histogram { Toggle("Horizontal", isOn: $design.isHorizontal) }`
- [x] 255: `Toggle("Show values on hover", isOn: $design.showsHover)`
- [x] 256: `.help("Point at the plot to see its values, click to keep them, and drag to sum up a part of it. Saved images do not show this.")`
- [x] 257: `TextField("Title", text: $design.title, prompt: Text("None"))`
- [x] 261: `TextField("X label", text: $design.xLabel, prompt: Text("Automatic"))`
- [x] 262: `TextField("Y label", text: $design.yLabel, prompt: Text("Automatic"))`
- [x] 265: `if [.scatter, .bubble, .line].contains(design.kind) { Toggle("Logarithmic X", isOn: $design.xIsLogarithmic) }`
- [x] 266: `if design.kind.allowsLogarithm { Toggle("Logarithmic Y", isOn: $design.yIsLogarithmic) }`
- [x] 267: `Toggle("Grid lines", isOn: $design.showsGrid)`
- [x] 273: `TextField("Lowest", value: low, format: .number, prompt: Text("Auto")).labelsHidden()`
- [x] 275: `TextField("Highest", value: high, format: .number, prompt: Text("Auto")).labelsHidden()`
- [x] 282: `Picker("Colors", selection: $design.palette) { ForEach(PlotPalette.allCases, id: \.self) { Text($0.title).tag($0) } }`
- [x] 283: `if !usesSeries { ColorPicker("Color", selection: Binding { design.color ?? design.palette.color(0) } set: { design.color = $0 }, supportsOpacity: false) }`
- [x] 284: `LabeledContent("Opacity") { Slider(value: $design.opacity, in: 0.1...1) }`
- [x] 285: `if kind.hasPoints || design.showsPoints { LabeledContent("Point size") { Slider(value: $design.pointSize, in: 4...150) } }`
- [x] 286: `if kind.hasLines { LabeledContent("Line width") { Slider(value: $design.lineWidth, in: 0.5...6) } }`
- [x] 287: `if usesSeries { Toggle("Legend", isOn: $design.showsLegend) }`
- [x] 288: `LabeledContent("Height") { Slider(value: $design.height, in: 240...900) }`

### [PlotDesign.swift](../App/OpenAnalysisStudio/PlotDesign.swift) (317 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [PlotContent.swift](../App/OpenAnalysisStudio/PlotContent.swift) (620 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [DataPlot.swift](../App/OpenAnalysisStudio/DataPlot.swift) (268 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [PlotHover.swift](../App/OpenAnalysisStudio/PlotHover.swift) (234 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [PlotExport.swift](../App/OpenAnalysisStudio/PlotExport.swift) (313 lines, 24 items)

- [x] 175: `@AppStorage("plotWidth") private var width = PlotOptions().width`
- [x] 176: `@AppStorage("plotHeight") private var height = PlotOptions().height`
- [x] 177: `@AppStorage("plotResolution") private var resolution = 300.0`
- [x] 178: `@AppStorage("plotTextScale") private var textScale = 1.0`
- [x] 179: `@AppStorage("plotLabelSize") private var labelSize = PlotOptions().labelSize`
- [x] 180: `@AppStorage("plotTickSize") private var tickSize = PlotOptions().tickSize`
- [x] 181: `@AppStorage("plotUnit") private var unit = Locale.current.measurementSystem == .us ? PlotOptions.Unit.inches : .centimeters`
- [x] 182: `@AppStorage("plotIsPDF") private var isPDF = false`
- [x] 207: `Picker("Format", selection: $isPDF) {`
- [x] 212: `Picker("Unit", selection: $unit) {`
- [x] 217: `TextField("Width", value: length($width), format: .number.precision(.fractionLength(0...2)))`
- [x] 218: `TextField("Height", value: length($height), format: .number.precision(.fractionLength(0...2)))`
- [x] 221: `TextField("Resolution (DPI)", value: $resolution, format: .number.precision(.fractionLength(0)).grouping(.never))`
- [x] 222: `Menu("Common") { ForEach([150.0, 300, 600, 1200], id: \.self) { dpi in Button("\(Int(dpi), format: .number.grouping(.never))") { resolution = dpi } } }.fixedSize()`
- [x] 225: `Picker(hasAxes ? "Other text and lines" : "Text and lines", selection: $textScale) {`
- [x] 232: `if labels.x != nil { TextField("X axis label", text: $x) }`
- [x] 233: `if labels.y != nil { TextField("Y axis label", text: $y) }`
- [x] 253: `Button("Original Size and Labels") { reset() }`
- [x] 255: `Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)`
- [ ] 256: `Button("Copy Image") { copy(options) }.disabled(!(options.hasAllowedSize && options.hasAllowedPixels))` *Built, not tried by hand yet.*
- [x] 257: `Button("Save…") {`
- [x] 261: `.keyboardShortcut(.defaultAction).disabled(!isAllowed)`
- [x] 283: `TextField(title, value: allowed, format: .number.precision(.fractionLength(0...1)))`
- [x] 284: `Stepper(title, value: allowed, in: PlotOptions.textSizes).labelsHidden()`

### [PlotGuide.swift](../App/OpenAnalysisStudio/PlotGuide.swift) (218 lines, 3 items)

- [x] 27: `Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }.buttonStyle(.plain).help("Click to see the whole sheet").accessibilityLabel("View the whole examp…`
- [x] 29: `Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }`
- [x] 30: `ExampleSaveMenu(sheet: sheet)`

## Model

### [ModelScreen.swift](../App/OpenAnalysisStudio/ModelScreen.swift) (959 lines, 52 items)

- [x] 20: `Card(title: "Model") {`
- [x] 26: `Card(title: "Outcome") {`
- [x] 30: `Card(title: "Explanatory variables") {`
- [x] 93: `Card(title: !dispersion ? "Variables for the extra zeros (optional)"`
- [x] 135: `if !tables.isEmpty { CopyTableButton(tables: tables).padding(16) }`
- [x] 167: `Button("Done") { withAnimation(.snappy) { isChanging = false } }`
- [x] 178: `Button("Change") { withAnimation(.snappy) { isChanging = true } }`
- [x] 268: `Button(action: toggleOpen) {`
- [x] 280: `.accessibilityValue(isOpen ? Text("Open") : Text("Closed"))`
- [x] 285: `Button("Select all", action: selectAll).buttonStyle(.link)`
- [x] 287: `if !selected.isEmpty { Button("Clear", action: clear).buttonStyle(.link) }`
- [x] 315: `return Button { toggle(item) } label: {`
- [x] 319: `.accessibilityLabel(Text(item.title))`
- [x] 320: `.accessibilityHint(Text("\(Text(item.cardText)). \(Text(item.cardNote))"))`
- [x] 379: `Picker("Variable", selection: Binding(`
- [x] 388: `Picker("Predict the probability of", selection: $draft.event) {`
- [x] 398: `Picker("Compare other outcomes with", selection: Binding(`
- [x] 435: `Button("Start again") { order = [] }.buttonStyle(.link).padding(.vertical, 6)`
- [x] 441: `Button(level) { order.append(level) }.buttonBorderShape(.capsule).controlSize(.large)`
- [x] 488: `Card(title: "Exposure (optional)") {`
- [x] 489: `RolePicker(none: "None", variables: candidates([.numeric]), selection: draft.exposure) { draft.setExposure($0) }`
- [x] 493: `Card(title: "Did each duration end?") {`
- [x] 494: `RolePicker(none: "All durations ended", variables: candidates([.binary]), selection: draft.status) { draft.setStatus($0) }`
- [x] 496: `Picker("Ended when the value is", selection: $draft.event) {`
- [x] 525: `Card(title: "Interactions (optional)") {`
- [x] 537: `Button("Remove", systemImage: "minus.circle") { draft.removeInteraction(pair) }.labelStyle(.iconOnly).buttonStyle(.borderless)`
- [x] 538: `.accessibilityLabel("Remove \(variables[pair.first].column.name) × \(variables[pair.second].column.name)")`
- [x] 544: `RolePicker(title: "First variable", none: "Choose…", variables: chosen, selection: a) { first = $0?.id }.labelsHidden()`
- [x] 546: `RolePicker(title: "Second variable", none: "Choose…", variables: chosen.filter { $0.id != a }, selection: b == a ? nil : b) { second = $0?.id }.labelsHidden()`
- [x] 547: `Button("Add") {`
- [x] 567: `Card(title: "Related rows (optional)") {`
- [x] 572: `RolePicker(title: "Rows are related within", none: "None: every row is independent", variables: variables.filter(draft.canCluster), selection: draft.cluster) { draft.setC…`
- [x] 592: `Card(title: "Random effects (optional)") {`
- [x] 604: `RolePicker(title: "Groups", none: "Choose…", variables: variables.filter {`
- [x] 608: `Toggle("Random intercept", isOn: $draft.hasRandomIntercept)`
- [x] 648: `Button(hasGroups ? "Use a Random Intercept" : "Use None") { draft.setEffects(suggested) }`
- [x] 657: `Picker("Do several rows come from the same person, place or other group?", selection: $hasGroups) {`
- [x] 672: `Toggle("Expected count", isOn: $draft.hasRandomIntercept).toggleStyle(.checkbox)`
- [x] 673: `Toggle("Chance of an extra zero", isOn: $draft.hasRandomZeroIntercept).toggleStyle(.checkbox)`
- [x] 707: `Picker("Random effects of a group are", selection: Binding(get: { count > 1 && draft.correlatesRandomEffects }, set: { draft.correlatesRandomEffects = $0 })) {`
- [x] 727: `Toggle(variable.column.name, isOn: Binding(get: { isOn }, set: { _ in isForZeros ? draft.toggleZeroSlope(variable) : draft.toggleSlope(variable) }))`
- [x] 791: `Button(action: choose) {`
- [x] 836: `Picker(title, selection: Binding(`
- [x] 876: `Toggle(isOn: Binding(get: { isSelected }, set: { _ in toggle() })) {`
- [x] 892: `Picker("Compare with", selection: Binding(get: { reference }, set: setReference)) {`
- [x] 897: `.help("The reference category. Every other category's effect is measured against it.")`
- [x] 920: `if let activity { HStack(spacing: 10) { ProgressView().controlSize(.small); Text(activity) } } else { FittingView(model: model) }`
- [x] 941: `if let summary { Text(summary).fontWeight(.medium).lineLimit(2).help(summary) }`
- [x] 947: `Button("Stop", systemImage: "stop.fill", action: stop)`
- [x] 949: `.keyboardShortcut(.cancelAction)`
- [x] 951: `Button(title, action: fit)`
- [x] 954: `.keyboardShortcut(.return, modifiers: .command)`

### [ModelDraft.swift](../App/OpenAnalysisStudio/ModelDraft.swift) (691 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [RandomParameterViews.swift](../App/OpenAnalysisStudio/RandomParameterViews.swift) (443 lines, 20 items)

- [x] 29: `RolePicker(title: "Panel variable (optional)", none: "None: every row has its own coefficients", variables: variables.filter {`
- [x] 50: `Picker("Random parameters are", selection: Binding(get: { isCorrelated }, set: { draft.correlatesRandomParameters = $0 })) {`
- [x] 85: `DrawsField(hasPanel: hasPanel, needsPlaced: draft.needsPlacedDraws(variables), isLinear: draft.families.contains(.linear), kind: draft.drawKind(variables), placed: draft.…`
- [x] 100: `DistributionPicker(name: "Constant", choices: [.normal, .uniform, .triangular], selection: $draft.randomConstant)`
- [x] 107: `DistributionPicker(name: variable.column.name, choices: CoefficientDistribution.allCases, selection: Binding(`
- [x] 149: `Button("Make Them Normal in Every Category and Correlated") { draft = changed }`
- [x] 169: `DistributionPicker(name: "\(name), \(category)", choices: variable == nil ? [.normal, .uniform, .triangular] : CoefficientDistribution.allCases,`
- [x] 205: `Picker(name, selection: $selection) {`
- [x] 297: `Card(title: isPanel ? "Coefficients that differ between units" : "Coefficients that differ between rows") {`
- [x] 316: `Card(title: "Rows in each outcome category") {`
- [x] 336: `Picker("Draws are", selection: Binding(get: { kind }, set: { draft.prefersPlacedDraws = $0 == .placed })) {`
- [x] 348: `Picker("Placed draws for each \(hasPanel ? "unit" : "row")", selection: Binding(get: { placed }, set: { draft.chosenPlacedDraws = $0 })) {`
- [x] 353: `HaltonDrawsField(hasPanel: hasPanel, draws: $draft.haltonDraws)`
- [x] 367: `TextField("Halton draws", text: Binding(get: { draws == 0 ? "" : String(draws) },`
- [x] 374: `Menu("Common numbers") {`
- [x] 376: `Button { draws = number } label: { Text(number, format: .number) }`
- [x] 399: `Card(title: "Are \(draws.formatted()) draws enough?") {`
- [x] 404: `Button("Check with \(2 * draws) Draws", action: start)`
- [x] 407: `ProgressView().controlSize(.small)`
- [x] 409: `Button("Stop") {`

### [CategoryEffectViews.swift](../App/OpenAnalysisStudio/CategoryEffectViews.swift) (151 lines, 5 items)

- [x] 33: `Picker("Random effects of a group are", selection: Binding(get: { count > 1 && draft.correlatesRandomEffects }, set: { draft.correlatesRandomEffects = $0 })) {`
- [x] 47: `Button("Use the Same Random Effects in Every Category, Correlated") { draft = changed }`
- [x] 65: `Toggle(category, isOn: Binding(get: { isOn }, set: { _ in draft.setRandomEffects(chosen.symmetricDifference([key])) }))`
- [x] 68: `.accessibilityLabel(Text(verbatim: "\(name), \(category)"))`
- [x] 105: `Card(title: "What differs between groups") {`

### [FittingView.swift](../App/OpenAnalysisStudio/FittingView.swift) (146 lines, 2 items)

- [x] 39: `.help("Time since the start")`
- [x] 66: `.help("The search climbs to the highest log-likelihood. It starts from several places, so the line begins again now and then.")`

## Time series

### [SeriesCards.swift](../App/OpenAnalysisStudio/SeriesCards.swift) (422 lines, 40 items)

- [x] 17: `Card(title: "Outcome") { outcome }`
- [x] 18: `Card(title: "Time") { SeriesTime(draft: $draft, variables: variables, data: data, problem: problem) }`
- [x] 20: `Card(title: "What was introduced, and when") { InterventionSettings(draft: $draft, data: data) }`
- [x] 21: `Card(title: "Comparison series (optional)") { comparison }`
- [x] 23: `if kind.takesPredictors { Card(title: kind.isSystem ? "Other series" : kind.needsPredictors ? "Explanatory variables" : "Explanatory variables (optional)") { predictors }…`
- [x] 24: `Card(title: "Model settings") {`
- [x] 28: `Button("Guide", systemImage: "questionmark.circle") {`
- [x] 36: `if kind.forecasts { Card(title: "Forecast") { SeriesAhead(draft: $draft, kind: kind, data: data) } }`
- [x] 47: `Picker("Variable", selection: Binding { draft.value } set: { draft.value = $0; draft.makeSuitable(variables) }) {`
- [x] 56: `DisclosureGroup("Autocorrelations of the series") {`
- [x] 70: `Picker("Series without the change", selection: Binding { draft.comparison } set: { draft.comparison = $0; draft.makeSuitable(variables) }) {`
- [x] 111: `Picker("Date or order", selection: $draft.time) {`
- [x] 121: `Picker("One value per", selection: $draft.spacing) {`
- [x] 133: `Picker("Rows put together by", selection: $draft.measure) {`
- [x] 142: `GridRow { Text("Missing values"); Toggle("Fill gaps along a straight line", isOn: $draft.fillsGaps) }`
- [x] 143: `GridRow { Text("Scale"); Toggle("Use the logarithm", isOn: $draft.usesLogarithm).help("For a series whose ups and downs grow with its level. All values must be above 0. F…`
- [x] 172: `Picker("Settings", selection: $draft.findsForm.animation(.snappy)) {`
- [x] 189: `GridRow { Text("Long-run relations"); Toggle("Find the number with the Johansen test", isOn: $draft.findsRank) }`
- [x] 195: `GridRow { Text("Which value decides"); Toggle("Find how many steps back it is", isOn: $draft.findsDelay) }`
- [x] 209: `GridRow { Text("Season"); Toggle("Add a seasonal part", isOn: $draft.hasSeasonalPart) }`
- [x] 216: `GridRow { Text("Constant"); Toggle(draft.differences == 0 ? "Estimate the mean" : "Estimate a steady drift", isOn: $draft.hasConstant) }`
- [x] 223: `Picker("Trend", selection: $draft.trend) {`
- [x] 232: `Picker("Season", selection: $draft.seasonal) {`
- [x] 239: `if draft.seasonal != .multiplicative { GridRow { Text("Errors"); Toggle("Grow with the level", isOn: $draft.hasRelativeErrors) } }`
- [x] 245: `Picker("Level and slope", selection: $draft.structure.trend) {`
- [x] 252: `if !draft.predictors.isEmpty { GridRow { Text("Coefficients"); Toggle("Let them change over time", isOn: $draft.structure.changesCoefficients) } }`
- [x] 259: `Picker("Model of the variance", selection: $draft.volatility.kind) {`
- [x] 268: `GridRow { Text("Errors"); Toggle("Allow for rare large ones (Student’s t)", isOn: $draft.volatility.hasHeavyTails) }`
- [x] 276: `GridRow { Text("Spread of the errors"); Toggle("Differs between the regimes", isOn: $draft.regimes.switchesVariance) }`
- [x] 277: `if draft.regimes.lags > 0 || !draft.predictors.isEmpty { GridRow { Text("Coefficients"); Toggle("Differ between the regimes", isOn: $draft.regimes.switchesCoefficients) }…`
- [x] 283: `Picker("Distribution", selection: $draft.counts.isNegativeBinomial) {`
- [x] 291: `Picker("Effects", selection: $draft.counts.isLog) {`
- [x] 304: `Picker("Related errors", selection: Binding { draft.errors(data) } set: { draft.chosenErrors = $0 }) {`
- [x] 326: `GridRow { Text("Lags"); Toggle(kind == .neweyWest || kind == .interrupted ? "Use the usual number for this length" : "Find the best number", isOn: $draft.findsLags) }`
- [x] 342: `TextField("Length of the season", value: $draft.season, format: .number.grouping(.never), prompt: Text(draft.season(data).map { "\($0)" } ?? String(localized: "Required")…`
- [x] 359: `Picker("First time with it", selection: Binding { draft.start.flatMap { data.places.contains($0) ? $0 : nil } } set: { draft.start = $0 }) {`
- [x] 368: `Picker("What may change", selection: $draft.change) {`
- [x] 390: `GridRow { Text(title); Stepper("\(value)", value: $value, in: range).fixedSize().accessibilityLabel(title) }`
- [x] 409: `Toggle("Keep the last values aside", isOn: Binding { draft.holdout > 0 } set: { draft.holdout = $0 ? draft.suggestedHoldout(data) : 0 })`
- [x] 410: `if draft.holdout > 0 { Stepper("\(draft.holdout)", value: kept, in: 1...most).fixedSize().accessibilityLabel("Last values kept aside") }`

### [SeriesDraft.swift](../App/OpenAnalysisStudio/SeriesDraft.swift) (277 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [SeriesResults.swift](../App/OpenAnalysisStudio/SeriesResults.swift) (209 lines, 14 items)

- [x] 23: `PlotCard(title: "Observed and fitted", fileName: "Fitted values of \(data.name)", plot: ForecastPlot(data: data, fit: fit)) {`
- [x] 27: `PlotCard(title: "Forecast", fileName: "Forecast of \(data.name)", plot: ForecastPlot(data: data, fit: fit, isNear: isNear)) {`
- [x] 28: `Toggle("Show only the last part of the series", isOn: $isNear)`
- [x] 33: `PlotCard(title: "\(SeriesReport.title(path))", fileName: "\(SeriesReport.title(path)) of \(data.name)", plot: SeriesPathPlot(fit: fit, path: path, isNear: isNear)) {`
- [x] 38: `Card(title: "In plain words") {`
- [x] 47: `PlotCard(title: "Residuals over time", fileName: "Residuals of \(data.name)", plot: SeriesResidualPlot(fit: fit)) {`
- [x] 50: `PlotCard(title: "Autocorrelations of the residuals", fileName: "Residual autocorrelations of \(data.name)", plot: CorrelationPlot(values: report.residualCorrelations, cou…`
- [x] 65: `ProgressView().controlSize(.small)`
- [x] 67: `Button("Stop", action: model.stopFitting)`
- [x] 69: `Button("Forecast Ahead", systemImage: "arrow.forward") { model.forecastAhead(report) }`
- [x] 78: `Card(title: "\(table.title)") {`
- [x] 117: `Card(title: "Ranking") {`
- [x] 123: `Card(title: "Not ranked") { Text(entry.kind.title).fontWeight(.medium); Text(verbatim: problem.message).foregroundStyle(.secondary) }`
- [x] 194: `if let open { Button("Open") { open(line.report) }.controlSize(.small).accessibilityLabel("Open \(line.name)") }`

### [SeriesReport.swift](../App/OpenAnalysisStudio/SeriesReport.swift) (421 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [SeriesPlots.swift](../App/OpenAnalysisStudio/SeriesPlots.swift) (160 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [SeriesGuide.swift](../App/OpenAnalysisStudio/SeriesGuide.swift) (277 lines, 53 items)

- [x] 7: `var entries: [HelpEntry] { [HelpEntry(title, "\(String(localized: use)) \(String(localized: explanation))")] + forms }`
- [x] 33: `HelpEntry("Autoregressive (AR)", "Set d and q to 0. AR(p) predicts a value from the p values before it. With p = 1 and a coefficient of 0.6, a value 10 above the mean is …`
- [x] 34: `HelpEntry("Moving average (MA)", "Set p and d to 0. MA(q) predicts a value from the last q errors. What happened more than q steps ago no longer matters, so all forecasts…`
- [x] 35: `HelpEntry("ARMA", "Set d to 0. ARMA(p, q) joins both parts. It often describes a series with fewer coefficients than either part alone."),`
- [x] 36: `HelpEntry("Differences and drift", "With d = 1 the model describes the changes from one value to the next instead of the values. Its forecasts start from the latest value…`
- [x] 37: `HelpEntry("Seasonal ARIMA (SARIMA)", "Turn on **Add a seasonal part**. It is written (p, d, q)(P, D, Q)[m]. The second group works like the first, but on values that are …`
- [x] 38: `HelpEntry("ARIMA with predictors (ARIMAX)", "Choose explanatory variables. Each has a coefficient that reads as in linear regression, and the ARIMA part takes care of err…`
- [x] 41: `HelpEntry("Simple exponential smoothing", "Trend **None** and season **None**. For a level that shifts slowly. Every forecast is the last level."),`
- [x] 42: `HelpEntry("Holt’s trend", "Trend **Straight**. The level and the slope both move with new values. A trend that fades out (φ below 1) usually gives safer forecasts far ahe…`
- [x] 43: `HelpEntry("Holt–Winters", "A trend and a season. The level, the slope and the figure of each season move with new values. Choose a multiplied season if the swings grow as…`
- [x] 44: `HelpEntry("ETS names", "ETS stands for errors, trend and season. A, M, N and Ad mean added, multiplied, none and damped. ETS(M, Ad, M) has errors and a season that grow w…`
- [x] 47: `HelpEntry("Local level", "**A level that wanders, without a slope.** The value is a level that takes random steps, and noise. Its forecasts are the last level, as in simp…`
- [x] 48: `HelpEntry("Local linear trend", "**A level and a slope that both change.** The slope says how much the level rises in each step, and can turn over time. If its step size …`
- [x] 49: `HelpEntry("Basic structural model", "A level, a slope and a season. This is the usual choice for monthly or quarterly figures. Set the length of the season to 1 to leave …`
- [x] 50: `HelpEntry("Coefficients that change over time", "Choose an explanatory variable and turn on **Let them change over time**. Its coefficient then has a value at each time, …`
- [x] 53: `HelpEntry("Order of the series", "Surprises in two series often come together. The app gives the common part to the one that comes first. So put first the series that the…`
- [x] 54: `HelpEntry("Series that wander", "A VAR suits series that return to their levels. If the largest inverse root is close to 1, use the **vector error correction** model, whi…`
- [x] 57: `HelpEntry("Johansen test", "The trace test and the test of the largest eigenvalue ask how many long-run relations there are. Read from the top: the first row below its 5%…`
- [x] 58: `HelpEntry("VECM or error correction model", "The **error correction model** explains one series by the others. Use VECM if the others also react, or if there may be more …`
- [x] 61: `HelpEntry("Changes, not prices", "Prices wander, and these models need a series around a fixed level. Use the change from one day to the next in percent, or the differenc…`
- [x] 62: `HelpEntry("Student’s t errors", "Very large changes are more common than the normal distribution allows. The degrees of freedom say how much: about 5 means frequent extre…`
- [x] 65: `HelpEntry("Level or trend", "Choose **Only the level** if the effect should come at once and stay, such as a new speed limit. Choose **Only the trend** if it should build…`
- [x] 66: `HelpEntry("While it was being introduced", "If a program took three months to start, set three times. These months then count neither as before nor as after."),`
- [x] 67: `HelpEntry("Comparison series", "Take a place that is alike in other ways but had no change. If both series rise because of the weather or the economy, the comparison remo…`
- [x] 68: `HelpEntry("How long a series", "At least 24 values are advised, with about as many before the change as after it. With a season there should be a few whole years on each …`
- [x] 71: `HelpEntry("How many regimes", "Start with two. The ordinary tests do not work for the number of regimes, so compare the AICc of models with two and three, and with a sing…`
- [x] 72: `HelpEntry("What may differ", "The level always differs. Let the spread differ if one regime is more restless. Let the coefficients differ only for long series, because ev…`
- [x] 73: `HelpEntry("Changes that never happen", "With three regimes some changes may never occur in the data, such as from calm straight to crisis. Their chance is then estimated …`
- [x] 76: `HelpEntry("Test for a threshold", "A model with two regimes always fits better than one with a single regime. Hansen’s test compares the gain with that for 1,000 series o…`
- [x] 77: `HelpEntry("Markov switching or threshold", "In a threshold model the series itself decides which regime applies. In **Markov switching** something unseen does."),`
- [x] 80: `HelpEntry("When ordinary models will do", "If the counts are large, say above 50 on average, ARIMA or exponential smoothing work as well. This model is for small counts w…`
- [x] 235: `Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }.buttonStyle(.plain).help("Click to see the whole sheet").accessibilityLabel("View the whole examp…`
- [x] 237: `Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }`
- [x] 238: `ExampleSaveMenu(sheet: sheet)`
- [x] 257: `HelpEntry("What these models need", "One numeric variable, measured at regular times: every month, every day, every hour. Put each time in its own row. Ordinary regressio…`
- [x] 258: `HelpEntry("Where to find them", "On the **Model** screen, open **Time series** and choose a model. Choose the series at **Outcome**, and click **Fit Model**. The app fill…`
- [x] 259: `HelpEntry("Set the time", "The app takes the first date in your sheet. Choose another one at **Date or order**. The app finds out whether the dates are days, weeks, month…`
- [x] 260: `HelpEntry("Gaps", "A missing month would shift everything after it, so the app stops and tells you which value is missing. **Fill gaps along a straight line** draws a lin…`
- [x] 261: `HelpEntry("Which model", "For a forecast, start with **Find the best forecast model**. It compares ARIMA and exponential smoothing on values that were kept aside. Use **A…`
- [x] 262: `HelpEntry("What a series is made of", "**Structural model (state space)** shows the level, the slope and the season of a series at each time, and lets the effect of anoth…`
- [x] 263: `HelpEntry("Explaining a series", "**Regression with autocorrelated errors** or **Newey–West errors** suit effects that come at once. **ARDL** suits effects that are sprea…`
- [x] 264: `HelpEntry("Before and after", "**Interrupted time series** asks whether a series changed when something was introduced, such as a law or a repair. It needs many times bef…`
- [x] 265: `HelpEntry("Several series at once", "**Vector autoregression** suits series that influence each other in both directions and stay around fixed levels. **Vector error corr…`
- [x] 266: `HelpEntry("Swings that come in waves", "If calm and stormy times follow each other, use **Volatility (GARCH)**. It forecasts how large the swings will be, not where the s…`
- [x] 267: `HelpEntry("Different times, different rules", "**Markov switching** suits a series that changes between states that cannot be seen, such as normal times and a crisis. **T…`
- [x] 268: `HelpEntry("Small counts", "For numbers of events, such as accidents in a day, use **Count series (INGARCH)**. Its forecasts are never below zero, and its intervals are wh…`
- [x] 269: `HelpEntry("Season", "A pattern that returns after a fixed number of steps: 12 for months, 4 for quarters, 7 for days. The app fills this in from the dates. The series sho…`
- [x] 270: `HelpEntry("Differences", "ARMA models suit a series that stays around one level. If it wanders or has a trend, model its changes instead: d = 1. More than two differences…`
- [x] 271: `HelpEntry("Logarithm", "Use it if the ups and downs grow with the level. Forecasts are turned back to the original units, where they are medians and their intervals are n…`
- [x] 272: `HelpEntry("Autocorrelations", "Open **Autocorrelations of the series** to see how strongly values depend on those some steps before. In an AR(p) series the partial autoco…`
- [x] 273: `HelpEntry("Check the forecasts", "**Keep the last values aside** fits the model without them and compares its forecasts with what happened. That says more than how well t…`
- [x] 274: `HelpEntry("Forecast intervals", "The value should fall inside the 95% interval 19 times in 20, if the series goes on as before. They cannot know about changes that never …`
- [x] 275: `HelpEntry("Comparing AICc", "Lower is better, but only among models of the same series with the same differences and the same scale. Do not compare the AICc of ARIMA with…`

### [SystemViews.swift](../App/OpenAnalysisStudio/SystemViews.swift) (168 lines, 4 items)

- [x] 83: `PlotCard(title: "What a shock does", fileName: "Responses to \(system.names[shock])", plot: ResponsePlot(system: system, shock: shock)) {`
- [x] 88: `PlotCard(title: "Where the uncertainty comes from", fileName: "Variance decomposition of \(system.names[explained])", plot: SharePlot(system: system, series: explained)) …`
- [x] 94: `PlotCard(title: "Forecasts of the other series", fileName: "Forecast of \(system.names[other])", plot: OtherForecastPlot(fit: fit, series: other)) {`
- [x] 101: `Picker(title, selection: selection) { ForEach(range, id: \.self) { Text(verbatim: system.names[$0]).tag($0) } }.fixedSize()`

## Results and Fitted Models

### [ResultsScreen.swift](../App/OpenAnalysisStudio/ResultsScreen.swift) (955 lines, 25 items)

- [x] 13: `ExportMenu(name: name, isExample: model.file?.isExample == true, tables: { ResultTables.all(result.fit, name: name) }, document: { ReportDocument(result, name: name) },`
- [x] 18: `Button("Back to Comparison", systemImage: "chevron.left") { model.open(ModelResult?.none) }`
- [x] 28: `ExportMenu(name: name, isExample: model.file?.isExample == true, tables: { report.tables }, document: { ReportDocument(report, name: name) }, saveModel: { model.save([ent…`
- [x] 32: `Button("Back to Comparison", systemImage: "chevron.left") { model.open(SeriesReport?.none) }`
- [x] 42: `ContentUnavailableView {`
- [x] 47: `Button("Go to Model") { model.step = .model }`
- [x] 92: `Picker("Section", selection: $section) {`
- [x] 221: `.help(item.help)`
- [x] 248: `Button { withAnimation(.snappy) { isOpen.toggle() } } label: {`
- [x] 256: `.accessibilityValue(isOpen ? Text("Open") : Text("Closed"))`
- [x] 388: `Card(title: group.category.map { "\($0), compared with \(fit.design.categories[0])" } ?? "Coefficients") {`
- [x] 475: `Card(title: fit.family.isZeroInflated ? "Chance of an extra zero" : "Dispersion (log ν)") {`
- [x] 504: `Card(title: fit.family.isOrdered && fit.specification.effects == .none ? "Cut-points" : "Other parameters") {`
- [x] 611: `Card(title: isForZeros ? "Effects on the extra zeros that differ between groups" : fit.family.isZeroInflated ? "Effects on the expected count that differ between groups" …`
- [x] 633: `Card(title: "Whole model") {`
- [x] 643: `Card(title: "Whole model") {`
- [x] 649: `Card(title: words.title) {`
- [x] 661: `Card(title: hasGroups ? "Are the random effects correlated?" : "Are the random parameters correlated?") {`
- [x] 669: `Card(title: isRandomParameters ? "Does the coefficient differ?" : "Does the effect differ between groups?") {`
- [x] 688: `Card(title: fit.family == .cmp ? isRandomParameters ? "Does the variation differ from Poisson?" : "Does the variation within groups differ from Poisson?" : "Does the disp…`
- [x] 697: `Card(title: "Does each part differ between groups?") {`
- [x] 711: `Card(title: "Does each differ between groups?") {`
- [x] 726: `Card(title: "Each variable") {`
- [x] 817: `Card(title: isCox ? "Do the hazard ratios stay the same over time?" : "Is each effect the same at every step of the scale?") {`
- [x] 852: `Card(title: group.category.map { "Average marginal effects on the probability of \($0)" } ?? "Average marginal effects") {`

### [ResultTables.swift](../App/OpenAnalysisStudio/ResultTables.swift) (165 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [ModelResult.swift](../App/OpenAnalysisStudio/ModelResult.swift) (118 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

### [PlainSummary.swift](../App/OpenAnalysisStudio/PlainSummary.swift) (132 lines, 1 items)

- [x] 41: `Card(title: "In plain words") {`

### [PoissonFitNote.swift](../App/OpenAnalysisStudio/PoissonFitNote.swift) (59 lines, 3 items)

- [x] 46: `Button("Stop", action: model.stopFitting)`
- [x] 48: `Button(problem.ratio > 1 ? "Fit Negative Binomial Instead" : "Fit CMP Instead") { model.refit(result, as: problem.alternative) }`
- [x] 49: `.help("Fits the same variables to the same rows. This model stays in Fitted Models, so you can compare the two.")`

### [PlotGrid.swift](../App/OpenAnalysisStudio/PlotGrid.swift) (290 lines, 11 items)

- [x] 11: `PlotCard(title: "ROC curve", fileName: String(localized: "ROC curve"),`
- [x] 15: `PlotCard(title: "Predicted and observed", fileName: String(localized: "Predicted and observed"),`
- [x] 20: `PlotCard(title: "Observed and fitted counts", fileName: String(localized: "Observed and fitted counts"),`
- [x] 28: `PlotCard(title: "Share still ongoing", fileName: String(localized: "Share still ongoing"),`
- [x] 35: `PlotCard(title: "Residuals and fitted values", fileName: String(localized: "Residuals and fitted values"),`
- [x] 41: `if !result.quantiles.isEmpty { PlotCard(title: "Normal Q–Q", fileName: String(localized: "Normal Q–Q"),`
- [x] 50: `PlotCard(title: "How the coefficient of \(c.name) differs", fileName: String(localized: "Coefficient of \(c.name)"), plot: DistributionPlot(coefficient: c)) {`
- [x] 202: `PlotCard(title: "Predicted probabilities", fileName: String(localized: "Predicted probabilities, \(input.term.name)"), plot: plot(input)) {`
- [x] 204: `Picker("Along", selection: Binding(get: { input.id }, set: { chosen = $0 })) {`
- [x] 217: `Card(title: "Predicted probabilities") {`
- [x] 263: `PlotCard(title: slope.map { "Effect of \($0.name) in each group" } ?? intercept.map { "Group effects, \($0)" } ?? "Group effects",`

### [MarginalEffectPlot.swift](../App/OpenAnalysisStudio/MarginalEffectPlot.swift) (146 lines, 10 items)

- [x] 25: `PlotCard(title: "Plot of the marginal effects", fileName: String(localized: "Marginal effects"), plot: MarginalEffectPlot(fit: fit, design: design)) {`
- [x] 27: `Picker("Show as", selection: $design.marks) {`
- [x] 35: `Picker("Colors", selection: $design.palette) { ForEach(PlotPalette.allCases, id: \.self) { Text($0.title).tag($0) } }.fixedSize()`
- [x] 37: `ColorPicker("Color", selection: Binding { design.color ?? design.palette.color(0) } set: { design.color = $0 }, supportsOpacity: false)`
- [x] 42: `if rows.count > 1 { Toggle("Largest effect first", isOn: $design.isSorted) }`
- [x] 43: `Toggle("Show values", isOn: $design.showsValues)`
- [x] 52: `Menu(title) {`
- [x] 55: `Toggle(name.replacing("\n", with: " "), isOn: Binding { isShown } set: { if $0 { hidden.wrappedValue.remove(name) } else { hidden.wrappedValue.insert(name) } })`
- [x] 59: `Button("Show All") { hidden.wrappedValue = [] }.disabled(hidden.wrappedValue.isEmpty)`
- [x] 121: `.accessibilityLabel("Average marginal effects with 95% intervals")`

### [PredictionForm.swift](../App/OpenAnalysisStudio/PredictionForm.swift) (182 lines, 9 items)

- [x] 21: `Card(title: "Values") {`
- [x] 26: `ValueField(input: input, value: Binding(`
- [x] 33: `NumberField(name: exposure.name, value: Binding(`
- [x] 42: `Card(title: "Prediction") {`
- [x] 51: `ProgressView().controlSize(.small)`
- [x] 101: `NumberField(name: input.term.name, value: Binding(get: { x }, set: { value = .number($0) }))`
- [x] 103: `Picker(input.term.name, selection: Binding(get: { level }, set: { value = .level($0) })) {`
- [x] 117: `TextField(name, value: $value, format: .number.grouping(.never).precision(.significantDigits(1...10)))`
- [x] 149: `ProgressView(value: min(1, max(0, c.value)))`

### [ComparisonView.swift](../App/OpenAnalysisStudio/ComparisonView.swift) (195 lines, 6 items)

- [x] 87: `Card(title: "Ranking") {`
- [x] 88: `Picker("Sort by", selection: $criterion) {`
- [x] 147: `Button("Open") { open(result) }.controlSize(.small)`
- [x] 148: `.accessibilityLabel("Open \(Text(fit.family.title))")`
- [x] 173: `Card(title: "Not ranked") {`
- [x] 188: `if let result = entry.result { Button("Open") { open(result) }.controlSize(.small) }`

### [FittedModelsScreen.swift](../App/OpenAnalysisStudio/FittedModelsScreen.swift) (299 lines, 17 items)

- [x] 32: `ContentUnavailableView {`
- [x] 37: `Button("Go to Model") { model.step = .model }`
- [x] 44: `Card(title: "Fitted models") {`
- [x] 55: `Button(selected.isEmpty || selected.count == model.fitted.count ? "Save All Models…" : "Save \(selected.count) Ticked Models…", systemImage: "square.and.arrow.down") {`
- [x] 61: `Card(title: "Side by side") {`
- [x] 95: `Toggle("Show \(entry.name) side by side", isOn: Binding(get: { isChosen }, set: { _ in toggle() }))`
- [x] 99: `TextField("Name", text: $entry.name).textFieldStyle(.plain).fontWeight(.medium)`
- [x] 100: `.help("Click to rename")`
- [x] 105: `Button("Open", action: open).controlSize(.small)`
- [x] 106: `.accessibilityLabel("Open \(entry.name)")`
- [x] 107: `Button("Remove from the list", systemImage: "xmark", action: remove)`
- [x] 109: `.help("Remove from the list")`
- [x] 162: `Card(title: "Side by side") {`
- [x] 285: `Button("Stop", action: model.stopFitting)`
- [x] 288: `Button("Fit with 1,024 Placed Draws") { model.refit(result, draws: 1024, .placed) }`
- [x] 289: `.help("Places most of the draws where they fit the data of each \(old.panel == nil ? "row" : "unit"), so far fewer are needed.")`
- [x] 292: `Button(old.drawKind == .halton ? "Fit with \(draws) Halton Draws" : "Fit with \(draws) Draws") { model.refit(result, draws: draws, old.drawKind) }`

## Export and clipboard

### [ReportExport.swift](../App/OpenAnalysisStudio/ReportExport.swift) (258 lines, 6 items)

- [x] 235: `Button("Report to Word…") { SavePanel.save(report.word, name: name, type: .docx) }`
- [x] 236: `Button("Report to PDF…") { SavePanel.save(report.pdf, name: name, type: .pdf) }`
- [x] 238: `Button("All Tables to Excel…") { SavePanel.save(TableExport.excel(marked), name: name, type: .xlsx) }`
- [x] 239: `Button("All Tables to CSV…") { SavePanel.save(TableExport.csv(marked), name: name, type: .commaSeparatedText) }`
- [x] 255: `Menu("Save", systemImage: "square.and.arrow.down") { ReportButtons(name: name, isExample: isExample, document: document, tables: tables) }`
- [x] 256: `.help("Save these results for Word, PDF, Excel or other programs")`

### [Sharing.swift](../App/OpenAnalysisStudio/Sharing.swift) (134 lines, 9 items)

- [x] 39: `Button {`
- [x] 50: `.help("Copy this table to paste into Word, Excel or another program")`
- [x] 74: `Card(title: title, symbol: symbol, tint: tint, headingMargin: 110) {`
- [x] 81: `Button("Save Plot…", systemImage: "square.and.arrow.down") { isSaving = true }`
- [x] 83: `.help("Choose the size, resolution and axis labels, and save or copy this plot")`
- [x] 87: `.sheet(isPresented: $isSaving) { [labels] in PlotSaveSheet(plot: plot, fileName: isExample ? Example.fileName(fileName) : fileName, labels: labels, isExample: isExample) …`
- [x] 127: `Menu("Save", systemImage: "square.and.arrow.down") {`
- [x] 128: `Button("Save Model to Open Later…", action: saveModel)`
- [x] 132: `.help("Save this model to open it again later, or its results for Word, PDF, Excel or other programs")`

## Help, guides and examples

### [HelpWindow.swift](../App/OpenAnalysisStudio/HelpWindow.swift) (472 lines, 113 items)

- [x] 135: `.searchable(text: $query, placement: .sidebar, prompt: "Search Help")`
- [x] 141: `DisclosureGroup(isExpanded: Binding { opened.contains(pages) || pages.contains(state.page) } set: { if $0 { opened.insert(pages) } else { opened.remove(pages) } }) {`
- [x] 172: `ContentUnavailableView.search(text: query)`
- [x] 179: `Button { show(match.page) } label: {`
- [x] 197: `Button("Open Analysis Studio Help") { show(.start) }.keyboardShortcut("?")`
- [x] 200: `Button { show(item) } label: { Text(item.title) }`
- [x] 232: `let found = (HelpTopic.allCases.flatMap { topic in topic.entries.map { (HelpDestination.topic(topic), $0) } } + HypothesisTest.allCases.map { (.test($0), HelpEntry($0.inf…`
- [x] 284: `HelpEntry("For every field of research", "The app brings many statistical models together in one place: for measurements, yes or no outcomes, counts, ordered and unordere…`
- [x] 285: `HelpEntry("1. Open your data", "Choose **File > Open Data File or Saved Models** (⌘O) and pick an Excel .xlsx or a CSV file. The first row must hold the variable names, w…`
- [x] 286: `HelpEntry("2. Check the variable types", "The Data Types screen shows what each column was read as. Change any type that is wrong, such as a severity code of 1, 2, 3 that…`
- [x] 287: `HelpEntry("3. Look at the numbers", "The Descriptive Statistics screen summarises every variable. Look for impossible values, such as a speed of 999, before you fit a mod…`
- [x] 288: `HelpEntry("4. Fit distributions, test or plot, if you like", "**Distribution Fitter** finds the distribution that describes a variable best, **Hypothesis Tests** compares…`
- [x] 289: `HelpEntry("5. Fit a model", "Every model has its own guide under **Models** in this window, with an example data sheet. **Try This Example** in a guide opens that sheet w…`
- [x] 290: `HelpEntry("6. Read the results", "The Results screen has the coefficients, tests, marginal effects where they apply, plots, and a form for predictions. After a comparison…`
- [x] 291: `HelpEntry("7. Go back to earlier models", "Every model you fit is kept on the **Fitted Models** screen until you open other data or quit. Click a name to change it, and *…`
- [x] 292: `HelpEntry("7. Use the results elsewhere", "**Copy Table** puts a table on the clipboard as it is shown, ready for Word or Excel. The **Save** menu at the top right of the…`
- [x] 293: `HelpEntry("8. Save a model to open later", "Choose **Save Model to Open Later** in the **Save** menu of the Results screen, or **File > Save Fitted Models** (⌘S) for all …`
- [x] 294: `HelpEntry("Finding help", "Click the **?** icon at the top right of the main window to open the page for the screen you are on, or press ⌘?. To look something up, type in…`
- [x] 295: `HelpEntry("Your file is safe", "The app only reads your file. It never changes it, and your data stays on this Mac."),`
- [x] 299: `HelpEntry("Changing a type", "Use the menu on each card of the Data Types screen. The app offers only types that the column's values allow. A link on the card takes you b…`
- [x] 300: `HelpEntry("Numeric", "Measurements and counts, such as weight or the number of visits."),`
- [x] 301: `HelpEntry("Binary", "Exactly two values, such as Yes and No, or 0 and 1."),`
- [x] 302: `HelpEntry("Categorical", "Several named groups. In a model, each category is compared with a reference category, which you can change on the Model screen."),`
- [x] 303: `HelpEntry("Ordered categories", "Some categories look ordered, such as low, medium and high. The app never decides the order for you. You set it yourself when you choose …`
- [x] 304: `HelpEntry("Descriptive statistics", "They use every value that is present in a column, so they can cover more rows than a model does. Quartiles are interpolated as in R, …`
- [x] 305: `HelpEntry("CSV files", "Values can be separated by commas, semicolons or tabs. Put text that contains the separator in quotation marks. Write numbers without thousands se…`
- [x] 306: `HelpEntry("Missing values", "Leave the cell empty. Rows with a missing value in any variable the model uses are left out, and the Results screen shows how many rows were …`
- [x] 310: `HelpEntry("What the fitter does", "Open **Distribution Fitter**, choose a numeric variable and click **Fit Distributions**. Each distribution is fitted by maximum likelih…`
- [x] 311: `HelpEntry("Which distributions to compare", "**Popular** compares the best known ones, **All suitable** the whole catalogue, and **My choice** only those you select. Dist…`
- [x] 312: `HelpEntry("Counts or measurements", "Whole numbers can be counts, such as visits, or rounded measurements, such as minutes. The app guesses from the values, and you can c…`
- [x] 313: `HelpEntry("The ranking", "AICc rewards a good fit and penalises extra parameters. The lowest is best. A star marks every distribution within 2 units of the best: the data…`
- [x] 314: `HelpEntry("The p-value", "It tests whether the values could come from that distribution. A small one, such as below 0.05, speaks against it. A large one does not prove it…`
- [x] 315: `HelpEntry("How the p-values are calculated", "The parameters are estimated from the same values that are tested, and the p-values of printed tables are then too large. Th…`
- [x] 316: `HelpEntry("Anderson–Darling, Cramér–von Mises, Kolmogorov–Smirnov", "All three measure the distance between the values and the distribution, and smaller is better. Anders…`
- [x] 317: `HelpEntry("No best fit of its own", "Some distributions contain a simpler one as a limit. Student’s t turns into the normal when its degrees of freedom grow without end. …`
- [x] 318: `HelpEntry("Location and scale", "Distributions of positive values start at 0 here and have no extra parameter that shifts them. Programs that add one, such as SciPy unles…`
- [x] 319: `HelpEntry("Rounded values", "Values that are rounded so much that many are equal can be rejected by these tests for that reason alone."),`
- [x] 323: `HelpEntry("Read values from a plot", "Point at a bar, a point, a line, a box or a cell to see its values, and click to keep them. Drag across a part of the plot to count …`
- [x] 324: `HelpEntry("Time series", "Choose a date at **Date or time**. The rows are grouped by hour, day, week, month, quarter or year, and weeks start on Monday. Without **Values*…`
- [x] 325: `HelpEntry("Numbers on bars", "**Bar labels** puts the count, the proportion or both on each bar of a bar chart or histogram, and **Label position** sets them above the ba…`
- [x] 326: `HelpEntry("Draw a plot", "Open **Visualize**, click a kind of plot and choose its variables. The plot changes at once. Fields marked optional can stay empty."),`
- [x] 327: `HelpEntry("Compare groups", "Choose a variable at **Color by** to draw each category in its own color, or at **One panel per** to give each category a panel of its own.")…`
- [x] 328: `HelpEntry("Save a plot for a paper", "Click **Save** on the plot. You can set the width, the height, the resolution (DPI), the size of the text and the labels of both axe…`
- [x] 329: `HelpEntry("Plots of a model", "Plots that belong to a fitted model, such as residuals or the ROC curve, are on the **Results** screen."),`
- [x] 333: `HelpEntry("What a test does", "A test starts from a null hypothesis, such as “both groups have the same mean”, and asks how surprising the data would be if it were true. …`
- [x] 334: `HelpEntry("Find the right test", "Count the samples first: one sample against a value you name, two samples, or more than two. Then ask what you compare: means, medians, …`
- [x] 335: `HelpEntry("Parametric or nonparametric", "**Parametric** tests assume a kind of distribution for the values, usually the normal one. They find a difference more easily wh…`
- [x] 336: `HelpEntry("z-test or t-test", "The difference is not the size of the sample. A z-test needs the standard deviation of the whole population, known from elsewhere. If it co…`
- [x] 337: `HelpEntry("Two samples or pairs", "Use a test for pairs if both values come from the same rows, such as one person before and after. Use a two-sample test if they come fr…`
- [x] 338: `HelpEntry("More than two groups", "Do not run many t-tests. Use one test for all groups, such as Welch’s ANOVA. The table of comparisons below its result shows which grou…`
- [x] 339: `HelpEntry("One-sided or two-sided", "At **Alternative**, keep **Different** unless you decided before seeing the data that only one direction matters."),`
- [x] 340: `HelpEntry("Effect size", "The p-value does not say how large a difference is. Report the estimate with its confidence interval, or an effect size such as Cohen’s d, too."…`
- [x] 341: `HelpEntry("Many tests", "One test in twenty gives a p-value below 0.05 by chance alone. Decide on your tests before you look, and report all of them."),`
- [x] 342: `HelpEntry("Save the result", "**Copy Summary** copies the answer in one sentence. **Save** writes a report for Word or PDF, or all tables with every digit for Excel or CS…`
- [x] 346: `HelpEntry("What it is for", "The **Before and After** screen asks how many events an intervention prevented: crashes after a junction was rebuilt, falls after a training,…`
- [x] 347: `HelpEntry("Lay out your data", "One row for each unit and period, such as one junction in one year, with the number of events. One column says whether the unit gets the i…`
- [x] 348: `HelpEntry("Before and after only", "Compares the two counts and nothing else. If the data also hold units without the intervention, choose the variable that tells them ap…`
- [x] 349: `HelpEntry("Comparison group", "Takes the change in similar units without the intervention as what would have happened anyway. With three or more periods before the start,…`
- [x] 350: `HelpEntry("Regression to the mean", "Places are often chosen because their last counts were high. Part of such a count is chance, so it tends to fall again without any wo…`
- [x] 351: `HelpEntry("Empirical Bayes", "Takes that fall out. A model of the other units says what is usual for such a place, and the expected number lies between the model and the …`
- [x] 352: `HelpEntry("Which units can be the reference", "Units like the chosen ones, including some with counts just as high. If every unit with a high count got the intervention, …`
- [x] 353: `HelpEntry("All units before the start", "A second way to get the expected numbers in Empirical Bayes. The model is fitted to the periods before the start, of the chosen a…`
- [x] 354: `HelpEntry("Effect ratio", "The events that happened, divided by those expected without the intervention, with a small correction. 0.80 means 20% fewer. For crashes it is …`
- [x] 355: `HelpEntry("Which limits to choose", "Keep the log scale: in simulations its 95% limits held the true effect about 95% of the time also with few events. The variance formu…`
- [x] 359: `HelpEntry("Start from the outcome", "The kind of outcome you want to explain decides which models fit."),`
- [x] 360: `HelpEntry("Compare models", "Select two or more models in a group, choose the outcome and variables once, and click **Compare**. Each model is fitted and ranked, and a pr…`
- [x] 361: `HelpEntry("Interactions", "Add an interaction if the effect of one variable may depend on another, such as a treatment that works better for older people. Choose both as …`
- [x] 362: `HelpEntry("Random effects", "Use a random intercept when several rows come from the same site, person or other group. Rows of one group are alike, and ignoring that usual…`
- [x] 363: `HelpEntry("Random slopes", "Use a random slope when the effect of a variable may differ between groups, such as a treatment working better at some clinics than at others.…`
- [x] 364: `HelpEntry("Correlated or independent", "Correlated random effects are the usual choice: groups with a higher intercept may also have a stronger or weaker slope. With inde…`
- [x] 365: `HelpEntry("Random parameters", "Use random parameters when the effect of a variable may differ from one row to the next for reasons that were not measured, such as price …`
- [x] 366: `HelpEntry("Correlated random parameters", "With **Independent**, the random parameters vary separately. The results then depend on where a variable has its zero, or which…`
- [x] 367: `HelpEntry("Panel variable", "If the same person or site appears in several rows, choose the variable that names it. Its rows then share their random coefficients, which m…`
- [x] 368: `HelpEntry("Choosing a distribution", "**Normal** is the usual choice. **Uniform** and **triangular** keep every coefficient within limits. **Lognormal** gives everyone a …`
- [x] 369: `HelpEntry("Draws", "These models are fitted by simulation: the likelihood is averaged over many draws of the random coefficients. Halton draws spread evenly and are not r…`
- [x] 370: `HelpEntry("Placed draws and more than five random parameters", "With ordinary draws, few land near the coefficients that fit the rows of one unit, above all for counts, u…`
- [x] 371: `HelpEntry("Models that are not ranked", "A model that does not suit the data is listed below the ranking with the reason. Cox is always listed there, because its likeliho…`
- [x] 375: `HelpEntry("In plain words", "The clearest results in sentences, strongest first. They cover coefficients with a p-value below 0.05 and list the others, for which the data…`
- [x] 376: `HelpEntry("Coefficient", "The change in the model's scale for a one-unit increase in a numeric variable, or for moving from the reference category to the one shown. The s…`
- [x] 377: `HelpEntry("Ratios", "Odds, rate, time and hazard ratios multiply. 1.20 means 20% higher and 0.80 means 20% lower, with the other variables held fixed."),`
- [x] 378: `HelpEntry("p-value and 95% interval", "A small p-value means the data would be surprising if the variable had no effect. It does not say that the effect is large or impor…`
- [x] 379: `HelpEntry("Average marginal effects", "The average change in the probability or the expected count, in the outcome's own units. They are often the clearest numbers to rep…`
- [x] 380: `HelpEntry("Related rows", "Rows of one place or person are often alike, and ordinary standard errors then are too small. Choose the variable that marks them, and the stan…`
- [x] 381: `HelpEntry("Effect of the intervention", "In a comparison of two groups before and after (a difference-in-differences), the effect is how much the group with the intervent…`
- [x] 382: `HelpEntry("Interactions", "A row with × says how much the coefficient of one variable changes with the other. The coefficient of a variable in an interaction holds only w…`
- [x] 383: `HelpEntry("Random intercept", "Coefficients compare rows of the same group. For binary and ordered outcomes, odds ratios over all groups together are closer to 1 than tho…`
- [x] 384: `HelpEntry("Random slopes", "The coefficient is the average effect over the groups, and the standard deviation shows how much the effect differs between them. With an aver…`
- [x] 385: `HelpEntry("Random parameters", "The coefficient of a random parameter is its mean, and the standard deviation shows how much it differs. “Above 0” is the share of rows, o…`
- [x] 386: `HelpEntry("No standard errors", "If the data cannot tell some parameters apart, their standard errors would be misleading. The app then shows a dash for them and names th…`
- [x] 387: `HelpEntry("p at most", "Tests of variances are special, because a variance cannot be below zero. When one variance is tested, the app uses the exact large-sample distribu…`
- [x] 388: `HelpEntry("Random intercept for durations", "It is a shared frailty on the log-time scale: every duration in a group is multiplied by the same factor, so some groups have…`
- [x] 389: `HelpEntry("Extra zeros and dispersion", "Zero-inflated models have a second table for the chance that a row is zero for a separate reason. Heterogeneous CMP has one for t…`
- [x] 390: `HelpEntry("Random effects for zero-inflated counts", "Groups can differ in the expected count, in the chance of an extra zero, or in both, and each has its own standard d…`
- [x] 391: `HelpEntry("Random effects for CMP", "Groups can differ in the expected count: every count of a group is higher or lower by the same factor. The dispersion describes how m…`
- [x] 392: `HelpEntry("AIC and BIC", "Use them to compare models of the same outcome on the same rows. Lower is better."),`
- [x] 393: `HelpEntry("Comparing models", "A comparison fits every selected model with the same variables and the same rows, then ranks them. AIC and BIC reward fit and penalise extr…`
- [x] 394: `HelpEntry("Side by side", "The Fitted Models screen shows several models in one table. It says when their AIC cannot be compared, because the outcome or the rows differ. …`
- [x] 395: `HelpEntry("Each variable", "A likelihood ratio test (F test in linear regression) of the whole variable, with all its categories together. Use it, not single categories, …`
- [x] 396: `HelpEntry("VIF", "How much a variable overlaps with the others. Above 5 to 10, its coefficient is hard to separate from theirs."),`
- [x] 397: `HelpEntry("Association, not cause", "In observational data, an effect may come from something that was not measured."),`
- [x] 401: `HelpEntry("How the results were checked", "Every model is compared with R and Python on the same data, number by number. No package used for these checks has the two Lind…`
- [x] 402: `HelpEntry("Why numbers can differ", "Statistics programs define a few things differently. If a result here does not match another program, look for one of the reasons bel…`
- [x] 403: `HelpEntry("Tied durations in Cox", "This app uses Efron's method, as R does. Some programs use Breslow's by default, so their results can differ slightly."),`
- [x] 404: `HelpEntry("Exponential and Weibull", "This app shows effects on the duration, so a positive coefficient means a longer one. Some programs show effects on the hazard inste…`
- [x] 405: `HelpEntry("AIC and BIC in linear regression", "This app counts the error variance as a parameter, as R does. Programs that leave it out show an AIC that is lower by 2."),`
- [x] 406: `HelpEntry("Linear mixed effects", "Linear regression with a random intercept or random slopes is the model that other programs call a linear mixed effects model. This app…`
- [x] 407: `HelpEntry("Random intercept and slopes", "The linear mixed-effects model needs no approximation. For the other models the app integrates over the random effects until the…`
- [x] 408: `HelpEntry("Random intercept in Cox", "This is a normal shared frailty, estimated with the Laplace approximation of the integrated partial likelihood, as in R's coxme. Som…`
- [x] 409: `HelpEntry("Random parameters", "Results of simulated models depend on the draws. Programs use different numbers and kinds of draws, so results agree only roughly unless b…`
- [x] 410: `HelpEntry("Dispersion in CMP", "Here ν above 1 means less variation than Poisson. Some programs report 1/ν instead."),`
- [x] 411: `HelpEntry("Quartiles", "They follow the rule used by R, Python and Excel. Other rules give slightly different values."),`
- [x] 412: `HelpEntry("NB–Lindley and Bayesian studies", "The Lindley parameter θ and the constant both set the average count, and data can hardly tell them apart. Bayesian studies h…`
- [x] 413: `HelpEntry("Reference categories", "The app starts with the first category. A program that starts with another one shows different coefficients for the same model. Change …`

### [GuideViews.swift](../App/OpenAnalysisStudio/GuideViews.swift) (467 lines, 11 items)

- [x] 89: `var entry: HelpEntry { HelpEntry(title, purpose) }`
- [x] 320: `Button { isShowingSheet = true } label: { ExamplePreview(sheet: sheet) }`
- [x] 322: `.help("Click to see the whole sheet")`
- [x] 323: `.accessibilityLabel("View the whole example sheet")`
- [x] 325: `Button("View All \(sheet.rows.count) Rows", systemImage: "tablecells") { isShowingSheet = true }`
- [x] 326: `ExampleSaveMenu(sheet: sheet)`
- [x] 444: `ExampleSaveMenu(sheet: sheet)`
- [x] 446: `Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)`
- [x] 458: `Menu("Save Example", systemImage: "square.and.arrow.down") {`
- [x] 459: `if !sheet.hasDates { Button("As Excel…") { SavePanel.save(TableExport.excel([sheet.table]), name: name, type: .xlsx) } }`
- [x] 460: `Button("As CSV…") { SavePanel.save(TableExport.csv([sheet.table], hasTitles: false), name: name, type: .commaSeparatedText) }`

### [Examples.swift](../App/OpenAnalysisStudio/Examples.swift) (111 lines, 5 items)

- [x] 58: `Button("Show Guide", systemImage: "book") {`
- [x] 62: `.help("Open the guide of this example in Help")`
- [x] 64: `Button("Close Example", systemImage: "xmark", action: model.removeData)`
- [x] 65: `.help("Clear the example, to open your own data")`
- [x] 88: `Button("Try This Example", systemImage: "play.fill") {`

### [ExampleData.swift](../App/OpenAnalysisStudio/ExampleData.swift) (616 lines, 0 items)

- [x] No controls: port or share its logic, and check it with a test.

## Mac app settings outside the code

- [ ] Opens `.xlsx`, `.csv` and `.tsv` from "Open with" *Built, not tried by hand yet.*
- [x] Owns the file type `.oasmodel`, opened by a double click
- [x] App icon
- [x] Version number shown in About
- [ ] Installer or disk image, signed
- [x] Smallest window 940 × 560, first size 1240 × 780; Help 640 × 420, 860 × 640
- [x] Light and dark appearance follow the system
