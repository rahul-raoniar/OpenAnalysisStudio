using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;

namespace OpenAnalysisStudio;

/// <summary>The Model screen: the models of each group, the choices for them, and the button that fits them.</summary>
public sealed class ModelView : UserControl
{
    /// <summary>A calculation may have started.</summary>
    public event Action? Started;

    private readonly StackPanel chooser = new();
    private readonly FormView form = new() { IsWide = true, AsCards = true };
    private readonly TextBlock summary = Ui.Text("", 14, true), advice = Ui.Note("");
    private readonly ContentControl problem = new() { Focusable = false };
    private readonly Button fit = new() { MinWidth = 130, ToolTip = "Ctrl+Enter" };
    private ModelState? state;
    private string? group;
    private string chosen = "";
    private bool isFitting;

    public ModelView()
    {
        fit.SetResourceReference(StyleProperty, "AccentButtonStyle");
        AutomationProperties.SetAutomationId(fit, "fit");
        fit.Click += (_, _) => Fit();
        (summary.Margin, advice.Margin) = (new Thickness(0), new Thickness(0));
        var words = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 16, 0), Children = { problem, summary, advice } };
        var bar = new DockPanel { MaxWidth = 1000, Margin = new Thickness(24, 10, 24, 12) };
        DockPanel.SetDock(fit, Dock.Right);
        bar.Children.Add(fit);
        bar.Children.Add(words);
        var frame = new Border { Child = bar, BorderThickness = new Thickness(0, 1, 0, 0) };
        frame.SetResourceReference(Border.BorderBrushProperty, "DividerStrokeColorDefaultBrush");
        DockPanel.SetDock(frame, Dock.Bottom);
        Content = new DockPanel { Children = { frame, Ui.Page(new StackPanel { Children = { chooser, form } }) } };
        form.Chosen += Set;
        PreviewKeyDown += (_, e) =>
        {
            if (e.Key != Key.Enter || Keyboard.Modifiers != ModifierKeys.Control) return;
            e.Handled = true;
            // A number that is being typed counts.
            fit.Focus();
            Fit();
        };
    }

    public void Refresh(bool isFitting)
    {
        this.isFitting = isFitting;
        Show(Engine.Ask<ModelState>(new { action = "model" }));
    }

    private void Set(string field, string value)
    {
        if (field == "guide") { if (state?.Groups.SelectMany(g => g.Models).FirstOrDefault(m => m.IsSelected && m.Id.StartsWith("series.")) is { } kind) HelpWindow.Open(kind.Id); }
        else Ask(field, value);
    }
    private void Ask(string field, string value) => Show(Engine.Ask<ModelState>(new { action = "modelSet", field, value }));

    private void Fit()
    {
        if (!fit.IsEnabled) return;
        Show(Engine.Ask<ModelState>(new { action = "modelFit" }));
        Started?.Invoke();
    }

    private void Show(ModelState? new_)
    {
        if (new_ is null) return;
        state = new_;
        if (state.Type is not null) group = state.Type;
        var now = $"{group}|{state.Type}|{state.Chosen}|{state.Hint}";
        if (now != chosen || chooser.Children.Count == 0) { chosen = now; ShowChooser(); }
        form.Show(state.Form);
        (fit.Content, fit.IsEnabled) = (state.Button, state.IsReady && !isFitting);
        (summary.Text, advice.Text) = (state.Summary ?? "", state.Advice);
        summary.Visibility = state.Summary is { Length: > 0 } ? Visibility.Visible : Visibility.Collapsed;
        problem.Content = state.Error is { } e ? Ui.Sign("\uE7BA", Ui.Text(e), "orange") : null;
    }

    private void ShowChooser()
    {
        // Keeps the keyboard where it was, because the tiles are new after each choice.
        var focused = (Keyboard.FocusedElement as DependencyObject) is { } f && chooser.IsKeyboardFocusWithin ? AutomationProperties.GetAutomationId(f) : "";
        chooser.Children.Clear();
        var tiles = new TilePanel { Least = 280, FillsLast = true, Margin = new Thickness(-3, 0, -3, 6) };
        foreach (var g in state!.Groups)
        {
            var isOpen = g.Id == group;
            tiles.Children.Add(Tile("group." + g.Id, g.Title, g.Names, null, g.Color, isOpen, !g.IsLocked, () => { group = isOpen && state.Type is null ? null : g.Id; chosen = ""; Show(state); }));
        }
        var hint = Ui.Note(state.Hint);
        var parts = new List<UIElement> { hint, tiles };
        if (state.Groups.FirstOrDefault(g => g.Id == group) is { } open)
        {
            var models = new TilePanel { Least = 380, Margin = new Thickness(-3, 0, -3, 0) };
            foreach (var m in open.Models) models.Children.Add(Tile("model." + m.Id, (m.IsSelected ? "\u2713  " : "") + m.Title, m.Text, m.Note, open.Color, m.IsSelected, true, () => Set("family", m.Id), m.IsStrong));
            var line = new DockPanel { Margin = new Thickness(0, 6, 0, 8) };
            var side = new StackPanel { Orientation = Orientation.Horizontal };
            if (open.TakesSeveral && open.Models.Length > 1 && !open.Models.All(m => m.IsSelected)) side.Children.Add(Ui.Link("Select All", () => Set("all", open.Id)));
            if (state.Type is not null) { var clear = Ui.Link("Clear Selection", () => Set("clear", "")); clear.Margin = new Thickness(16, 0, 0, 0); side.Children.Add(clear); }
            DockPanel.SetDock(side, Dock.Right);
            line.Children.Add(side);
            var title = Ui.Text(open.Title, 15, true);
            title.Margin = new Thickness(0);
            title.Foreground = Ui.Tint(open.Color);
            line.Children.Add(title);
            parts.Add(line);
            parts.Add(models);
        }
        chooser.Children.Add(Ui.Card("Choose a model", null, [.. parts]));
        if (focused.Length > 0) Dispatcher.BeginInvoke(() => Buttons(chooser).FirstOrDefault(b => AutomationProperties.GetAutomationId(b) == focused)?.Focus(), System.Windows.Threading.DispatcherPriority.Loaded);
    }

    private static IEnumerable<Button> Buttons(DependencyObject parent) =>
        LogicalTreeHelper.GetChildren(parent).OfType<DependencyObject>().SelectMany(c => c is Button b ? [b] : Buttons(c));

    private static Button Tile(string id, string title, string text, string? note, string color, bool isOn, bool isEnabled, Action click, bool isStrong = false)
    {
        var words = new StackPanel { Children = { new TextBlock { Text = title, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap }, new TextBlock { Text = text, FontSize = 12.5, Opacity = 0.75, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 2, 0, 0) } } };
        if (note is { Length: > 0 }) words.Children.Add(new TextBlock { Text = note, FontSize = 12, Opacity = isStrong ? 1 : 0.55, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 0) });
        var tile = new Button
        {
            Template = TestsView.Choice, Content = words, Margin = new Thickness(3), Padding = new Thickness(12, 9, 12, 9), HorizontalAlignment = HorizontalAlignment.Stretch, VerticalAlignment = VerticalAlignment.Stretch, HorizontalContentAlignment = HorizontalAlignment.Left,
            Background = Ui.Tint(color, isOn ? 0.2 : 0.05), BorderBrush = Ui.Tint(color, isOn ? 0.9 : 0.25), IsEnabled = isEnabled, Opacity = isEnabled ? 1 : 0.5,
        };
        tile.SetResourceReference(ForegroundProperty, "TextFillColorPrimaryBrush");
        AutomationProperties.SetName(tile, title.TrimStart('\u2713', ' '));
        AutomationProperties.SetItemStatus(tile, isOn ? "Selected" : "");
        AutomationProperties.SetAutomationId(tile, id);
        tile.Click += (_, _) => click();
        return tile;
    }

#if DEBUG
    public void StartFit() => Fit();
#endif
}
