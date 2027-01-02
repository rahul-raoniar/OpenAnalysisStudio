# Plan for the Windows app

**Goal:** a Windows `.exe` that does everything the Mac app 0.11.1 does, with the same Swift engine and so the same numbers.
"Everything" is the list in [PARITY.md](PARITY.md): 896 boxes taken from all 53 Swift files of the Mac app. The app is finished when every
box is ticked, or the difference is written down below and accepted.

## 1. Design

```
 Windows screens (C#, WPF, .NET 10)          new
        │  JSON messages, in the same process
 OASBridge.dll (Swift)                       new, thin
        │
 OASApp (Swift): choices, rules, tables, guides     moved out of the Mac app, shared by both
        │
 OASModels, OASDistributions, OASData, OASCore      the engine, as it is
```

| Part | Choice | Why |
| --- | --- | --- |
| Engine | The existing Swift package, built as a DLL | One engine, so the checks against R and Python count for both apps |
| Screens | WPF on .NET 10 | Mature, accessible, and already used for PARAFAC Studio. SwiftUI does not exist on Windows, and Swift's own Windows interface libraries are less proven |
| Plots | One drawing layer on SkiaSharp | The same code draws the screen, the PNG at any DPI and a sharp PDF, as Swift Charts does on the Mac |
| Installer | Inno Setup, one `Setup.exe` | Already used for PARAFAC Studio |

**State stays in Swift.** The screens send an action ("use this variable as the outcome") and receive what to show: choices, which are allowed,
warnings and results. The many small rules of the Mac app, such as which variables suit a model and what is cleared when a type changes,
are then used, not written again.

**What is shared.** The rules stand in `Engine/Sources/OASApp/Shared`, which the Mac project also compiles. Still in the Mac app: `AppModel` and the page layout of `SeriesReport`. The files without views were: `AppModel`, `ModelDraft`, `SeriesDraft`, `ModelResult`, `ResultTables`, `SeriesReport`,
`PlotContent`, `PlotDesign`, `TestInfo`, `TestReport`, `DistributionFitter`, `DistributionInfo`, `ExampleData`. They need small changes,
such as colors that do not come from SwiftUI. Rules that sit inside view files (`CountStudyScreen`, `BeforeAfterCards`, `PlotHover`, `GuideViews`,
`SeriesGuide`, `TestGuide`, `PlotGuide`, `HelpWindow`) have to be separated from the views first.

## 2. Mac features that need a Windows counterpart

| Mac | Windows |
| --- | --- |
| DEFLATE from Apple's Compression | `Inflate.swift`, written and tested with real workbooks |
| Accelerate | The engine's own Swift backend. The validation already runs it beside Accelerate. Measure its speed; add OpenBLAS only if it is too slow |
| Swift Charts | Own drawing (`PlotDrawing.cs`): bars, lines, areas, points, rules, rectangles, pie sectors, log axes, legends, small multiples |
| Hover on plots | Nearest value, guide line, click to keep, drag to sum up, free or full-height selection; never in saved images |
| Save Plot panel | PNG and PDF, cm or inches, 72 to 1,200 DPI, text sizes, axis labels, limit of 150 million pixels, DPI stored in the PNG, settings remembered |
| Report to PDF (Core Graphics) | The same page layout with SkiaSharp, Letter or A4 by region |
| Report to Word, tables to Excel and CSV | Already in the engine, without Apple code |
| Copy Table as HTML and text | Windows `CF_HTML` and text, tested by pasting into Word and Excel |
| SF Symbols and the system font | Segoe Fluent Icons and Segoe UI. Apple's license does not allow its symbols on Windows |
| ⌘O, ⌘S, ⌘Return, ⌘?, Esc | Ctrl+O, Ctrl+S, Ctrl+Enter, F1, Esc |
| Menu bar, three windows | A menu in the main window, and Help and About windows |
| `.oasmodel` file type, Open with | Registered by the installer. A second start hands the file to the open window |
| VoiceOver labels, reduced motion | UI Automation names for Narrator, and the Windows animation setting |
| Text such as "your Mac", "⌘O", "Finder" | Words for each system, kept in one place |
| Sandbox | None. The app makes no network requests, and keeps to that |
| Notarised DMG | Signed `Setup.exe`. Needs a code-signing certificate; without one, Windows warns about an unknown publisher |

Saved models must open in both directions: a `.oasmodel` from the Mac on Windows, and the reverse.

## 3. Steps

Each step ends with its boxes ticked in PARITY.md and with something that can be run.

1. **Engine on Windows.** Build, all tests, `.xlsx`, speed of the Swift backend. Add a Windows job to GitHub's tests.
   *Done when* every engine test passes, including the slow ones with random parameters.
2. **Shared app layer and bridge.** `OASApp` and `OASBridge.dll`; open, fit, progress, stop, errors.
   *Done when* a small C# program opens a file, fits a model, shows progress, stops a fit, and prints the same numbers as `oas-validate`.
3. **First `.exe`.** Window, sidebar with its 10 screens, menus, dialogs, drag and drop, Data, Data Types, Descriptive Statistics, and the installer.
   *Done when* `Setup.exe` works on a computer without Swift or .NET. Packaging comes this early because it is where surprises are likely.
   *Built and tested on the computer it was made on. The icon is drawn from the Mac one by `make-icon.py`. Still to do: a computer without Swift or .NET.*
4. **Plots.** The drawing layer, Visualize with all 18 plots and every option, hover, Save Plot, Copy Image.
5. **Hypothesis Tests and Distribution Fitter.** 77 tests with their settings, 55 distributions, rankings, simulated p-values, reports.
   *Built, with all 77 tests and 55 distributions run in the app.*
6. **Models.** All families, exposure, censoring, interactions, related rows, random effects and parameters, before and after, comparison, progress and Stop.
7. **Results and Fitted Models.** Coefficients, tests and VIF, marginal effects, plots, predictions, plain words, more draws, side by side, renaming, saving and opening `.oasmodel`, Word, PDF, Excel and CSV.
8. **Time series and Before and After.** 15 time series choices with forecasts, system models and rankings; the three count methods.
   *Built, with all 15 time series examples fitted, reported, saved and opened again in the app.*
9. **Help, guides and examples.** 10 topics, search, a guide for every model, test and plot, example sheets, Try This Example.
   *Built, with all 148 pages opened in the app and every example tried from them. Words that only fit the Mac are replaced in `WindowsWords`, and a test checks that none is left.*
10. **Full check and release.** See below; then icon, version, signing, README and download.

## 4. How "nothing skipped" is checked

- **Numbers:** the engine tests against the saved R and Python results, run on Windows. The same quantities again through the bridge for a sample of every model family.
- **Lists:** a test compares the models, tests, distributions, plots and Help entries that the Windows app shows with the lists in the engine. One that is missing fails the test.
- **Examples:** every guide's example is opened and run in the Windows app. That covers each model, test and plot at least once.
- **Files:** Word, PDF, Excel, CSV, PNG and `.oasmodel` from both apps, for the same data, compared side by side. This needs someone with the Mac app.
- **Screens:** each one beside its Mac screenshot, in light and dark, at 100% and 200% scaling, by keyboard and with Narrator.
- **Later Mac versions:** PARITY.md is made again and compared, so that new features show up as new boxes.

## 5. Risks

| Risk | What is done about it |
| --- | --- |
| The Swift backend may be slow for long fits | Measured in step 1, before any screen is built |
| The last digits can differ with another math library | The tolerance of the tests (0.000001) decides, on Windows too |
| Moving files out of the Mac app can break it, and it cannot be built on Windows | Small pull requests, a GitHub job that builds the Mac app (today only the engine is built there), and a check by Rahul |
| Swift's runtime has to travel with the app | Tested in step 3 on a clean computer |
| The Mac app keeps changing meanwhile | Parity is fixed to 0.11.1, and newer features are added after that |

## 6. Decisions needed

1. **Share the rules with the Mac app:** decided, they are shared. The Mac app has to be built and tried on a Mac before this is merged.
2. **Code-signing certificate** for the release, before step 10.
3. **Oldest Windows version.** Proposed: Windows 10 22H2 and Windows 11, 64-bit Intel and AMD. To be confirmed by a test in step 3.
