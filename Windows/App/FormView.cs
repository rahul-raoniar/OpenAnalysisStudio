using System.Globalization;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;

namespace OpenAnalysisStudio;

/// <summary>Draws a form that the engine describes, and reports each choice. Used by every screen with options.</summary>
public sealed class FormView : StackPanel
{
    public event Action<string, string>? Chosen;

    /// <summary>In the middle of a screen, with room beside the titles.</summary>
    public bool IsWide { get; init; }
    /// <summary>Each section in a card of its own.</summary>
    public bool AsCards { get; init; }

    private readonly Dictionary<string, Action<Field>> updaters = [];
    private readonly Dictionary<string, Control> controls = [];
    private readonly List<(StackPanel Place, StackPanel? More, string Content)> plots = [];
    private string shape = "";
    private bool isUpdating;

    /// <summary>Keeps the controls while the same things can be chosen, so that typing and dragging go on.</summary>
    public void Show(FormSection[] sections)
    {
        // Explanations have no name of their own, and change their words in place.
        var unnamed = 0;
        sections = [.. sections.Select(s => s with { Fields = [.. s.Fields.Select(f => f.Id.Length == 0 && f.Kind is ("note" or "warning") ? f with { Id = $"#{unnamed++}" } : f)] })];
        var fields = sections.SelectMany(s => s.Fields).ToList();
        var shape = string.Join("\n", sections.Select(s => "#" + s.Title + "|" + s.MoreTitle)) + "\n" + string.Join("\n", fields.Select(f => $"{f.Id}|{f.Kind}|{(f.Kind == "stepper" ? "" : f.Title)}|{f.Note}|{f.Detail}|{f.Alert}|{(f.Kind == "info" ? f.Value : "")}|{string.Join("|", f.Options.Select(o => o.Id + "=" + o.Title))}"));
        isUpdating = true;
        if (shape != this.shape)
        {
            var focused = controls.FirstOrDefault(c => c.Value.IsKeyboardFocusWithin).Key;
            this.shape = shape;
            Build(sections);
            if (focused is not null && controls.TryGetValue(focused, out var again)) again.Focus();
        }
        ShowPlots(sections);
        foreach (var f in fields)
        {
            if (updaters.TryGetValue(f.Id, out var update)) update(f);
            if (controls.TryGetValue(f.Id, out var control)) control.IsEnabled = !f.IsOff;
        }
        isUpdating = false;
    }

    private void Choose(string id, string value) { if (!isUpdating) Chosen?.Invoke(id, value); }

    private void Build(FormSection[] sections)
    {
        Children.Clear();
        updaters.Clear();
        controls.Clear();
        plots.Clear();
        foreach (var section in sections)
        {
            if (section.Fields.Length == 0) { plots.Add((new(), null, "")); continue; }
            var place = (Panel)this;
            if (AsCards) { var card = Ui.Card(section.Title, null); Children.Add(card); place = (Panel)card.Child; }
            else if (section.Title.Length > 0) Children.Add(new TextBlock { Text = section.Title, FontSize = 15, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 14, 0, 6) });
            foreach (var field in section.Fields)
            {
                place.Children.Add(Row(field));
                if (field.Note.Length > 0) { var note = Ui.Note(field.Note); note.Margin = new Thickness(IsWide ? 220 : 0, 0, 0, 8); place.Children.Add(note); }
            }
            var drawn = new StackPanel();
            place.Children.Add(drawn);
            StackPanel? more = null;
            if (section.MoreTitle.Length > 0) { more = new StackPanel { Margin = new Thickness(0, 8, 0, 0) }; place.Children.Add(new Expander { Header = section.MoreTitle, Content = more, Margin = new Thickness(0, 10, 0, 0) }); }
            plots.Add((drawn, more, ""));
        }
    }

    /// <summary>Plots of the chosen data under the fields, drawn again only if they changed.</summary>
    private void ShowPlots(FormSection[] sections)
    {
        for (var i = 0; i < sections.Length; i++)
        {
            var (place, more, old) = plots[i];
            var content = System.Text.Json.JsonSerializer.Serialize(new[] { sections[i].Plots, sections[i].More });
            if (content == old) continue;
            plots[i] = (place, more, content);
            foreach (var (panel, list) in new[] { (place, sections[i].Plots), (more, sections[i].More) })
            {
                panel?.Children.Clear();
                foreach (var plot in list ?? [])
                {
                    var view = new PlotView { Margin = new Thickness(0, 8, 0, 0) };
                    view.Show(plot);
                    AutomationProperties.SetName(view, plot.YLabel);
                    panel?.Children.Add(view);
                }
            }
        }
    }

    private FrameworkElement Row(Field f)
    {
        var title = new TextBlock { Text = f.Title, VerticalAlignment = VerticalAlignment.Center, TextWrapping = TextWrapping.Wrap };
        var (control, side) = Make(f, title);
        controls[f.Id] = control;
        AutomationProperties.SetName(control, f.Title);
        AutomationProperties.SetAutomationId(control, f.Id);
        if (f.Help.Length > 0) control.ToolTip = f.Help;
        var margin = new Thickness(0, 4, 0, 4);
        if (side is null) { control.Margin = margin; return control; }
        var row = new Grid { Margin = margin };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = IsWide ? new GridLength(220) : new GridLength(1, GridUnitType.Star) });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = IsWide ? new GridLength(1, GridUnitType.Star) : new GridLength(160) });
        if (IsWide && f.Kind is not ("chips" or "numberedChips" or "order" or "info" or "radio")) { side.HorizontalAlignment = HorizontalAlignment.Left; side.MinWidth = f.Kind == "choice" ? 180 : 0; if (f.Kind != "choice") side.Width = f.Kind == "stepper" ? 260 : 180; }
        title.Margin = new Thickness(0, 0, 8, 0);
        Grid.SetColumn(side, 1);
        row.Children.Add(title);
        row.Children.Add(side);
        return row;
    }

    /// <summary>The control, and what stands beside the title; null if the control shows the title itself.</summary>
    private (Control, FrameworkElement?) Make(Field f, TextBlock title)
    {
        switch (f.Kind)
        {
            case "toggle":
                var label = new TextBlock { Text = f.Title, TextWrapping = TextWrapping.Wrap };
                if (f.Detail.Length > 0) label.Inlines.Add(new System.Windows.Documents.Run("   " + f.Detail) { FontSize = 12.5, Foreground = Brushes.Gray });
                if (f.Alert.Length > 0) label.Inlines.Add(new System.Windows.Documents.Run("   " + f.Alert) { FontSize = 12.5, Foreground = Ui.Tint("orange") });
                var check = new CheckBox { Content = label };
                // Not Click, which Narrator and other tools do not cause.
                check.Checked += (_, _) => Choose(f.Id, "true");
                check.Unchecked += (_, _) => Choose(f.Id, "false");
                updaters[f.Id] = n => check.IsChecked = n.Value == "true";
                return (check, null);
            case "button":
                var button = new Button { Content = f.Title };
                button.Click += (_, _) => Choose(f.Id, "");
                return (button, null);
            case "choice":
                var box = new ComboBox { ItemsSource = f.Options, DisplayMemberPath = "Title", SelectedValuePath = "Id", HorizontalAlignment = HorizontalAlignment.Stretch };
                box.SelectionChanged += (_, _) => { if (box.SelectedValue is string id) Choose(f.Id, id); };
                updaters[f.Id] = n => box.SelectedValue = n.Value;
                return (box, box);
            case "text":
                var text = new TextBox();
                text.TextChanged += (_, _) => Choose(f.Id, text.Text);
                updaters[f.Id] = n => { if (!text.IsKeyboardFocusWithin && text.Text != n.Value) text.Text = n.Value; };
                return (text, Prompted(text, f.Prompt));
            case "number":
                var number = new TextBox();
                void Commit()
                {
                    var typed = number.Text.Trim();
                    if (typed.Length == 0) Choose(f.Id, "");
                    else if (double.TryParse(typed, NumberStyles.Float | NumberStyles.AllowThousands, CultureInfo.CurrentCulture, out var v) && double.IsFinite(v)) Choose(f.Id, v.ToString("R", CultureInfo.InvariantCulture));
                    else System.Media.SystemSounds.Beep.Play();
                }
                number.LostKeyboardFocus += (_, _) => Commit();
                number.KeyDown += (_, e) => { if (e.Key == Key.Enter) { Commit(); number.SelectAll(); e.Handled = true; } };
                updaters[f.Id] = n => { if (!number.IsKeyboardFocusWithin) number.Text = n.Value.Length == 0 ? "" : Parse(n.Value).ToString(CultureInfo.CurrentCulture); };
                return (number, Prompted(number, f.Prompt));
            case "slider":
                var slider = new Slider { Minimum = f.Low, Maximum = f.High, SmallChange = (f.High - f.Low) / 100, LargeChange = (f.High - f.Low) / 10, IsMoveToPointEnabled = true, VerticalAlignment = VerticalAlignment.Center };
                slider.ValueChanged += (_, _) => Choose(f.Id, slider.Value.ToString("R", CultureInfo.InvariantCulture));
                updaters[f.Id] = n => { if (!slider.IsMouseCaptureWithin) slider.Value = Parse(n.Value); };
                return (slider, slider);
            case "stepper":
                // A slider with whole steps and a button on each side.
                var steps = new Slider { Minimum = f.Low, Maximum = f.High, SmallChange = 1, LargeChange = 5, TickFrequency = 1, IsSnapToTickEnabled = true, VerticalAlignment = VerticalAlignment.Center };
                steps.ValueChanged += (_, _) => Choose(f.Id, ((int)Math.Round(steps.Value)).ToString(CultureInfo.InvariantCulture));
                updaters[f.Id] = n => { title.Text = n.Title; if (!steps.IsMouseCaptureWithin) steps.Value = Parse(n.Value); };
                var line = new DockPanel();
                foreach (var (sign, change, dock) in new[] { ("−", -1, Dock.Left), ("+", 1, Dock.Right) })
                {
                    var step = new RepeatButton { Content = sign, Width = 28, Padding = new Thickness(0, 2, 0, 2), Margin = new Thickness(change > 0 ? 4 : 0, 0, change > 0 ? 0 : 4, 0) };
                    AutomationProperties.SetName(step, change > 0 ? "More" : "Fewer");
                    step.Click += (_, _) => steps.Value += change;
                    DockPanel.SetDock(step, dock);
                    line.Children.Add(step);
                }
                line.Children.Add(steps);
                return (steps, line);
            case "color":
                var color = new Button { HorizontalAlignment = HorizontalAlignment.Left, Width = 60, Padding = new Thickness(4) };
                var swatch = new Border { Height = 16, CornerRadius = new CornerRadius(3) };
                color.Content = swatch;
                color.HorizontalContentAlignment = HorizontalAlignment.Stretch;
                color.Click += (_, _) => Colors(color, c => Choose(f.Id, c));
                updaters[f.Id] = n => swatch.Background = (Brush)new BrushConverter().ConvertFromString(n.Value)!;
                return (color, color);
            case "info":
                var words = new TextBlock { Text = f.Value, Opacity = 0.7, TextWrapping = TextWrapping.Wrap };
                return (new ContentControl { Focusable = false }, words);
            case "note" or "warning":
                var line2 = Ui.Note("");
                line2.Margin = new Thickness(0);
                updaters[f.Id] = n => line2.Text = n.Value;
                return (new ContentControl { Focusable = false, Content = f.Kind == "note" ? line2 : Ui.Sign("\uE7BA", line2, "orange") }, null);
            case "radio":
                var ways = new StackPanel();
                var radios = f.Options.Select(o =>
                {
                    var help = Ui.Note(o.Help);
                    help.Margin = new Thickness(0, 2, 0, 0);
                    var radio = new RadioButton { GroupName = f.Id, Margin = new Thickness(0, 0, 0, 8), Content = new StackPanel { Children = { new TextBlock { Text = o.Title, FontSize = 14 }, help } } };
                    AutomationProperties.SetName(radio, o.Title);
                    AutomationProperties.SetAutomationId(radio, f.Id + "." + o.Id);
                    radio.Checked += (_, _) => Choose(f.Id, o.Id);
                    ways.Children.Add(radio);
                    return (o.Id, Radio: radio, Help: help);
                }).ToList();
                updaters[f.Id] = n =>
                {
                    foreach (var (id, radio, help) in radios)
                    {
                        var o = n.Options.First(x => x.Id == id);
                        (radio.IsChecked, radio.IsEnabled, help.Text) = (n.Value == id, !o.IsOff, o.Help);
                    }
                };
                title.VerticalAlignment = VerticalAlignment.Top;
                return (new ContentControl { Focusable = false }, ways);
            case "chips" or "numberedChips": return Chips(f, title);
            case "order":
                var places = new StackPanel();
                for (var i = 0; i < f.Options.Length; i++)
                {
                    var place = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 1, 0, 1) };
                    foreach (var (sign, by, name) in new[] { ("\uE70E", -1, "Move up: "), ("\uE70D", 1, "Move down: ") })
                    {
                        var at = i;
                        var move = new Button { Content = sign, FontSize = 11, Padding = new Thickness(7, 5, 7, 5), Margin = new Thickness(0, 0, 4, 0), IsEnabled = i + by >= 0 && i + by < f.Options.Length };
                        move.SetResourceReference(Control.FontFamilyProperty, "Icons");
                        AutomationProperties.SetName(move, name + f.Options[i].Title);
                        move.Click += (_, _) => Choose(f.Id, $"{at},{by}");
                        place.Children.Add(move);
                    }
                    place.Children.Add(new TextBlock { Text = $"{i + 1}.  {f.Options[i].Title}", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(6, 0, 0, 0) });
                    places.Children.Add(place);
                }
                return (new ContentControl { Focusable = false }, places);
            default: throw new NotSupportedException(f.Kind);
        }
    }

    /// <summary>Names to switch on and off. With numbers where their order matters, which is the order of clicking.</summary>
    private (Control, FrameworkElement?) Chips(Field f, TextBlock title)
    {
        var isNumbered = f.Kind == "numberedChips";
        var chosen = new List<string>();
        var chips = new WrapPanel();
        var buttons = f.Options.Select(o =>
        {
            var chip = new ToggleButton { Margin = new Thickness(0, 0, 6, 6), Padding = new Thickness(10, 4, 10, 4), ToolTip = o.Help.Length > 0 ? o.Help : null };
            AutomationProperties.SetName(chip, o.Title);
            void Send() { if (isUpdating) return; if (!chosen.Remove(o.Id)) chosen.Add(o.Id); Choose(f.Id, string.Join(",", chosen)); }
            chip.Checked += (_, _) => Send();
            chip.Unchecked += (_, _) => Send();
            chips.Children.Add(chip);
            return (o.Id, o.Title, Chip: chip);
        }).ToList();
        TextBlock? all = null;
        if (!isNumbered && !f.Options.Any(o => o.IsOff))
        {
            all = Ui.Link("All", () => Choose(f.Id, chosen.Count == f.Options.Length ? "" : string.Join(",", f.Options.Select(o => o.Id))));
            all.Margin = new Thickness(4, 0, 0, 6);
            chips.Children.Add(all);
        }
        updaters[f.Id] = n =>
        {
            chosen = [.. n.Value.Split(',', StringSplitOptions.RemoveEmptyEntries)];
            foreach (var (id, name, chip) in buttons)
            {
                var place = chosen.IndexOf(id);
                chip.IsChecked = place >= 0;
                chip.IsEnabled = !n.Options.First(o => o.Id == id).IsOff;
                chip.Content = new TextBlock { Text = isNumbered && place >= 0 ? $"{place + 1}  {name}" : name };
            }
            if (all?.Inlines.FirstInline is System.Windows.Documents.Hyperlink { Inlines.FirstInline: System.Windows.Documents.Run run }) run.Text = chosen.Count == f.Options.Length ? "None" : "All";
        };
        title.VerticalAlignment = VerticalAlignment.Top;
        return (new ContentControl { Focusable = false }, chips);
    }

    private static double Parse(string value) => double.Parse(value, CultureInfo.InvariantCulture);

    private static Grid Prompted(TextBox box, string prompt)
    {
        var hint = new TextBlock { Text = prompt, Opacity = 0.5, Margin = new Thickness(12, 0, 0, 0), VerticalAlignment = VerticalAlignment.Center, IsHitTestVisible = false };
        void Update() => hint.Visibility = box.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
        box.TextChanged += (_, _) => Update();
        Update();
        return new Grid { Children = { box, hint } };
    }

    /// <summary>A small palette, and a field for any other color as #RRGGBB.</summary>
    private static void Colors(UIElement target, Action<string> choose)
    {
        string[] codes = ["#0A84FF", "#0072B2", "#56B4E9", "#30B0C7", "#009E73", "#30B050", "#7A9E7E", "#F0E442", "#E69F00", "#FF9F0A", "#D55E00", "#FF375F", "#B56576", "#CC79A7", "#AF52DE", "#5E5CE6", "#8E6E53", "#A69F88", "#000000", "#454545", "#7C7C7C", "#ACACAC", "#D0D0D0", "#1F3A5F"];
        var popup = new Popup { PlacementTarget = target, StaysOpen = false, AllowsTransparency = true };
        var grid = new UniformGrid { Columns = 6 };
        foreach (var code in codes)
        {
            var b = new Button { Width = 34, Height = 28, Margin = new Thickness(2), Padding = new Thickness(4), HorizontalContentAlignment = HorizontalAlignment.Stretch, VerticalContentAlignment = VerticalAlignment.Stretch, Content = new Border { CornerRadius = new CornerRadius(3), Background = (Brush)new BrushConverter().ConvertFromString(code)! } };
            AutomationProperties.SetName(b, code);
            b.Click += (_, _) => { popup.IsOpen = false; choose(code); };
            grid.Children.Add(b);
        }
        var own = new TextBox { Margin = new Thickness(2, 8, 2, 2), MaxLength = 7 };
        AutomationProperties.SetName(own, "Another color");
        own.TextChanged += (_, _) => { if (System.Text.RegularExpressions.Regex.IsMatch(own.Text, "^#[0-9A-Fa-f]{6}$")) choose(own.Text); };
        var panel = new StackPanel { Children = { grid, Prompted(own, "#RRGGBB") } };
        var frame = new Border { Child = panel, Padding = new Thickness(8), CornerRadius = new CornerRadius(8), BorderThickness = new Thickness(1) };
        frame.SetResourceReference(Border.BackgroundProperty, "SolidBackgroundFillColorBaseBrush");
        frame.SetResourceReference(Border.BorderBrushProperty, "ControlStrongStrokeColorDefaultBrush");
        popup.Child = frame;
        popup.IsOpen = true;
    }
}
