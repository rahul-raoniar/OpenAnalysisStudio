using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;

namespace OpenAnalysisStudio;

/// <summary>The Fitted Models screen: every model of the open data, to open again, rename, save or put side by side.</summary>
public sealed class FittedView : UserControl
{
    /// <summary>A model was opened.</summary>
    public event Action? Opened;
    public event Action? Removed;

    private readonly StackPanel rows = new(), empty = new() { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center, MaxWidth = 460 };
    private readonly TextBlock intro = Ui.Text("", isQuiet: true), note = Ui.Note("");
    private readonly Button save = new() { HorizontalAlignment = HorizontalAlignment.Left };
    private readonly CardsView cards = new();
    private readonly ScrollViewer page;
    private string shape = "";
    private bool isUpdating;
    public FittedState? State { get; private set; }

    public FittedView()
    {
        note.Margin = new Thickness(0, 6, 0, 18);
        AutomationProperties.SetAutomationId(save, "saveModels");
        save.Click += async (_, _) => await Ui.SaveModels(Window.GetWindow(save), "");
        page = Ui.Page(new StackPanel { Children = { Ui.Card("Fitted models", null, intro, rows), save, note, cards } });
        var title = Ui.Text("No fitted models yet", 20, true);
        title.HorizontalAlignment = HorizontalAlignment.Center;
        var words = Ui.Text("Every model you fit is kept here until you open other data or close the app. You can save them to open again later.", isQuiet: true);
        words.TextAlignment = TextAlignment.Center;
        var go = new Button { Content = "Go to Model", HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 10, 0, 0) };
        go.Click += (_, _) => ((MainWindow)Window.GetWindow(this)).Show("model");
        foreach (var x in new UIElement[] { title, words, go }) empty.Children.Add(x);
        Content = new Grid { Children = { page, empty } };
    }

    public void Refresh() => Show(Engine.Ask<FittedState>(new { action = "fitted" })!);

    public void Set(string field, string value = "")
    {
        if (isUpdating) return;
        Show(Engine.Ask<FittedState>(new { action = "fittedSet", field, value })!);
        if (field.StartsWith("open.", StringComparison.Ordinal)) Opened?.Invoke();
        if (field.StartsWith("remove.", StringComparison.Ordinal)) Removed?.Invoke();
    }

    private void Show(FittedState s)
    {
        State = s;
        (page.Visibility, empty.Visibility) = s.Entries.Length == 0 ? (Visibility.Collapsed, Visibility.Visible) : (Visibility.Visible, Visibility.Collapsed);
        // The rows stay while only a name or a tick changes, so that typing goes on.
        var now = string.Join("|", s.Entries.Select(e => e.Id));
        isUpdating = true;
        if (now != shape) { shape = now; Build(s); }
        for (var i = 0; i < s.Entries.Length; i++) Update[i](s.Entries[i]);
        isUpdating = false;
        (intro.Text, note.Text, save.Content) = (s.Intro, s.SaveNote, s.SaveTitle);
        cards.Show(s.Cards, now);
    }

    private readonly List<Action<FittedEntry>> Update = [];

    private void Build(FittedState s)
    {
        rows.Children.Clear();
        Update.Clear();
        foreach (var e in s.Entries)
        {
            var tick = new CheckBox { MinWidth = 0, VerticalAlignment = VerticalAlignment.Center };
            tick.Checked += (_, _) => Set($"tick.{e.Id}", "true");
            tick.Unchecked += (_, _) => Set($"tick.{e.Id}", "false");
            var name = new TextBox { Text = e.Name, FontWeight = FontWeights.SemiBold, BorderThickness = new Thickness(0), Background = System.Windows.Media.Brushes.Transparent, Padding = new Thickness(4, 2, 4, 2), ToolTip = "Click to rename" };
            AutomationProperties.SetName(name, "Name");
            name.TextChanged += (_, _) => Set($"name.{e.Id}", name.Text);
            var about = Ui.Note(e.Description);
            about.Margin = new Thickness(4, 0, 0, 0);
            var measure = Ui.Text(e.Measure ?? "", isQuiet: true);
            (measure.Margin, measure.VerticalAlignment, measure.TextWrapping) = (new Thickness(14, 0, 14, 0), VerticalAlignment.Center, TextWrapping.NoWrap);
            var open = new Button { Content = "Open" };
            open.Click += (_, _) => Set($"open.{e.Id}");
            var remove = new Button { Content = "\uE711", FontSize = 11, Padding = new Thickness(8), Margin = new Thickness(6, 0, 0, 0), ToolTip = "Remove from the list" };
            remove.SetResourceReference(FontFamilyProperty, "Icons");
            remove.Click += (_, _) => Set($"remove.{e.Id}");
            Update.Add(n =>
            {
                (tick.IsChecked, tick.IsEnabled) = (n.IsTicked, n.CanTick);
                if (!name.IsKeyboardFocusWithin && name.Text != n.Name) name.Text = n.Name;
                AutomationProperties.SetName(tick, $"Show {n.Name} side by side");
                AutomationProperties.SetName(open, $"Open {n.Name}");
                AutomationProperties.SetName(remove, $"Remove {n.Name} from the list");
            });
            var side = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center, Children = { measure, open, remove } };
            var row = new DockPanel { Margin = new Thickness(0, 8, 0, 8) };
            DockPanel.SetDock(tick, Dock.Left);
            DockPanel.SetDock(side, Dock.Right);
            foreach (var x in new UIElement[] { tick, side, new StackPanel { Children = { name, about } } }) row.Children.Add(x);
            var line = new Border { Child = row, BorderThickness = new Thickness(0, rows.Children.Count == 0 ? 0 : 1, 0, 0) };
            line.SetResourceReference(Border.BorderBrushProperty, "DividerStrokeColorDefaultBrush");
            rows.Children.Add(line);
        }
    }
}
