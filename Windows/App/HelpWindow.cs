using System.IO;
using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;
using Microsoft.Win32;

namespace OpenAnalysisStudio;

/// <summary>Help: every page at the side, a search, and the page itself as a document whose text can be selected.</summary>
public sealed partial class HelpWindow : Window
{
    private static HelpWindow? open;

    /// <summary>Every way of opening Help goes through here. There is one window for it.</summary>
    public static HelpWindow Open(string page)
    {
        if (open is null) { open = new HelpWindow(); open.Closed += (_, _) => open = null; open.Show(); }
        else if (open.WindowState == WindowState.Minimized) open.WindowState = WindowState.Normal;
        open.search.Text = "";
        open.Go(page);
        open.Activate();
        return open;
    }

    private readonly TextBox search = new() { Margin = new Thickness(10, 12, 10, 8) };
    private readonly TextBlock hint = new() { Text = "Search Help", Opacity = 0.6, IsHitTestVisible = false, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(22, 4, 0, 0) };
    private readonly TreeView tree = new() { BorderThickness = new Thickness(0), Background = Brushes.Transparent, Padding = new Thickness(4, 0, 4, 8) };
    private readonly FlowDocumentScrollViewer viewer = new() { IsToolBarVisible = false, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = true };
    private readonly Dictionary<string, TreeViewItem> items = [];
    private bool isUpdating;

    /// <summary>The page shown, or nothing while a search is.</summary>
    public HelpPage? Page { get; private set; }
    public int MatchCount { get; private set; }

    private HelpWindow()
    {
        (Title, Width, Height, MinWidth, MinHeight) = ("Help", 860, 700, 640, 420);
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        Icon = System.Windows.Media.Imaging.BitmapFrame.Create(new Uri("pack://application:,,,/icon.ico"));
        AutomationProperties.SetName(search, "Search Help");
        AutomationProperties.SetName(tree, "Pages");
        ScrollViewer.SetHorizontalScrollBarVisibility(tree, ScrollBarVisibility.Disabled);
        var field = new Grid { Children = { search, hint } };
        DockPanel.SetDock(field, Dock.Top);
        var side = new DockPanel { Children = { field, tree } };
        var split = new GridSplitter { Width = 5, HorizontalAlignment = HorizontalAlignment.Left, Background = Brushes.Transparent };
        var line = new Border { BorderThickness = new Thickness(1, 0, 0, 0), Child = viewer };
        line.SetResourceReference(Border.BorderBrushProperty, "DividerStrokeColorDefaultBrush");
        Grid.SetColumn(line, 1);
        Grid.SetColumn(split, 1);
        Content = new Grid
        {
            ColumnDefinitions = { new ColumnDefinition { Width = new GridLength(280), MinWidth = 200, MaxWidth = 420 }, new ColumnDefinition() },
            Children = { side, line, split },
        };
        search.TextChanged += (_, _) => { hint.Visibility = search.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed; if (!isUpdating) Find(search.Text); };
        PreviewKeyDown += (_, e) =>
        {
            if (e.Key == Key.F && Keyboard.Modifiers == ModifierKeys.Control) { search.Focus(); search.SelectAll(); e.Handled = true; }
            if (e.Key == Key.Escape && search.Text.Length > 0) { search.Text = ""; e.Handled = true; }
        };
        foreach (var part in Engine.Ask<HelpList>(new { action = "helpList" })!.Sections)
        {
            var title = new TextBlock { Text = part.Title, FontSize = 12.5, FontWeight = FontWeights.SemiBold, Opacity = 0.65, Margin = new Thickness(0, 8, 0, 0) };
            var heading = new TreeViewItem { Header = title, IsExpanded = true };
            AutomationProperties.SetName(heading, part.Title);
            tree.Items.Add(heading);
            foreach (var group in part.Groups)
            {
                var parent = heading;
                if (group.Title.Length > 0) { parent = new TreeViewItem { Header = group.Title }; heading.Items.Add(parent); }
                foreach (var page in group.Pages)
                {
                    var item = new TreeViewItem { Header = new TextBlock { Text = page.Title, TextTrimming = TextTrimming.CharacterEllipsis, ToolTip = page.Title }, Tag = page.Id };
                    AutomationProperties.SetName(item, page.Title);
                    parent.Items.Add(item);
                    items[page.Id] = item;
                }
            }
        }
        tree.SelectedItemChanged += (_, e) =>
        {
            if (isUpdating || e.NewValue is not TreeViewItem { Tag: string id }) return;
            isUpdating = true;
            search.Text = "";
            isUpdating = false;
            Show(id);
        };
    }

    /// <summary>Shows a page and marks it at the side.</summary>
    public void Go(string id)
    {
        isUpdating = true;
        search.Text = "";
        var item = items[id];
        for (var parent = item.Parent as TreeViewItem; parent is not null; parent = parent.Parent as TreeViewItem) parent.IsExpanded = true;
        item.IsSelected = true;
        item.BringIntoView();
        isUpdating = false;
        Show(id);
    }

    public void Find(string query)
    {
        if (string.IsNullOrWhiteSpace(query)) { if (Page is { } last) Show(last.Id); return; }
        var matches = Engine.Ask<HelpMatch[]>(new { action = "helpSearch", value = query })!;
        MatchCount = matches.Length;
        isUpdating = true;
        if (tree.SelectedItem is TreeViewItem chosen) chosen.IsSelected = false;
        isUpdating = false;
        var document = NewDocument();
        document.Blocks.Add(Heading(matches.Length switch { 0 => $"No results for “{query.Trim()}”", 1 => "1 result", var n => $"{n} results" }, 26));
        if (matches.Length == 0) document.Blocks.Add(Words("Check the spelling, or try another word."));
        foreach (var m in matches)
        {
            document.Blocks.Add(Heading(m.Title, 15));
            document.Blocks.Add(Words(m.Text, 2));
            document.Blocks.Add(new Paragraph(Link(m.PageTitle, () => Go(m.Page))) { Margin = new Thickness(0, 0, 0, 10) });
        }
        viewer.Document = document;
    }

    private void Show(string id)
    {
        Page = Engine.Ask<HelpPage>(new { action = "helpPage", name = id })!;
        viewer.Document = Document(Page);
        (viewer.Template?.FindName("PART_ContentHost", viewer) as ScrollViewer)?.ScrollToHome();
    }

    // MARK: Pages

    private FlowDocument Document(HelpPage page)
    {
        var document = NewDocument();
        document.Blocks.Add(Heading(page.Title, 26));
        if (page.Subtitle.Length > 0)
        {
            var line = new Paragraph { Margin = new Thickness(0, 0, 0, 14) };
            if (page.Badge is { } badge) { line.Inlines.Add(new InlineUIContainer(Ui.Badge(badge, page.IsParametric)) { BaselineAlignment = BaselineAlignment.Center }); line.Inlines.Add(new Run("  ")); }
            line.Inlines.Add(Quiet(page.Subtitle));
            document.Blocks.Add(line);
        }
        foreach (var block in page.Blocks) document.Blocks.Add(Make(page, block));
        return document;
    }

    private Block Make(HelpPage page, HelpBlock b)
    {
        switch (b.Kind)
        {
            case "section": return Heading(b.Text, 18);
            case "entry": return Heading(b.Text, 15);
            case "outcome":
                var outcome = Heading(b.Text, 18);
                outcome.Inlines.InsertBefore(outcome.Inlines.FirstInline, new Run("●  ") { Foreground = Ui.Tint(b.Color) });
                return outcome;
            case "quiet": return new Paragraph(Quiet(b.Text)) { Margin = new Thickness(0, 0, 0, 8) };
            case "warning": return Box(Ui.Sign("\uE7BA", new TextBlock { Text = b.Text, TextWrapping = TextWrapping.Wrap }, "orange"), "orange");
            case "example": return Box(TryIt(page, b.Text), "blue");
            case "sheet": return Sheet(page, b);
            case "steps":
                var steps = Table(new GridLength(30), GridLength.Auto);
                for (var i = 0; i < b.Rows.Length; i++) Row(steps, new Run($"{i + 1}.") { FontWeight = FontWeights.SemiBold }, Rich(b.Rows[i][0]));
                return steps;
            case "pairs":
                var pairs = Table(new GridLength(150), GridLength.Auto);
                foreach (var r in b.Rows) Row(pairs, new Run(r[0]) { FontWeight = FontWeights.SemiBold }, Rich(r[1]));
                return pairs;
            case "inputs":
                var inputs = Table(new GridLength(150), new GridLength(72), GridLength.Auto);
                foreach (var r in b.Rows)
                {
                    var need = new Run(r[1]) { FontSize = 12.5 };
                    if (r[1] == "Required") need.Foreground = Ui.Tint("orange"); else if (r[1] == "Optional") need.Foreground = Ui.Tint("green");
                    Row(inputs, new Run(r[0]) { FontWeight = FontWeights.SemiBold }, need, Rich(r[2]));
                }
                return inputs;
            case "pages":
                var pages = Table(new GridLength(150), GridLength.Auto);
                foreach (var r in b.Rows) Row(pages, Link(r[1], () => Go(r[0])), Rich(r[2]));
                return pages;
            case "links":
                var links = new Paragraph(Quiet(b.Text)) { Margin = new Thickness(0, 0, 0, 8) };
                foreach (var r in b.Rows) { links.Inlines.Add(new Run("  ")); links.Inlines.Add(Link(r[1], () => Go(r[0]))); }
                return links;
            case "result":
                var result = new Section { Padding = new Thickness(10), Margin = new Thickness(0, 4, 0, 10) };
                result.SetResourceReference(TextElement.BackgroundProperty, "ControlFillColorSecondaryBrush");
                result.Blocks.Add(new Paragraph(Quiet(b.Text)) { Margin = new Thickness(0, 0, 0, 4) });
                result.Blocks.Add(new Paragraph(new Run(b.Rows[0][0])) { Margin = new Thickness(0, 0, 0, 4) });
                result.Blocks.Add(new Paragraph(Quiet(b.Rows[0][1])) { Margin = new Thickness(0) });
                return result;
            default: return Words(b.Text);
        }
    }

    private static FlowDocument NewDocument()
    {
        // One column, no wider than is good to read.
        var document = new FlowDocument { FontFamily = new FontFamily("Segoe UI"), FontSize = 14, LineHeight = 21, PagePadding = new Thickness(28, 22, 28, 28), MaxPageWidth = 760, ColumnWidth = 10000, TextAlignment = TextAlignment.Left };
        document.SetResourceReference(FlowDocument.ForegroundProperty, "TextFillColorPrimaryBrush");
        return document;
    }

    private static Paragraph Heading(string text, double size)
    {
        var heading = new Paragraph(new Run(text)) { FontSize = size, LineHeight = size * 1.35, FontWeight = FontWeights.SemiBold, KeepWithNext = true, Margin = new Thickness(0, size == 26 ? 0 : 14, 0, size == 26 ? 10 : 5) };
        AutomationProperties.SetHeadingLevel(heading, size == 26 ? AutomationHeadingLevel.Level1 : size == 18 ? AutomationHeadingLevel.Level2 : AutomationHeadingLevel.Level3);
        return heading;
    }

    private static Paragraph Words(string text, double after = 8) => new(Rich(text)) { Margin = new Thickness(0, 0, 0, after) };

    private static Run Quiet(string text) { var run = new Run(text); run.SetResourceReference(TextElement.ForegroundProperty, "TextFillColorSecondaryBrush"); return run; }

    private static Hyperlink Link(string text, Action click)
    {
        var link = new Hyperlink(new Run(text));
        link.Click += (_, _) => click();
        AutomationProperties.SetName(link, text);
        return link;
    }

    /// <summary>**Bold** and *italic*.</summary>
    public static Span Rich(string text)
    {
        var span = new Span();
        foreach (var part in Marks().Split(text))
        {
            if (part.Length > 4 && part.StartsWith("**") && part.EndsWith("**")) span.Inlines.Add(new Run(part[2..^2]) { FontWeight = FontWeights.SemiBold });
            else if (part.Length > 2 && part.StartsWith('*') && part.EndsWith('*')) span.Inlines.Add(new Run(part[1..^1]) { FontStyle = FontStyles.Italic });
            else if (part.Length > 0) span.Inlines.Add(new Run(part));
        }
        return span;
    }
    [GeneratedRegex(@"(\*\*[^*]+\*\*|\*[^*\s][^*]*\*)")] private static partial Regex Marks();

    private static Table Table(params GridLength[] widths)
    {
        var table = new Table { CellSpacing = 0, Margin = new Thickness(0, 0, 0, 10), RowGroups = { new TableRowGroup() } };
        foreach (var w in widths) table.Columns.Add(new TableColumn { Width = w });
        return table;
    }

    private static void Row(Table table, params Inline[] cells)
    {
        var row = new TableRow();
        foreach (var c in cells) row.Cells.Add(new TableCell(new Paragraph(c) { Margin = new Thickness(0) }) { Padding = new Thickness(0, 3, 12, 5) });
        table.RowGroups[0].Rows.Add(row);
    }

    private static BlockUIContainer Box(UIElement content, string color) => new(new Border
    {
        Child = content, Padding = new Thickness(12), CornerRadius = new CornerRadius(8), BorderThickness = new Thickness(1), Background = Ui.Tint(color, 0.1), BorderBrush = Ui.Tint(color, 0.35),
    }) { Margin = new Thickness(0, 4, 0, 10) };

    private static DockPanel TryIt(HelpPage page, string text)
    {
        var button = new Button { Content = "Try This Example", VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(16, 0, 0, 0) };
        button.SetResourceReference(StyleProperty, "AccentButtonStyle");
        button.Click += async (_, _) =>
        {
            var main = (MainWindow)Application.Current.MainWindow;
            if (main.WindowState == WindowState.Minimized) main.WindowState = WindowState.Normal;
            main.Activate();
            await main.OpenExample(page.ExampleName, page.ExampleKind);
        };
        DockPanel.SetDock(button, Dock.Right);
        var about = new TextBlock(Rich(text)) { TextWrapping = TextWrapping.Wrap };
        return new DockPanel { Children = { button, new StackPanel { Children = { Ui.Text("Try it now", 15, true), about } } } };
    }

    // MARK: The example data

    private BlockUIContainer Sheet(HelpPage page, HelpBlock b)
    {
        var size = b.Headers.Length > 7 ? 11.5 : 13;
        var grid = new Grid();
        foreach (var _ in b.Headers) grid.ColumnDefinitions.Add(new ColumnDefinition());
        for (var i = 0; i <= b.Rows.Length; i++)
        {
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            for (var j = 0; j < b.Headers.Length; j++)
            {
                var text = new TextBlock { Text = i == 0 ? b.Headers[j] : b.Rows[i - 1][j], FontSize = size, FontWeight = i == 0 ? FontWeights.SemiBold : FontWeights.Normal, TextTrimming = TextTrimming.CharacterEllipsis };
                var cell = new Border { Child = text, Padding = new Thickness(b.Headers.Length > 7 ? 4 : 8, 4, 4, 4), BorderThickness = new Thickness(0, 0, 1, 1) };
                cell.SetResourceReference(Border.BorderBrushProperty, "ControlStrokeColorDefaultBrush");
                if (i == 0) cell.SetResourceReference(Border.BackgroundProperty, "ControlFillColorSecondaryBrush");
                Grid.SetRow(cell, i);
                Grid.SetColumn(cell, j);
                grid.Children.Add(cell);
            }
        }
        var frame = new Border { Child = grid, BorderThickness = new Thickness(1, 1, 0, 0), Background = Brushes.Transparent, Cursor = Cursors.Hand, ToolTip = "Click to see the whole sheet" };
        frame.SetResourceReference(Border.BorderBrushProperty, "ControlStrongStrokeColorDefaultBrush");
        frame.MouseLeftButtonUp += (_, _) => ShowSheet(page.Id);
        var all = new Button { Content = b.Text, Margin = new Thickness(0, 0, 8, 0) };
        all.Click += (_, _) => ShowSheet(page.Id);
        var sheet = Engine.Ask<HelpSheet>(new { action = "helpSheet", name = page.Id })!;
        var buttons = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 10, 0, 0), Children = { all, SaveExample(page.Id, sheet) } };
        return new BlockUIContainer(new StackPanel { Children = { frame, buttons } }) { Margin = new Thickness(0, 0, 0, 12) };
    }

    private void ShowSheet(string page) => new SheetWindow(page) { Owner = this }.ShowDialog();

    internal static Button SaveExample(string page, HelpSheet sheet)
    {
        var menu = new ContextMenu();
        var button = new Button { Content = "Save Example…", ContextMenu = menu };
        void Add(string title, string format, string filter)
        {
            var item = new MenuItem { Header = title };
            item.Click += (_, _) =>
            {
                var dialog = new SaveFileDialog { FileName = Ui.FileName(sheet.FileName), DefaultExt = "." + format, Filter = filter };
                if (dialog.ShowDialog(Window.GetWindow(button)) != true) return;
                try { Engine.Ask<bool>(new { action = "helpSave", name = page, format, path = dialog.FileName }); }
                catch (EngineException problem) { MessageBox.Show(Window.GetWindow(button), problem.Message, "The example could not be saved", MessageBoxButton.OK, MessageBoxImage.Warning); }
            };
            menu.Items.Add(item);
        }
        // An Excel file would give the dates back as text.
        if (!sheet.HasDates) Add("As Excel…", "xlsx", "Excel workbook|*.xlsx");
        Add("As CSV…", "csv", "CSV|*.csv");
        button.Click += (_, _) => { menu.PlacementTarget = button; menu.Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom; menu.IsOpen = true; };
        return button;
    }

#if DEBUG
    /// <summary>The whole page as a picture, for checks while developing.</summary>
    public void Picture(string path)
    {
        var old = viewer.Document;
        viewer.Document = null;
        var copy = new FlowDocumentScrollViewer { Document = old, VerticalScrollBarVisibility = ScrollBarVisibility.Hidden };
        void Lay(double h) { copy.Measure(new Size(740, h)); copy.Arrange(new Rect(0, 0, 740, h)); copy.UpdateLayout(); }
        Lay(600);
        var height = Math.Clamp(((ScrollViewer)copy.Template.FindName("PART_ContentHost", copy)).ExtentHeight, 200, 12000);
        Lay(height);
        var bitmap = new System.Windows.Media.Imaging.RenderTargetBitmap(740, (int)height, 96, 96, PixelFormats.Pbgra32);
        var back = new DrawingVisual();
        using (var c = back.RenderOpen()) c.DrawRectangle(TryFindResource("SolidBackgroundFillColorBaseBrush") as Brush ?? Brushes.White, null, new Rect(0, 0, 740, height));
        bitmap.Render(back);
        bitmap.Render(copy);
        var png = new System.Windows.Media.Imaging.PngBitmapEncoder { Frames = { System.Windows.Media.Imaging.BitmapFrame.Create(bitmap) } };
        using (var file = File.Create(path)) png.Save(file);
        copy.Document = null;
        viewer.Document = old;
    }
#endif
}

/// <summary>Every row of an example.</summary>
public sealed class SheetWindow : Window
{
    public SheetWindow(string page)
    {
        var sheet = Engine.Ask<HelpSheet>(new { action = "helpSheet", name = page })!;
        (Title, Width, Height, MinWidth, MinHeight) = ("Example data sheet", 780, 600, 520, 400);
        (WindowStartupLocation, ShowInTaskbar) = (WindowStartupLocation.CenterOwner, false);
        var table = new DataGrid { AutoGenerateColumns = false, IsReadOnly = true, HeadersVisibility = DataGridHeadersVisibility.Column, CanUserSortColumns = false, Margin = new Thickness(0, 12, 0, 12), ItemsSource = sheet.Rows };
        for (var j = 0; j < sheet.Headers.Length; j++)
        {
            var style = new Style(typeof(TextBlock));
            style.Setters.Add(new Setter(TextBlock.TextAlignmentProperty, sheet.IsNumber[j] ? TextAlignment.Right : TextAlignment.Left));
            style.Setters.Add(new Setter(MarginProperty, new Thickness(8, 0, 8, 0)));
            table.Columns.Add(new DataGridTextColumn { Header = new TextBlock { Text = sheet.Headers[j] }, Binding = new System.Windows.Data.Binding($"[{j}]"), ElementStyle = style, MinWidth = 70 });
        }
        AutomationProperties.SetName(table, "Example data sheet");
        var save = HelpWindow.SaveExample(page, sheet);
        var done = new Button { Content = "Done", MinWidth = 90, IsDefault = true, IsCancel = true, HorizontalAlignment = HorizontalAlignment.Right };
        done.SetResourceReference(StyleProperty, "AccentButtonStyle");
        done.Click += (_, _) => Close();
        DockPanel.SetDock(save, Dock.Left);
        var bottom = new DockPanel { Children = { save, done } };
        var warning = new Border { Child = Ui.Sign("\uE7BA", new TextBlock { Text = sheet.Warning, TextWrapping = TextWrapping.Wrap }, "orange"), Padding = new Thickness(10), CornerRadius = new CornerRadius(8), Background = Ui.Tint("orange", 0.1) };
        var top = new StackPanel { Children = { Ui.Text(sheet.Story), warning } };
        DockPanel.SetDock(top, Dock.Top);
        DockPanel.SetDock(bottom, Dock.Bottom);
        Content = new DockPanel { Margin = new Thickness(20), Children = { top, bottom, table } };
    }
}
