using System.Text.Json;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Threading;

namespace OpenAnalysisStudio;

/// <summary>The Distribution Fitter screen: the values and distributions, their ranking, and the one that is shown with its plots.</summary>
public sealed class DistributionsView : UserControl
{
    private readonly FormView form = new() { IsWide = true };
    private readonly Button fit = new() { Content = "Fit Distributions" }, stop = new() { Content = "Stop", Margin = new Thickness(8, 0, 0, 0) };
    private readonly ProgressBar progress = new() { IsIndeterminate = true, Width = 120, Margin = new Thickness(12, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center };
    private readonly StackPanel above = new(), plots = new(), below = new();
    /// <summary>Asks how far the engine is. It works on its own, one p-value after another.</summary>
    private readonly DispatcherTimer watch = new() { Interval = TimeSpan.FromMilliseconds(250) };
    private FitterState? state;
    private string shown = "", plotted = "";
    private bool isExample, isDrawing;

    public DistributionsView()
    {
        fit.SetResourceReference(StyleProperty, "AccentButtonStyle");
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 12, 0, 0), Children = { fit, progress, stop } };
        var setup = Ui.Card("Choose the values and the distributions", null, Ui.Text("Fits distributions to one variable and ranks them, to see which one describes the values best."), form, buttons);
        Content = Ui.Page(new StackPanel { Children = { setup, above, plots, below } });
        form.Chosen += (field, value) => Set(field, value);
        fit.Click += (_, _) => Show(Engine.Ask<FitterState>(new { action = "fitterStart" }));
        stop.Click += (_, _) => Show(Engine.Ask<FitterState>(new { action = "fitterStop" }));
        watch.Tick += (_, _) => Show(Engine.Ask<FitterState>(new { action = "fitter" }));
    }

    public void Refresh(bool isExample)
    {
        this.isExample = isExample;
        Show(Engine.Ask<FitterState>(new { action = "fitter" }));
    }

    private void Set(string field, string value) => Show(Engine.Ask<FitterState>(new { action = "fitterSet", field, value }));

    private void Show(FitterState? new_)
    {
        if (new_ is null) { watch.Stop(); return; }
        state = new_;
        form.Show(state.Form);
        fit.IsEnabled = state.CanFit;
        stop.Visibility = progress.Visibility = state.IsFitting ? Visibility.Visible : Visibility.Collapsed;
        if (state.IsBusy && IsVisible) watch.Start(); else watch.Stop();
        // Drawn again only if something changed, so that the screen does not flicker while it waits.
        var now = isExample + (state.Problem ?? "") + JsonSerializer.Serialize(state.Result);
        if (now == shown) return;
        shown = now;
        above.Children.Clear();
        below.Children.Clear();
        if (state.Problem is { } problem) above.Children.Add(Ui.Card("Result", null, Ui.Text(problem, isQuiet: true)));
        if (state.Result is not { } r) { plots.Children.Clear(); plotted = ""; return; }
        above.Children.Add(Ui.Card("In plain words", Ui.SaveMenu("distributions"), [.. r.Sentences.Select(s => Ui.Selectable(s)), Ui.Note(r.Note)]));
        above.Children.Add(Ranking(r));
        if (r.Details is { } d)
        {
            UIElement[] parts = [Ui.Text(d.Use), Ui.Table(d.Parameters)];
            if (d.ParameterNote is { } note) parts = [.. parts, Ui.Note(note)];
            above.Children.Add(Ui.Card(d.Title, Ui.CopyTable(d.Parameters, d.Tests), [.. parts, new Border { Height = 12 }, Ui.Table(d.Tests), Ui.Note(d.TestNote)]));
        }
        if (r.Skipped.Length > 0)
            below.Children.Add(Ui.Card("Not fitted", null, Ui.Table(["Distribution", "Reason"], [.. r.Skipped.Select(s => new UIElement[] { new TextBlock { Text = s.Name, FontSize = 14 }, new TextBlock { Text = s.Reason, FontSize = 14, Opacity = 0.7, TextWrapping = TextWrapping.Wrap, MaxWidth = 560 } })])));
        if (r.Key != plotted) _ = Draw(r.Key);
    }

    private Border Ranking(FitResult r)
    {
        var criterion = new ComboBox { ItemsSource = r.Criteria, DisplayMemberPath = "Title", SelectedValuePath = "Id", SelectedValue = r.Criterion, MinWidth = 180 };
        AutomationProperties.SetName(criterion, "Rank by");
        criterion.SelectionChanged += (_, _) => { if (criterion.SelectedValue is string id && id != r.Criterion) Set("criterion", id); };
        var rank = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 10), Children = { new TextBlock { Text = "Rank by", FontSize = 14, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 12, 0) }, criterion } };
        static TextBlock Cell(string text) => new() { Text = text, FontSize = 14 };
        var rows = r.Rows.Select((row, i) =>
        {
            var name = Ui.Link(row.Title, () => Set("shown", row.Id));
            name.FontWeight = row.IsShown ? FontWeights.SemiBold : FontWeights.Normal;
            name.Inlines.InsertBefore(name.Inlines.FirstInline, new System.Windows.Documents.Run($"{i + 1}.  "));
            if (row.IsTop) name.Inlines.Add(new System.Windows.Documents.Run("  ★") { Foreground = Ui.Tint("orange") });
            UIElement p = row.State switch { "running" => new ProgressBar { IsIndeterminate = true, Width = 50 }, "open" => Ui.Link("Calculate", () => Set("simulate", row.Id)), _ => Cell(row.P ?? "–") };
            if (row.State == "failed") ((TextBlock)p).ToolTip = "Too few of the simulated samples could be used.";
            return (UIElement[])[name, .. row.Values.Select(Cell), p];
        }).ToList();
        var table = Ui.Table(r.Headers, rows, i => r.Rows[i].IsShown ? Ui.Tint("blue", 0.14) : null, i => Set("shown", r.Rows[i].Id));
        return Ui.Card("Ranking", Ui.CopyTable(r.Copy), rank, table, new Border { Height = 8 },
            Ui.Note("★ marks the distributions within 2 AICc units of the best, which the data cannot clearly tell apart. Click a row to see its parameters and plots."),
            Ui.Note("A small p-value speaks against a distribution. A large one does not prove that it is right, so do not rank by it."));
    }

    private async Task Draw(string key)
    {
        if (isDrawing) return;
        isDrawing = true;
        try
        {
            while (key != plotted)
            {
                var new_ = await Engine.AskAsync<FitPlot[]>(new { action = "fitterPlots" }) ?? [];
                plotted = key;
                plots.Children.Clear();
                foreach (var p in new_) plots.Children.Add(Ui.PlotCard(p, isExample));
                // Another distribution may have been chosen meanwhile.
                key = state?.Result?.Key ?? key;
            }
        }
        catch (EngineException) { plots.Children.Clear(); }
        finally { isDrawing = false; }
    }

#if DEBUG
    public bool IsReady => state is { IsBusy: false } && !isDrawing;
    public FitterState? State => state;
#endif
}
