using System.IO;
using System.Reflection;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Threading;
using Microsoft.Win32;

namespace OpenAnalysisStudio;

/// <summary>Parts that the screens of results share.</summary>
public static class Ui
{
    private static readonly Dictionary<string, Color> Tints = new()
    {
        ["blue"] = Color.FromRgb(0x2F, 0x7C, 0xF6), ["purple"] = Color.FromRgb(0x9B, 0x51, 0xE0), ["green"] = Color.FromRgb(0x2B, 0x9E, 0x4B), ["pink"] = Color.FromRgb(0xE8, 0x3E, 0x6B), ["orange"] = Color.FromRgb(0xE0, 0x80, 0x10),
        ["teal"] = Color.FromRgb(0x17, 0x97, 0xA6), ["brown"] = Color.FromRgb(0xA0, 0x74, 0x50), ["indigo"] = Color.FromRgb(0x6E, 0x6C, 0xF0),
    };
    /// <summary>A color by name, or as #RRGGBB.</summary>
    public static SolidColorBrush Tint(string name, double opacity = 1) => new(Tints.TryGetValue(name, out var known) ? known : (Color)ColorConverter.ConvertFromString(name)) { Opacity = opacity };
    public static string Version => Assembly.GetExecutingAssembly().GetName().Version!.ToString(3);

    public static TextBlock Text(string text, double size = 14, bool isBold = false, bool isQuiet = false) =>
        new() { Text = text, FontSize = size, FontWeight = isBold ? FontWeights.SemiBold : FontWeights.Normal, Opacity = isQuiet ? 0.7 : 1, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 6) };
    public static TextBlock Note(string text) => Text(text, 12.5, isQuiet: true);

    /// <summary>Words with a sign in front.</summary>
    public static DockPanel Sign(string glyph, UIElement words, string? color = null)
    {
        var sign = new TextBlock { Text = glyph, FontSize = 14, Margin = new Thickness(0, 2, 8, 0), VerticalAlignment = VerticalAlignment.Top };
        sign.SetResourceReference(TextBlock.FontFamilyProperty, "Icons");
        if (color is not null) sign.Foreground = Tint(color); else sign.Opacity = 0.7;
        return new DockPanel { Children = { sign, words } };
    }

    public static TextBlock Labelled(string label, string text, bool isQuiet = false)
    {
        var block = Text("", isQuiet: isQuiet);
        block.Inlines.Add(new Run(label + " ") { FontWeight = FontWeights.SemiBold });
        block.Inlines.Add(new Run(text));
        return block;
    }

    /// <summary>Text that can be selected and copied.</summary>
    public static TextBox Selectable(string text, bool isQuiet = false)
    {
        var box = new TextBox { Style = null, Template = Bare, Text = text, IsReadOnly = true, TextWrapping = TextWrapping.Wrap, FontSize = 14, Opacity = isQuiet ? 0.7 : 1, Margin = new Thickness(-2, 0, 0, 6) };
        box.SetResourceReference(Control.ForegroundProperty, "TextFillColorPrimaryBrush");
        return box;
    }
    private static readonly ControlTemplate Bare = (ControlTemplate)XamlReader.Parse("""<ControlTemplate xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" TargetType="TextBox"><ScrollViewer x:Name="PART_ContentHost" VerticalScrollBarVisibility="Disabled" HorizontalScrollBarVisibility="Disabled" /></ControlTemplate>""");

    public static TextBlock Link(string text, Action click)
    {
        var link = new Hyperlink(new Run(text));
        link.Click += (_, _) => click();
        AutomationProperties.SetName(link, text);
        return new TextBlock(link) { FontSize = 14, VerticalAlignment = VerticalAlignment.Center };
    }

    public static Border Card(string title, FrameworkElement? side, params UIElement[] parts)
    {
        var header = new DockPanel { Margin = new Thickness(0, 0, 0, 10) };
        if (side is not null) { DockPanel.SetDock(side, Dock.Right); side.VerticalAlignment = VerticalAlignment.Top; header.Children.Add(side); }
        var name = Text(title, 16, true);
        name.Margin = new Thickness(0, 0, 12, 0);
        name.VerticalAlignment = VerticalAlignment.Center;
        AutomationProperties.SetHeadingLevel(name, AutomationHeadingLevel.Level2);
        header.Children.Add(name);
        var stack = new StackPanel { Children = { header } };
        foreach (var p in parts) stack.Children.Add(p);
        var card = new Border { Child = stack, Margin = new Thickness(0, 0, 0, 16) };
        card.SetResourceReference(FrameworkElement.StyleProperty, "Card");
        return card;
    }

    /// <summary>The cards of a screen, one below the other, no wider than is good to read.</summary>
    public static ScrollViewer Page(StackPanel cards)
    {
        (cards.MaxWidth, cards.Margin) = (1000, new Thickness(24, 4, 24, 24));
        return new ScrollViewer { Content = cards, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
    }

    /// <summary>Opens the guide of what is on screen in Help.</summary>
    public static Button Guide(Func<string> page)
    {
        var button = new Button { Content = "Guide", ToolTip = "Open its guide in Help" };
        button.Click += (_, _) => HelpWindow.Open(page());
        return button;
    }

    public static Border Badge(string text, bool isFilled)
    {
        var badge = new Border { CornerRadius = new CornerRadius(9), Padding = new Thickness(7, 2, 7, 2), BorderThickness = new Thickness(1), VerticalAlignment = VerticalAlignment.Center, Child = new TextBlock { Text = text, FontSize = 11.5, Opacity = isFilled ? 1 : 0.75 } };
        badge.SetResourceReference(Border.BorderBrushProperty, "ControlStrongStrokeColorDefaultBrush");
        if (isFilled) badge.SetResourceReference(Border.BackgroundProperty, "ControlFillColorSecondaryBrush");
        return badge;
    }

    // MARK: Tables

    /// <summary>Names on the left, and numbers right-aligned in columns as wide as they need. Scrolls sideways where there is no room.</summary>
    public static FrameworkElement Table(string[] headers, IReadOnlyList<UIElement[]> rows, Func<int, Brush?>? background = null, Action<int>? click = null, int? lineAbove = null)
    {
        var grid = new Grid();
        for (var j = 0; j < headers.Length; j++) grid.ColumnDefinitions.Add(new ColumnDefinition { Width = j == 0 ? new GridLength(1, GridUnitType.Star) : GridLength.Auto, MinWidth = j == 0 ? 130 : 0 });
        void Put(UIElement cell, int i, int j)
        {
            if (cell is FrameworkElement f) { f.Margin = new Thickness(j == 0 ? 6 : 22, 7, 6, 7); f.VerticalAlignment = VerticalAlignment.Center; f.HorizontalAlignment = j == 0 ? HorizontalAlignment.Left : HorizontalAlignment.Right; }
            Grid.SetRow(cell, i);
            Grid.SetColumn(cell, j);
            grid.Children.Add(cell);
        }
        grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        for (var j = 0; j < headers.Length; j++) Put(new TextBlock { Text = headers[j], MaxWidth = 260, TextWrapping = TextWrapping.Wrap, FontSize = 12.5, FontWeight = FontWeights.SemiBold, Opacity = 0.7 }, 0, j);
        for (var i = 0; i < rows.Count; i++)
        {
            grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            var line = new Border { BorderThickness = new Thickness(0, 1, 0, 0), Background = background?.Invoke(i) ?? Brushes.Transparent };
            line.SetResourceReference(Border.BorderBrushProperty, i == lineAbove ? "ControlStrongStrokeColorDefaultBrush" : "DividerStrokeColorDefaultBrush");
            Grid.SetRow(line, i + 1);
            Grid.SetColumnSpan(line, headers.Length);
            grid.Children.Add(line);
            var row = i;
            if (click is not null) { line.MouseLeftButtonUp += (_, _) => click(row); line.Cursor = Cursors.Hand; }
            for (var j = 0; j < headers.Length; j++)
            {
                var cell = j < rows[i].Length ? rows[i][j] : new TextBlock();
                if (click is not null && cell is TextBlock { Inlines.Count: 1 } t && t.Inlines.FirstInline is Run) cell.IsHitTestVisible = false;
                Put(cell, i + 1, j);
            }
        }
        var scroll = new ScrollViewer { Content = grid, HorizontalScrollBarVisibility = ScrollBarVisibility.Auto, VerticalScrollBarVisibility = ScrollBarVisibility.Disabled };
        // The wheel belongs to the page.
        scroll.PreviewMouseWheel += (_, e) => { if (Keyboard.Modifiers == ModifierKeys.None) { e.Handled = true; ((UIElement)VisualTreeHelper.GetParent(scroll))?.RaiseEvent(new MouseWheelEventArgs(e.MouseDevice, e.Timestamp, e.Delta) { RoutedEvent = UIElement.MouseWheelEvent }); } };
        return scroll;
    }

    public static FrameworkElement Table(TableData table) => Table(table.Headers, [.. table.Rows.Select(r => r.Select(c => (UIElement)new TextBlock { Text = c, FontSize = 14, MaxWidth = 420, TextWrapping = TextWrapping.Wrap }).ToArray())]);

    /// <summary>Copies tables so that Word and Excel paste them as real tables.</summary>
    public static Button CopyTable(params TableData[] tables) => CopyButton("Copy Table", "Copy this table to paste into Word, Excel or another program", () =>
    {
        var data = new DataObject();
        data.SetText(string.Join("\n\n", tables.Select(t => t.Tabbed)));
        data.SetData(DataFormats.Html, Html(string.Join("<br>", tables.Select(t => t.Html[(t.Html.IndexOf("<body>", StringComparison.Ordinal) + 6)..t.Html.IndexOf("</body>", StringComparison.Ordinal)]))));
        return data;
    });

    /// <summary>Windows wants the places of the parts in front, counted in bytes.</summary>
    private static string Html(string body)
    {
        const string start = "<html><body><!--StartFragment-->", end = "<!--EndFragment--></body></html>";
        string Head(int a, int b, int c, int d) => $"Version:0.9\r\nStartHTML:{a:D10}\r\nEndHTML:{b:D10}\r\nStartFragment:{c:D10}\r\nEndFragment:{d:D10}\r\n";
        int head = Head(0, 0, 0, 0).Length, length = System.Text.Encoding.UTF8.GetByteCount(body);
        return Head(head, head + start.Length + length + end.Length, head + start.Length, head + start.Length + length) + start + body + end;
    }

    public static Button CopyButton(string title, string help, Func<DataObject> content)
    {
        var button = new Button { Content = title, ToolTip = help, FontSize = 13 };
        button.Click += async (_, _) =>
        {
            try { Clipboard.SetDataObject(content(), true); }
            catch (System.Runtime.InteropServices.ExternalException) { return; }
            button.Content = "Copied";
            await Task.Delay(1500);
            button.Content = title;
        };
        return button;
    }

    // MARK: Plots

    public static Border PlotCard(FitPlot plot, bool isExample)
    {
        var view = new PlotView();
        view.Show(plot.Plot);
        AutomationProperties.SetName(view, plot.Title);
        return Card(plot.Title, SavePlot(plot.Plot, plot.Title, plot.FileName, isExample), [view, .. plot.Notes.Select(n => { var note = Note(n); note.Margin = new Thickness(0, 6, 0, 0); return note; })]);
    }

    public static Button SavePlot(PlotContent plot, string title, string fileName, bool isExample)
    {
        var save = new Button { Content = "Save Plot…", FontSize = 13, ToolTip = "Choose the size, resolution and axis labels, and save or copy this plot" };
        AutomationProperties.SetName(save, "Save Plot: " + title);
        save.Click += (_, _) => new SavePlotWindow(plot, isExample ? fileName + " (made-up data)" : fileName, isExample) { Owner = Window.GetWindow(save) }.ShowDialog();
        return save;
    }

    // MARK: Reports

    /// <summary>The ways to save the results of a screen, which the engine knows by this name.</summary>
    public static Button SaveMenu(string name)
    {
        var menu = new ContextMenu();
        var button = new Button { Content = "Save Results…", FontSize = 13, ToolTip = "Save these results for Word, PDF, Excel or other programs", ContextMenu = menu };
        void Add(string title, string format, string filter)
        {
            var item = new MenuItem { Header = title };
            item.Click += async (_, _) => await Save(button, name, format, filter);
            menu.Items.Add(item);
        }
        Add("Report to Word…", "docx", "Word document|*.docx");
        Add("Report to PDF…", "pdf", "PDF|*.pdf");
        menu.Items.Add(new Separator());
        Add("All Tables to Excel…", "xlsx", "Excel workbook|*.xlsx");
        Add("All Tables to CSV…", "csv", "CSV|*.csv");
        if (name == "model")
        {
            menu.Items.Add(new Separator());
            var model = new MenuItem { Header = "Save Model to Open Later…" };
            model.Click += async (_, _) => await SaveModels(Window.GetWindow(button), "result");
            menu.Items.Add(model);
        }
        button.Click += (_, _) => { menu.PlacementTarget = button; menu.Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom; menu.IsOpen = true; };
        return button;
    }

    /// <summary>Saves the model on the Results screen, or those of the Fitted Models screen, with their data.</summary>
    public static async Task<bool> SaveModels(Window window, string name)
    {
        try
        {
            var dialog = new SaveFileDialog
            {
                // The same warning as in the Mac app, where Windows has room for it.
                Title = "Save with your data. Share the file only with people who may see the data.",
                FileName = FileName(Engine.Ask<string>(new { action = "modelsName", name })!), DefaultExt = ".oasmodel", Filter = "Saved models|*.oasmodel",
            };
            return dialog.ShowDialog(window) == true && await Engine.AskAsync<bool>(new { action = "modelsSave", name, path = dialog.FileName });
        }
        catch (EngineException problem) { MessageBox.Show(window, problem.Message, "The models could not be saved", MessageBoxButton.OK, MessageBoxImage.Warning); return false; }
    }

    private static async Task Save(Button button, string name, string format, string filter)
    {
        var window = Window.GetWindow(button);
        try
        {
            var report = (await Engine.AskAsync<Report>(new { action = "report", name, version = Version }))!;
            var dialog = new SaveFileDialog { FileName = FileName(report.FileName), DefaultExt = "." + format, Filter = filter };
            if (dialog.ShowDialog(window) == true) await Task.Run(() => Write(name, report, format, dialog.FileName));
        }
        catch (Exception problem) when (problem is EngineException or IOException or UnauthorizedAccessException or InvalidOperationException)
        {
            MessageBox.Show(window, problem.Message, "The results could not be saved", MessageBoxButton.OK, MessageBoxImage.Warning);
        }
    }

    public static string FileName(string name) => string.Concat(name.Select(c => Path.GetInvalidFileNameChars().Contains(c) ? '-' : c));

    public static void Write(string name, Report report, string format, string path)
    {
        if (format == "pdf") { File.WriteAllBytes(path, ReportPdf.Make(report)); return; }
        var pictures = format == "docx" ? report.Parts.Where(p => p.Plot is not null).Select(p => PlotImage.Png(p.Plot!, ReportPdf.Options(report, p.Plot!))).ToArray() : [];
        Engine.Ask<bool>(new { action = "reportSave", name, format, path, version = Version, pictures });
    }
}
