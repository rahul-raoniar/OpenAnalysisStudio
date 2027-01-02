#if DEBUG
using System.IO;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace OpenAnalysisStudio;

/// <summary>For checks while developing: set OAS_SHOTS to a folder to get a picture of every screen that is ready, then the app closes.</summary>
public static class Shots
{
    public static async Task Take(MainWindow window, string folder)
    {
        foreach (var step in Environment.GetEnvironmentVariable("OAS_STEPS") is null ? new[] { "data", "types", "statistics", "visualize", "model" } : [])
        {
            window.Show(step);
            await Picture(window, folder, step);
        }
        // Every plot with the example of its guide: on screen for the first ones, and as it is saved.
        if (Environment.GetEnvironmentVariable("OAS_PLOTS") is { Length: > 0 })
        {
            foreach (var kind in new[] { "histogram", "density", "cumulative", "quantiles", "box", "violin", "strip", "means", "bar", "pie", "scatter", "bubble", "line", "heatmap", "correlation", "cramersV", "theilsU", "timeSeries" })
            {
                await window.OpenExample("plot", kind);
                await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                for (var i = 0; i < 100 && !window.VisualizeScreen.IsReady; i++) await Task.Delay(50);
                var plot = window.VisualizeScreen.Shown ?? throw new InvalidOperationException(kind + " was not drawn");
                File.WriteAllBytes(Path.Combine(folder, $"plot_{kind}.png"), PlotImage.Png(plot, new PlotOptions { DotsPerInch = 100, XLabel = plot.XLabel, YLabel = plot.YLabel }));
                File.WriteAllBytes(Path.Combine(folder, $"plot_{kind}.pdf"), PlotImage.Pdf(plot, new PlotOptions { XLabel = plot.XLabel, YLabel = plot.YLabel }));
                File.AppendAllLines(Path.Combine(folder, "hover.txt"), window.VisualizeScreen.Plot.Probe());
                if (kind == "scatter")
                {
                    var save = new SavePlotWindow(plot, "scatter", true) { Owner = window };
                    save.Show();
                    await Picture(save, folder, "save");
                    save.Close();
                }
                if (kind is "scatter" or "bar") await Picture(window, folder, "screen_" + kind);
            }
        }
        // Harder choices, one set per line: the plot, then field=value pairs.
        if (Environment.GetEnvironmentVariable("OAS_VARIANTS") is { Length: > 0 } variants)
        {
            var number = 0;
            foreach (var line in File.ReadAllLines(variants))
            {
                var parts = line.Split(';');
                if (Path.IsPathRooted(parts[0])) { await Engine.AskAsync<object>(new { action = "open", path = parts[0] }); Engine.Ask<PlotState>(new { action = "plotKind", name = parts[1] }); parts = parts[1..]; }
                else await window.OpenExample("plot", parts[0]);
                PlotState? state = null;
                foreach (var pair in parts.Skip(1)) state = Engine.Ask<PlotState>(new { action = "plotSet", field = pair.Split('=')[0], value = pair.Split('=')[1] });
                number++;
                if (state?.Problem is { } problem) { File.AppendAllText(Path.Combine(folder, "variants.txt"), $"{number} {line}: {problem}\n"); continue; }
                var plot = await Engine.AskAsync<PlotContent>(new { action = "plotDraw" });
                File.WriteAllBytes(Path.Combine(folder, $"variant_{number:00}.png"), PlotImage.Png(plot!, new PlotOptions { DotsPerInch = 100, XLabel = plot!.XLabel, YLabel = plot.YLabel }));
            }
        }
        // Every test with the example of its guide, on screen, and the reports of the first ones in every format.
        if (Environment.GetEnvironmentVariable("OAS_TESTS") is { Length: > 0 })
        {
            var log = Path.Combine(folder, "tests.txt");
            var number = 0;
            foreach (var t in Engine.Ask<TestList>(new { action = "tests" })!.Families.SelectMany(f => f.Topics).SelectMany(t => t.Tests))
            {
                await window.OpenExample("test", t.Id);
                await Settle(window, () => window.TestsScreen.IsReady);
                TestResult? r = null;
                try { r = Engine.Ask<TestResult>(new { action = "testRun" }); }
                catch (EngineException e) { File.AppendAllText(log, $"PROBLEM {t.Id}: {e.Message}\n"); }
                if (r is null) continue;
                File.AppendAllText(log, $"ok {t.Id} tables={r.Tables.Length}: {r.Conclusion} | {r.Citation}\n");
                if (number++ % 7 == 0 || t.Id is "jonckheere" or "goodnessOfFit" or "hotellingOne" or "logRank") await Picture(window, folder, "test_" + t.Id);
                if (number == 1) await Reports("test", folder);
            }
            Engine.Ask<TestState>(new { action = "testChoose" });
            window.Show("data");
            window.Show("tests");
            await Picture(window, folder, "test_chooser");
        }
        // Every distribution: one line per variable, as file;name of the variable;areCounts.
        if (Environment.GetEnvironmentVariable("OAS_FITS") is { Length: > 0 } fits)
        {
            var log = Path.Combine(folder, "fits.txt");
            foreach (var line in File.ReadAllLines(fits))
            {
                var parts = line.Split(';');
                await window.Open(parts[0]);
                window.Show("distributions");
                var state = window.DistributionsScreen.State!;
                var id = state.Form[0].Fields[0].Options.First(o => o.Title == parts[1]).Id;
                foreach (var (field, value) in new[] { ("variable", id), ("scope", "all"), ("areCounts", parts[2]) }) Engine.Ask<FitterState>(new { action = "fitterSet", field, value });
                Engine.Ask<FitterState>(new { action = "fitterStart" });
                window.DistributionsScreen.Refresh(false);
                var clock = System.Diagnostics.Stopwatch.StartNew();
                await Settle(window, () => window.DistributionsScreen.State is { IsFitting: false });
                File.AppendAllText(log, $"{parts[1]}: fitted after {clock.Elapsed.TotalSeconds:0.0} s\n");
                await Settle(window, () => window.DistributionsScreen.IsReady);
                File.AppendAllText(log, $"{parts[1]}: p-values after {clock.Elapsed.TotalSeconds:0.0} s\n");
                var r = window.DistributionsScreen.State!.Result;
                if (r is null) { File.AppendAllText(log, $"PROBLEM {line}: {window.DistributionsScreen.State.Problem}\n"); continue; }
                File.AppendAllText(log, $"== {parts[1]} fitted={r.Rows.Length} skipped={r.Skipped.Length}: {string.Join(" ", r.Sentences)}\n");
                foreach (var row in r.Rows) File.AppendAllText(log, $"fit {row.Id} {string.Join(" ", row.Values)} p={row.P} {row.State}\n");
                foreach (var row in r.Skipped) File.AppendAllText(log, $"skip {row.Name}: {row.Reason}\n");
                // Every one is shown once, with its plots.
                foreach (var row in r.Rows)
                {
                    Engine.Ask<FitterState>(new { action = "fitterSet", field = "shown", value = row.Id });
                    var plots = await Engine.AskAsync<FitPlot[]>(new { action = "fitterPlots" }) ?? [];
                    foreach (var p in plots) PlotImage.Png(p.Plot, new PlotOptions { DotsPerInch = 72, XLabel = p.Plot.XLabel, YLabel = p.Plot.YLabel });
                    if (plots.Length == 0) File.AppendAllText(log, $"PROBLEM no plots for {row.Id}\n");
                }
                Engine.Ask<FitterState>(new { action = "fitterSet", field = "shown", value = r.Rows[0].Id });
                window.DistributionsScreen.Refresh(false);
                await Settle(window, () => window.DistributionsScreen.IsReady);
                await Picture(window, folder, "fit_" + parts[1]);
                await Reports("distributions", folder, parts[1]);
            }
        }
        // Every model with the example of its guide: names separated by commas, or "all". Each section is drawn, and every report is written for the first.
        if (Environment.GetEnvironmentVariable("OAS_MODELS") is { Length: > 0 } models)
        {
            window.Asks = false;
            var log = Path.Combine(folder, "models.txt");
            foreach (var name in models.Split(','))
            {
                await window.OpenExample("model", name);
                await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                await Picture(window, folder, $"model_{name}");
                var state = Engine.Ask<ModelState>(new { action = "model" })!;
                if (!state.IsReady) { File.AppendAllText(log, $"PROBLEM {name}: {state.Advice}\n"); continue; }
                var clock = System.Diagnostics.Stopwatch.StartNew();
                window.ModelScreen.StartFit();
                while (window.Status is { IsFitting: true }) { await Task.Delay(50); if (clock.Elapsed.TotalSeconds is > 2 and < 2.1) await Picture(window, folder, $"fitting_{name}"); }
                if (window.Status?.Error is { } error) { File.AppendAllText(log, $"PROBLEM {name}: {error}\n"); continue; }
                await Settle(window, () => window.ResultsScreen.IsReady && window.ResultsScreen.State is not null);
                var sections = window.ResultsScreen.State!.Sections.Select(s => s.Id).ToArray();
                var counts = new List<string>();
                foreach (var section in sections)
                {
                    await window.ResultsScreen.Choose("section", section);
                    var r = window.ResultsScreen.State!;
                    counts.Add($"{section}={r.Cards.Length}");
                    if (r.Cards.Length == 0) File.AppendAllText(log, $"PROBLEM {name}: {section} is empty\n");
                    await window.ResultsScreen.Picture(folder, $"result_{name}_{section}");
                }
                await Reports("model", folder, "_" + name);
                File.AppendAllText(log, $"ok {name} {clock.Elapsed.TotalSeconds:0.0}s {window.ResultsScreen.State!.Title}: {string.Join(" ", counts)}\n");
            }
        }
        // Every time series model with its example: every choice is made once, then it is fitted, drawn and reported.
        if (Environment.GetEnvironmentVariable("OAS_SERIES") is { Length: > 0 } series)
        {
            window.Asks = false;
            var log = Path.Combine(folder, "series.txt");
            void Say(string text) => File.AppendAllText(log, text + "\n");
            ModelState Now() => Engine.Ask<ModelState>(new { action = "model" })!;
            foreach (var kind in series.Split(','))
            {
                await window.OpenExample("series", kind);
                var (tried, seen) = (0, new HashSet<string>());
                // Choices that appear only after another one are tried while they are there.
                void Try(Field f)
                {
                    if (!f.Id.StartsWith("s.", StringComparison.Ordinal) || !seen.Add(f.Id)) return;
                    string[] values = f.Kind switch { "toggle" => ["false", "true"], "choice" => [.. f.Options.Select(o => o.Id).Take(12)], "stepper" => [$"{f.Low}", $"{f.High}"], "number" => ["4", ""], _ => [] };
                    foreach (var value in values.Append(f.Value))
                    {
                        var fields = Engine.Ask<ModelState>(new { action = "modelSet", field = f.Id, value })!.Form.SelectMany(s => s.Fields).ToList();
                        var got = fields.FirstOrDefault(x => x.Id == f.Id);
                        tried++;
                        if (got is null || got.Value != value && !(double.TryParse(got.Value, out var a) && double.TryParse(value, out var b) && a == b)) Say($"PROBLEM {kind}: {f.Id}={value} gives {got?.Value ?? "nothing"}");
                        foreach (var x in fields) Try(x);
                    }
                }
                foreach (var f in Now().Form.SelectMany(s => s.Fields).ToList()) Try(f);
                await window.OpenExample("series", kind);
                await Picture(window, folder, $"series_{kind}");
                if (!Now().IsReady) { Say($"PROBLEM {kind}: {Now().Advice}"); continue; }
                var clock = System.Diagnostics.Stopwatch.StartNew();
                window.ModelScreen.StartFit();
                await Settle(window, () => window.Status is { IsFitting: false });
                if (window.Status?.Error is { } error) { Say($"PROBLEM {kind}: {error}"); continue; }
                await Settle(window, () => window.ResultsScreen.IsReady && window.ResultsScreen.State is not null);
                var r = window.ResultsScreen.State!;
                Say($"ok {kind} {clock.Elapsed.TotalSeconds:0.0}s tried={tried} {r.Title} [{string.Join("; ", r.Cards.Select(c => c.Title))}]");
                await window.ResultsScreen.Picture(folder, $"result_{kind}");
                if (r.IsComparison)
                {
                    await window.ResultsScreen.Choose("open", r.Cards[0].Parts[0].Opens[0]);
                    window.ResultsScreen.Tell();
                    Say($"opened {window.ResultsScreen.State!.Title} back={window.ResultsScreen.State.CanGoBack} notes={window.ResultsScreen.State.Notes.Length}");
                    await window.ResultsScreen.Choose("ahead", "");
                    window.ResultsScreen.Tell();
                    await Settle(window, () => window.Status is { IsFitting: false } && window.ResultsScreen.IsReady);
                    await Settle(window, () => window.ResultsScreen.State!.Notes.Length == 0);
                    Say($"ahead {window.ResultsScreen.State!.Title}");
                    await window.ResultsScreen.Picture(folder, $"result_{kind}_ahead");
                }
                if (r.Cards.Any(c => c.Title == "What a shock does"))
                    foreach (var choice in new[] { "series.shock", "series.explained" }) await window.ResultsScreen.Choose(choice, "1");
                await window.ResultsScreen.Choose("series.isNear", "false");
                await Reports("model", folder, "_" + kind);
                Engine.Ask<bool>(new { action = "modelsSave", name = "", path = Path.Combine(folder, kind + ".oasmodel") });
                var title = window.ResultsScreen.State!.Title;
                await window.Open(Path.Combine(folder, kind + ".oasmodel"));
                await Settle(window, () => window.ResultsScreen.IsReady);
                Say($"again {kind}: kept={window.Status!.Kept} same={window.Status.Kept != 1 || window.ResultsScreen.State!.Title == title}");
                window.Show("fitted");
                var all = window.FittedScreen.State!;
                foreach (var e in all.Entries) window.FittedScreen.Set($"tick.{e.Id}", "true");
                Say($"fitted {string.Join("; ", all.Entries.Select(e => $"{e.Name} | {e.Description} | {e.Measure}"))} {string.Join(" ", window.FittedScreen.State!.Cards.SelectMany(c => c.Parts).Select(p => p.Text))}");
            }
        }
        if (Environment.GetEnvironmentVariable("OAS_THEME") is { Length: > 0 } look) { Application.Current.ThemeMode = look == "light" ? ThemeMode.Light : ThemeMode.Dark; await Task.Delay(400); }
        // Every page of Help: its picture, its words, and the examples that it opens; then some searches.
        if (Environment.GetEnvironmentVariable("OAS_HELP") is { Length: > 0 } wanted)
        {
            window.Asks = false;
            var log = Path.Combine(folder, "help.txt");
            var pages = Engine.Ask<HelpList>(new { action = "helpList" })!.Sections.SelectMany(s => s.Groups).SelectMany(g => g.Pages).Select(p => p.Id).Distinct().Where(p => wanted.Split(',').Any(p.StartsWith)).ToArray();
            foreach (var id in pages)
            {
                var help = HelpWindow.Open(id);
                var page = help.Page!;
                await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                help.Picture(Path.Combine(folder, id + ".png"));
                var open = "";
                if (page.ExampleName.Length > 0)
                {
                    await window.OpenExample(page.ExampleName, page.ExampleKind);
                    await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                    open = $"{((Step)window.Steps.SelectedItem).Id} guide={window.Guide} help={window.HelpTopic}";
                    if (window.Guide != id) open = "PROBLEM " + open;
                    var sheet = Engine.Ask<HelpSheet>(new { action = "helpSheet", name = id })!;
                    Engine.Ask<bool>(new { action = "helpSave", name = id, format = sheet.HasDates ? "csv" : "xlsx", path = Path.Combine(folder, "sheet." + (sheet.HasDates ? "csv" : "xlsx")) });
                    var again = Engine.Ask<DataFile>(new { action = "open", path = Path.Combine(folder, "sheet." + (sheet.HasDates ? "csv" : "xlsx")) })!;
                    if (again.RowCount != sheet.Rows.Length || !again.Variables.Select(v => v.Name).SequenceEqual(sheet.Headers)) open += " PROBLEM sheet";
                }
                File.AppendAllText(log, $"{id} | {page.Title} | {page.Blocks.Length} parts | {open}\n");
                File.AppendAllText(Path.Combine(folder, "words.txt"), string.Join("\n", page.Blocks.SelectMany(b => b.Rows.SelectMany(r => r).Prepend(b.Text))) + "\n");
            }
            if (wanted.Contains("topic"))
            {
                var help = HelpWindow.Open("topic.start");
                foreach (var query in new[] { "ctrl", "holt-winters", "welch", "random slopes", "nothing like this", "mac" })
                {
                    help.Find(query);
                    await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                    File.AppendAllText(log, $"search {query}: {help.MatchCount}\n");
                    help.Picture(Path.Combine(folder, "search_" + query.Replace(' ', '_') + ".png"));
                }
                help.Go("test.welchT");
                await Picture(help, folder, "window_help");
                await window.OpenExample("test", "welchT");
                await Picture(window, folder, "window_main");
                var about = new AboutWindow { Owner = window };
                about.Show();
                await Picture(about, folder, "window_about");
                about.Close();
                var sheet = new SheetWindow("plot.scatter") { Owner = help };
                sheet.Show();
                await Picture(sheet, folder, "window_sheet");
                sheet.Close();
                var question = new QuestionWindow("Open the example in place of your data?", "Your data, choices and fitted models are cleared from the app. The file on your computer is not changed.", ["Save Fitted Models First…", "Open Example"]) { Owner = window };
                question.Show();
                await Picture(question, folder, "window_question");
                question.Close();
            }
        }
        // Steps in a file: example NAME | set FIELD=VALUE | fit | result FIELD=VALUE | picture NAME | page NAME | settle
        if (Environment.GetEnvironmentVariable("OAS_STEPS") is { Length: > 0 } steps)
        {
            window.Asks = false;
            foreach (var line in File.ReadAllLines(steps))
            {
                var at = line.IndexOf(' ');
                var (verb, rest) = at < 0 ? (line, "") : (line[..at], line[(at + 1)..]);
                var pair = rest.Split('=', 2);
                switch (verb)
                {
                    case "example": await window.OpenExample("model", rest); break;
                    case "open": await window.Open(rest); File.AppendAllText(Path.Combine(folder, "steps.txt"), $"{line}: {((Step)window.Steps.SelectedItem).Id} kept={window.Status!.Kept}\n"); break;
                    case "show": window.Show(rest); break;
                    case "sheet":
                        window.Sheets.SelectedItem = rest;
                        await Task.Delay(1500);
                        File.AppendAllText(Path.Combine(folder, "steps.txt"), $"{line}: shown={window.Sheets.SelectedItem} of {window.Sheets.Items.Count}, {window.Summary}\n");
                        break;
                    case "time":
                        var clock = System.Diagnostics.Stopwatch.StartNew();
                        window.Show(rest);
                        await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
                        File.AppendAllText(Path.Combine(folder, "steps.txt"), $"{line}: {clock.ElapsedMilliseconds} ms\n");
                        break;
                    case "series": await window.OpenExample("series", rest); break;
                    case "choices": await ResultsView.Picture((System.Windows.Controls.ScrollViewer)((System.Windows.Controls.DockPanel)window.ModelScreen.Content).Children[1], folder, rest); break;
                    case "scroll": ((System.Windows.Controls.ScrollViewer)window.StudyScreen.Content).ScrollToVerticalOffset(double.Parse(rest)); break;
                    case "saveModels": Engine.Ask<bool>(new { action = "modelsSave", name = pair[0], path = pair[1] }); break;
                    case "fitted":
                        window.Show("fitted");
                        window.FittedScreen.Set(pair[0], pair.Length > 1 ? pair[1] : "");
                        var f = window.FittedScreen.State!;
                        File.AppendAllText(Path.Combine(folder, "steps.txt"), $"{line}: {((Step)window.Steps.SelectedItem).Id} {f.SaveTitle} [{string.Join("; ", f.Entries.Select(e => $"{e.Name}, {e.Description}, {e.Measure}"))}] {string.Join(" / ", f.Cards.SelectMany(c => c.Parts).Where(p => p.Kind is "warning" or "note").Select(p => p.Text))}\n");
                        break;
                    case "study":
                        if (pair.Length == 1) await window.OpenExample("study"); else window.StudyScreen.Set(pair[0], pair[1]);
                        await Settle(window, () => window.StudyScreen.IsReady);
                        File.AppendAllText(Path.Combine(folder, "steps.txt"), $"{line}: saves={window.StudyScreen.Result!.CanSave} {string.Join(" / ", window.StudyScreen.Result.Cards.Select(c => c.Title))} :: {window.StudyScreen.Result.Cards[0].Parts[0].Text}\n");
                        break;
                    case "report": await Reports(rest, folder); break;
                    case "set":
                        var old = Engine.Ask<ModelState>(new { action = "modelSet", field = pair[0], value = pair[1] })!;
                        window.Show("data");
                        window.Show("model");
                        File.AppendAllText(Path.Combine(folder, "steps.txt"), $"{line}: ready={old.IsReady} {old.Summary} | {old.Advice} {old.Error}\n");
                        break;
                    case "fit": window.ModelScreen.StartFit(); break;
                    case "result": await window.ResultsScreen.Choose(pair[0], pair[1]); window.ResultsScreen.Tell(); break;
                    case "picture": await Picture(window, folder, rest); break;
                    case "page": await window.ResultsScreen.Picture(folder, rest); break;
                }
                if (verb is "fit" or "result" or "settle") await Settle(window, () => window.Status is { IsFitting: false, IsChecking: false } && window.ResultsScreen.IsReady);
                if (verb == "fit") File.AppendAllText(Path.Combine(folder, "steps.txt"), $"fit: {window.Status!.Error ?? "ok"} {window.ResultsScreen.State?.Title} notes={window.ResultsScreen.State?.Notes.Length}\n");
            }
        }
        Application.Current.Shutdown();
    }

    private static async Task Settle(MainWindow window, Func<bool> isReady)
    {
        await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
        for (var i = 0; i < 1200 && !isReady(); i++) await Task.Delay(50);
        if (!isReady()) throw new TimeoutException("The screen did not finish.");
    }

    private static async Task Reports(string name, string folder, string suffix = "")
    {
        var report = (await Engine.AskAsync<Report>(new { action = "report", name, version = Ui.Version }))!;
        foreach (var format in new[] { "docx", "pdf", "xlsx", "csv" }) await Task.Run(() => Ui.Write(name, report, format, Path.Combine(folder, $"{name}{suffix}.{format}")));
    }

    private static async Task Picture(Window window, string folder, string name)
    {
        await window.Dispatcher.InvokeAsync(() => { }, DispatcherPriority.ApplicationIdle);
            await Task.Delay(500);
            var content = (FrameworkElement)window.Content;
            var picture = new DrawingVisual();
            using (var c = picture.RenderOpen())
            {
                var area = new Rect(0, 0, content.ActualWidth, content.ActualHeight);
                c.DrawRectangle(window.TryFindResource("SolidBackgroundFillColorBaseBrush") as Brush ?? Brushes.White, null, area);
                c.DrawRectangle(new VisualBrush(content) { Stretch = Stretch.None, ViewboxUnits = BrushMappingMode.Absolute, Viewbox = area }, null, area);
            }
            var bitmap = new RenderTargetBitmap((int)content.ActualWidth, (int)content.ActualHeight, 96, 96, PixelFormats.Pbgra32);
            bitmap.Render(picture);
            var png = new PngBitmapEncoder();
            png.Frames.Add(BitmapFrame.Create(bitmap));
            using var file = File.Create(Path.Combine(folder, name + ".png"));
            png.Save(file);
    }
}
#endif
