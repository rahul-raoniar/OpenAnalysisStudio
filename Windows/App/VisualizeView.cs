using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Threading;
using Microsoft.Win32;
using Path = System.Windows.Shapes.Path;

namespace OpenAnalysisStudio;

/// <summary>The Visualize screen: the kinds of plots, the plot, and its options.</summary>
public sealed class VisualizeView : UserControl
{
    private static readonly Dictionary<string, Color> Tints = new()
    {
        ["blue"] = Color.FromRgb(0x2F, 0x7C, 0xF6), ["purple"] = Color.FromRgb(0x9B, 0x51, 0xE0), ["green"] = Color.FromRgb(0x2B, 0x9E, 0x4B), ["pink"] = Color.FromRgb(0xE8, 0x3E, 0x6B), ["orange"] = Color.FromRgb(0xE0, 0x80, 0x10),
    };

    /// <summary>Small drawings of the plots, in a square of 24.</summary>
    private static readonly Dictionary<string, string> Icons = new()
    {
        ["histogram"] = "M4,20 V14 H8 V8 H12 V4 H16 V11 H20 V20 Z M8,20 V14 M12,20 V8 M16,20 V11", ["density"] = "M3,20 C8,20 8,5 12,5 C16,5 16,20 21,20 Z",
        ["cumulative"] = "M3,20 H7 V15 H11 V10 H15 V6 H21", ["quantiles"] = "M4,20 L20,4 M5,16 h1 M9,15 h1 M12,11 h1 M15,9 h1 M18,8 h1",
        ["box"] = "M12,3 V8 M7,8 H17 V16 H7 Z M7,12 H17 M12,16 V21 M9,3 H15 M9,21 H15", ["violin"] = "M12,3 C12,8 18,10 18,14 C18,18 13,18 12,21 C11,18 6,18 6,14 C6,10 12,8 12,3 Z",
        ["strip"] = "M6,5 h1 M8,9 h1 M5,13 h1 M7,18 h1 M15,4 h1 M17,8 h1 M16,12 h1 M18,16 h1 M15,19 h1", ["means"] = "M7,5 V17 M5,5 H9 M5,17 H9 M17,9 V20 M15,9 H19 M15,20 H19 M6,11 h2 M16,14 h2",
        ["bar"] = "M5,20 V10 H9 V20 M11,20 V4 H15 V20 M17,20 V13 H21 V20 M3,20 H22", ["pie"] = "M12,3 A9,9 0 1 0 21,12 H12 Z M15,3.5 A9,9 0 0 1 20.5,9 H15 Z",
        ["scatter"] = "M4,3 V20 H21 M8,16 h1 M11,11 h1 M13,14 h1 M16,8 h1 M19,6 h1", ["bubble"] = "M8,11 A3,3 0 1 0 8,17 A3,3 0 1 0 8,11 M16,4 A4,4 0 1 0 16,12 A4,4 0 1 0 16,4 M17,16 A1.5,1.5 0 1 0 17,19 A1.5,1.5 0 1 0 17,16",
        ["line"] = "M4,3 V20 H21 M6,16 L10,10 L14,13 L20,5", ["heatmap"] = "M4,4 H20 V20 H4 Z M4,9.3 H20 M4,14.6 H20 M9.3,4 V20 M14.6,4 V20 M5,7 H8.5 M10,12 H14 M15.5,17 H19",
        ["correlation"] = "M4,4 H20 V20 H4 Z M4,12 H20 M12,4 V20 M6,8 H10 M8,6 V10 M14,16 H18", ["cramersV"] = "M4,4 H20 V20 H4 Z M4,12 H20 M12,4 V20 M6,6 L10,10 M14,14 L18,18",
        ["theilsU"] = "M4,4 H20 V20 H4 Z M7,9 H16 L13.5,6.5 M17,15 H8 L10.5,17.5", ["timeSeries"] = "M4,6 H20 V20 H4 Z M4,10 H20 M8,3 V7 M16,3 V7 M7,17 L11,13 L14,15 L17,12",
    };

    private readonly StackPanel purposes = new();
    private readonly TextBlock use = new() { TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 10, 0, 0) };
    private readonly TextBlock message = new() { TextWrapping = TextWrapping.Wrap, Opacity = 0.7 };
    private readonly StackPanel notes = new();
    private readonly PlotView plot = new() { Margin = new Thickness(0, 10, 0, 0) };
    private readonly Button save = new() { Content = "Save Plot…" };
    private readonly FormView form = new() { Margin = new Thickness(18, 0, 18, 24) };
    private readonly DispatcherTimer pause = new() { Interval = TimeSpan.FromMilliseconds(120) };
    private readonly Dictionary<string, (RadioButton Button, Path Icon, TextBlock Name, SolidColorBrush Tint)> buttons = [];
    private PlotState? state;
    private PlotContent? content;
    private bool isExample, isDrawing, isOld, isUpdating;
    private bool? isWide;
    private readonly List<Border> frames = [];

    public VisualizeView()
    {
        var header = new DockPanel();
        DockPanel.SetDock(save, Dock.Right);
        header.Children.Add(save);
        header.Children.Add(new TextBlock { Text = "Plot", FontSize = 16, FontWeight = FontWeights.SemiBold, VerticalAlignment = VerticalAlignment.Center });
        var left = new StackPanel
        {
            MaxWidth = 1200, Margin = new Thickness(24, 4, 24, 24),
            Children = { Card(new TextBlock { Text = "Kind of plot", FontSize = 16, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 0, 0, 8) }, purposes, use), Card(header, message, plot, notes) },
        };
        var grid = new Grid();
        grid.ColumnDefinitions.Add(new ColumnDefinition());
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(340) });
        grid.Children.Add(new ScrollViewer { Content = left, VerticalScrollBarVisibility = ScrollBarVisibility.Auto });
        var side = new Border { BorderThickness = new Thickness(1, 0, 0, 0), Child = new ScrollViewer { Content = form, VerticalScrollBarVisibility = ScrollBarVisibility.Auto } };
        side.SetResourceReference(Border.BorderBrushProperty, "CardStrokeColorDefaultBrush");
        Grid.SetColumn(side, 1);
        grid.Children.Add(side);
        Content = grid;
        form.Chosen += (field, value) => Show(Engine.Ask<PlotState>(new { action = "plotSet", field, value }));
        save.Click += (_, _) => { if (content is not null && state is not null) new SavePlotWindow(content, state.FileName, isExample) { Owner = Window.GetWindow(this) }.ShowDialog(); };
        // Typing and sliders change the plot many times a second.
        pause.Tick += (_, _) => { pause.Stop(); _ = Redraw(); };
        // The colors of the text follow the appearance of Windows.
        SystemEvents.UserPreferenceChanged += (_, _) => Dispatcher.InvokeAsync(plot.Draw, DispatcherPriority.ApplicationIdle);
    }

    private static Border Card(params UIElement[] parts)
    {
        var stack = new StackPanel();
        foreach (var p in parts) stack.Children.Add(p);
        var card = new Border { Child = stack, Margin = new Thickness(0, 0, 0, 16) };
        card.SetResourceReference(StyleProperty, "Card");
        return card;
    }

    /// <summary>When the screen opens: other data, or other types, may need another plot.</summary>
    public void Refresh(bool isExample)
    {
        this.isExample = isExample;
        content = null;
        Show(Engine.Ask<PlotState>(new { action = "plot" }));
    }

    private void Show(PlotState? new_)
    {
        if (new_ is null) return;
        state = new_;
        if (buttons.Count == 0) Build(state.Purposes);
        foreach (var (id, b) in buttons)
        {
            var isChosen = id == state.Kind;
            isUpdating = true;
            b.Button.IsChecked = isChosen;
            isUpdating = false;
            b.Button.Background = isChosen ? b.Tint : new SolidColorBrush(b.Tint.Color) { Opacity = 0.1 };
            b.Icon.Stroke = isChosen ? Brushes.White : b.Tint;
            if (isChosen) b.Name.Foreground = Brushes.White; else b.Name.SetResourceReference(TextBlock.ForegroundProperty, "TextFillColorPrimaryBrush");
        }
        use.Text = state.Use;
        form.Show(state.Form);
        plot.Height = state.Height;
        pause.Stop();
        if (content is null || state.Problem is not null) _ = Redraw(); else pause.Start();
    }

    private void Build(PlotPurpose[] all)
    {
        foreach (var purpose in all)
        {
            var tint = new SolidColorBrush(Tints[purpose.Color]);
            var kinds = new UniformGrid { Rows = 1 };
            foreach (var kind in purpose.Kinds) kinds.Children.Add(KindButton(kind, tint));
            var frame = new Border { BorderThickness = new Thickness(1), BorderBrush = new SolidColorBrush(tint.Color) { Opacity = 0.35 }, CornerRadius = new CornerRadius(8), Padding = new Thickness(7), Tag = purpose.Kinds.Length };
            frame.Child = new StackPanel { Children = { new TextBlock { Text = purpose.Title, FontWeight = FontWeights.SemiBold, Foreground = tint, Margin = new Thickness(3, 0, 3, 4), TextTrimming = TextTrimming.CharacterEllipsis, ToolTip = purpose.Title }, kinds } };
            frames.Add(frame);
        }
        purposes.SizeChanged += (_, _) => Arrange(purposes.ActualWidth);
        Arrange(purposes.ActualWidth);
    }

    /// <summary>Two rows where there is room for them, as in the Mac app, and three otherwise.</summary>
    private void Arrange(double width)
    {
        if (isWide == width >= 860) return;
        isWide = width >= 860;
        foreach (var old in purposes.Children.OfType<Grid>()) old.Children.Clear();
        purposes.Children.Clear();
        foreach (var row in isWide.Value ? new[] { new[] { 0, 1 }, [2, 3, 4] } : [[0, 2], [1, 3], [4]])
        {
            var grid = new Grid { Margin = new Thickness(0, 0, 0, 8) };
            foreach (var i in row)
            {
                // As wide as their numbers of plots.
                grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength((int)frames[i].Tag, GridUnitType.Star) });
                frames[i].Margin = new Thickness(grid.Children.Count > 0 ? 8 : 0, 0, 0, 0);
                Grid.SetColumn(frames[i], grid.Children.Count);
                grid.Children.Add(frames[i]);
            }
            purposes.Children.Add(grid);
        }
    }

    private RadioButton KindButton(PlotKindInfo kind, SolidColorBrush tint)
    {
        var icon = new Path { Data = Geometry.Parse(Icons[kind.Id]), Stroke = tint, StrokeThickness = 1.6, Width = 24, Height = 24, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round, StrokeLineJoin = PenLineJoin.Round, HorizontalAlignment = HorizontalAlignment.Center };
        var name = new TextBlock { Text = kind.Title, FontSize = 11, TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.WrapWithOverflow, Margin = new Thickness(0, 4, 0, 0) };
        // A style of its own, because the standard one paints over the colors of the plots.
        var button = new RadioButton { GroupName = "Plots", HorizontalAlignment = HorizontalAlignment.Stretch, VerticalAlignment = VerticalAlignment.Stretch, MinWidth = 0, Content = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Children = { icon, name } }, MinHeight = 68, Margin = new Thickness(1.5), Padding = new Thickness(0, 3, 0, 3), ToolTip = kind.Use, Template = Flat };
        AutomationProperties.SetName(button, kind.Title);
        button.Checked += (_, _) => { if (isUpdating) return; content = null; Show(Engine.Ask<PlotState>(new { action = "plotKind", name = kind.Id })); };
        buttons[kind.Id] = (button, icon, name, tint);
        return button;
    }

    private static readonly ControlTemplate Flat = (ControlTemplate)System.Windows.Markup.XamlReader.Parse("""
        <ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="ToggleButton">
            <Border x:Name="Face" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}"><ContentPresenter /></Border>
            <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Face" Property="Opacity" Value="0.85" /></Trigger></ControlTemplate.Triggers>
        </ControlTemplate>
        """);

    /// <summary>One drawing at a time. A change in the meantime starts another one afterwards.</summary>
    private async Task Redraw()
    {
        if (isDrawing) { isOld = true; return; }
        isDrawing = true;
        try
        {
            do
            {
                isOld = false;
                if (state?.Problem is null)
                {
                    // Only large files take long enough for this to be seen.
                    if (content is null) (message.Text, message.Visibility) = ("Drawing…", Visibility.Visible);
                    var new_ = await Engine.AskAsync<PlotContent>(new { action = "plotDraw" });
                    if (isOld) continue;
                    content = new_;
                }
                else content = null;
                Present();
            } while (isOld);
        }
        catch (EngineException problem) { content = null; Present(problem.Message); }
        finally { isDrawing = false; }
    }

    private void Present(string? problem = null)
    {
        problem ??= state?.Problem ?? (content is { Panels.Length: 0 } ? "There are no rows to draw. Check the variables, or the logarithmic axes." : null);
        message.Text = problem ?? "";
        message.Visibility = problem is null ? Visibility.Collapsed : Visibility.Visible;
        var isShown = content is { Panels.Length: > 0 };
        plot.Visibility = isShown ? Visibility.Visible : Visibility.Collapsed;
        save.IsEnabled = isShown;
        plot.Show(content);
        notes.Children.Clear();
        foreach (var n in content?.Notes ?? []) notes.Children.Add(new TextBlock { Text = n, TextWrapping = TextWrapping.Wrap, Opacity = 0.7, Margin = new Thickness(0, 6, 0, 0) });
    }

#if DEBUG
    public bool IsReady => !isDrawing && !pause.IsEnabled && (content is not null || state?.Problem is not null);
    public PlotContent? Shown => content;
    public PlotView Plot => plot;
#endif
}
